import AVFoundation
import Foundation
import os
import Speech

public enum AudioTranscriber {
    public static func read(fileURL: URL, languageCode: String) async throws -> IngestedDocument {
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer { if scoped { fileURL.stopAccessingSecurityScopedResource() } }

        let file: AVAudioFile
        do { file = try AVAudioFile(forReading: fileURL) } catch { throw AppError.unsupportedFile }
        let duration = Double(file.length) / file.processingFormat.sampleRate

        let text: String
        if let locale = await modernLocale(for: languageCode) {
            text = try await transcribe(fileURL: fileURL, locale: locale)
        } else {
            text = try await legacyTranscribe(fileURL: fileURL, languageCode: languageCode)
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AppError.noTextFound }
        return IngestedDocument(kind: .audio, title: IngestedDocument.derivedTitle(from: trimmed), text: trimmed,
                                durationSeconds: duration)
    }

    private static func preferred(_ locales: [Locale], for code: String) -> Locale? {
        let matches = locales.filter { $0.language.languageCode?.identifier == code }
        let region = Locale.current.region?.identifier
        return matches.first { $0.region?.identifier == region }
            ?? matches.first { ["US", "SA", "ES", "FR", "DE", "BR"].contains($0.region?.identifier ?? "") }
            ?? matches.first
    }

    private static func baseCode(_ code: String) -> String {
        code.split(separator: "-").first.map { String($0).lowercased() } ?? code
    }

    // MARK: SpeechAnalyzer

    private static func modernLocale(for code: String) async -> Locale? {
        guard SpeechTranscriber.isAvailable else { return nil }
        return preferred(await SpeechTranscriber.supportedLocales, for: baseCode(code))
    }

    private static func transcribe(fileURL: URL, locale: Locale) async throws -> String {
        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        if let installation = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await installation.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let file = try AVAudioFile(forReading: fileURL)
        let collector = Task { () -> String in
            var pieces: [String] = []
            for try await result in transcriber.results where result.isFinal {
                pieces.append(String(result.text.characters))
            }
            return pieces.joined(separator: " ")
        }
        do {
            if let last = try await analyzer.analyzeSequence(from: file) {
                try await analyzer.finalizeAndFinish(through: last)
            } else {
                await analyzer.cancelAndFinishNow()
            }
        } catch {
            collector.cancel()
            throw error
        }
        return try await collector.value
    }

    // MARK: SFSpeechRecognizer, for locales SpeechTranscriber lacks (including Arabic)

    private static func authorize() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private static func legacyTranscribe(fileURL: URL, languageCode: String) async throws -> String {
        guard await authorize() else { throw AppError.speechDenied }
        guard let locale = preferred(Array(SFSpeechRecognizer.supportedLocales()), for: baseCode(languageCode)),
              let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable
        else { throw AppError.transcriptionUnavailable }

        // Apple's server recognition accepts about a minute per request, so long audio is sent in slices.
        let onDevice = recognizer.supportsOnDeviceRecognition
        let slices = try segments(of: fileURL, seconds: 50)
        defer { slices.forEach { try? FileManager.default.removeItem(at: $0) } }
        var pieces: [String] = []
        for slice in slices {
            try Task.checkCancellation()
            pieces.append(try await recognize(slice, with: recognizer, onDevice: onDevice))
        }
        return pieces.filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func recognize(_ url: URL, with recognizer: SFSpeechRecognizer, onDevice: Bool) async throws -> String {
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false
        request.requiresOnDeviceRecognition = onDevice
        request.addsPunctuation = true
        let finished = OSAllocatedUnfairLock(initialState: false)
        let claim: @Sendable () -> Bool = {
            finished.withLock { done in
                defer { done = true }
                return !done
            }
        }
        return await withCheckedContinuation { continuation in
            _ = recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    if claim() { continuation.resume(returning: result.bestTranscription.formattedString) }
                } else if error != nil {
                    // A silent slice reports an error; it contributes nothing.
                    if claim() { continuation.resume(returning: "") }
                }
            }
        }
    }

    private static func segments(of url: URL, seconds: Double) throws -> [URL] {
        let input = try AVAudioFile(forReading: url)
        let framesPerSlice = AVAudioFramePosition(input.processingFormat.sampleRate * seconds)
        var slices: [URL] = []
        while input.framePosition < input.length {
            let count = AVAudioFrameCount(min(framesPerSlice, input.length - input.framePosition))
            guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: count) else { break }
            try input.read(into: buffer, frameCount: count)
            if buffer.frameLength == 0 { break }
            let destination = URL.temporaryDirectory.appending(path: "slice-\(UUID().uuidString).caf")
            try write(buffer, to: destination)
            slices.append(destination)
        }
        return slices
    }

    private static func write(_ buffer: AVAudioPCMBuffer, to url: URL) throws {
        // The file is flushed when this scope releases it.
        let output = try AVAudioFile(forWriting: url, settings: buffer.format.settings,
                                     commonFormat: buffer.format.commonFormat, interleaved: buffer.format.isInterleaved)
        try output.write(from: buffer)
    }
}
