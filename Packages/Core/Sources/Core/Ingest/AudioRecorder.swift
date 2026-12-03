import AVFoundation
import Foundation
import Observation

/// Foreground-only recorder. Input levels arrive from the audio tap, so the waveform
/// moves only when there is sound to show and nothing polls.
@MainActor
@Observable
public final class AudioRecorder {
    public static let barCount = 40

    public private(set) var isRecording = false
    public private(set) var startedAt: Date?
    public private(set) var levels: [Float] = Array(repeating: 0, count: AudioRecorder.barCount)
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var meterTask: Task<Void, Never>?
    @ObservationIgnored private var fileURL: URL?

    public init() {}

    public func start() async throws {
        guard !isRecording else { return }
        guard await AVAudioApplication.requestRecordPermission() else { throw AppError.microphoneDenied }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .default)
        try session.setActive(true)

        let engine = AVAudioEngine()
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AppError.microphoneDenied }
        let url = URL.temporaryDirectory.appending(path: "recording-\(UUID().uuidString).caf")
        let (stream, continuation) = AsyncStream<Float>.makeStream(bufferingPolicy: .bufferingNewest(1))
        try Self.installTap(on: engine.inputNode, format: format, url: url, levels: continuation)
        engine.prepare()
        try engine.start()

        self.engine = engine
        fileURL = url
        startedAt = Date()
        isRecording = true
        meterTask = Task { [weak self] in
            for await level in stream {
                self?.push(level)
            }
        }
    }

    @discardableResult
    public func stop() -> URL? {
        guard isRecording else { return nil }
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        meterTask?.cancel()
        meterTask = nil
        isRecording = false
        startedAt = nil
        levels = Array(repeating: 0, count: Self.barCount)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return fileURL
    }

    private func push(_ level: Float) {
        levels.removeFirst()
        levels.append(level)
    }

    // Nonisolated so the tap block is never tied to the main actor: it runs on the audio thread.
    private nonisolated static func installTap(on node: AVAudioInputNode, format: AVAudioFormat, url: URL,
                                               levels: AsyncStream<Float>.Continuation) throws {
        let writer = AudioWriter(try AVAudioFile(forWriting: url, settings: format.settings,
                                                 commonFormat: format.commonFormat, interleaved: format.isInterleaved))
        node.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
            writer.write(buffer)
            levels.yield(Self.level(of: buffer))
        }
    }

    private nonisolated static func level(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
        let rms = (sum / Float(buffer.frameLength)).squareRoot()
        return min(1, rms.squareRoot() * 2.2)
    }
}

/// Only ever touched from the audio tap's serial callback.
private final class AudioWriter: @unchecked Sendable {
    private let file: AVAudioFile
    init(_ file: AVAudioFile) { self.file = file }
    func write(_ buffer: AVAudioPCMBuffer) { try? file.write(from: buffer) }
}
