import AVFoundation
import CoreLogic
import MediaPlayer
import Observation
import SwiftUI

/// Something to listen to: a bulletin or the short version of a brief.
public struct Reading: Sendable, Equatable {
    public var id: String
    public var title: String
    public var language: String
    public var timeline: NewsTimeline

    public init(id: String, title: String, language: String, timeline: NewsTimeline) {
        self.id = id
        self.title = title
        self.language = language
        self.timeline = timeline
    }
}

/// A newsreader's recording in one or two parts. The first is here; the second may still be on its way.
public struct Recording: Sendable {
    /// Which `Reading` segments each part holds.
    public var parts: [Range<Int>]
    public var opening: URL
    public var rest: Task<URL?, Never>?

    public init(parts: [Range<Int>], opening: URL, rest: Task<URL?, Never>? = nil) {
        self.parts = parts
        self.opening = opening
        self.rest = rest
    }
}

/// Plays a recording, or reads the same words in the iPhone's best voice when there is none.
///
/// Nothing polls: the player reports when a part begins, and the playhead is one linear animation
/// towards the end of what is being read.
@MainActor
@Observable
public final class ReadingPlayer: NSObject {
    public enum State: Equatable { case idle, playing, paused }

    public private(set) var state: State = .idle
    public private(set) var reading: Reading?
    public private(set) var segment = 0
    /// From 0 to 1. Changed inside animations, so views only have to draw it.
    public private(set) var playhead = 0.0
    public private(set) var rate: Double = 1
    /// Whether this is the newsreader's recording rather than the iPhone's voice.
    public private(set) var isStudio = false

    public static let rates: [Double] = [1, 1.25, 1.5]

    /// Between two parts of a recording, when the second isn't here yet.
    public private(set) var isWaiting = false

    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var recording: Recording?
    @ObservationIgnored private var files: [Int: URL] = [:]
    /// The second part isn't coming.
    @ObservationIgnored private var isRestMissing = false
    @ObservationIgnored private var part = 0
    /// Counts starts, so that a quick second tap wins over the first.
    @ObservationIgnored private var starts = 0
    /// Length of the part being played, in seconds.
    @ObservationIgnored private var duration = 0.0
    @ObservationIgnored private var boundaryObserver: Any?
    @ObservationIgnored private var endToken: (any NSObjectProtocol)?
    @ObservationIgnored private var tokens: [any NSObjectProtocol] = []
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var utterances: [AVSpeechUtterance] = []
    @ObservationIgnored private var firstUtterance = 0
    /// How far into the current part the voice is, from 0 to 1.
    @ObservationIgnored private var spoken = 0.0
    @ObservationIgnored private var hasRemote = false

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public var story: Int? {
        guard let reading, state != .idle, reading.timeline.segments.indices.contains(segment) else { return nil }
        return reading.timeline.segments[segment].story
    }

    public func isCurrent(_ id: String) -> Bool { reading?.id == id && state != .idle }

    // MARK: Transport

    /// - Parameter recording: the newsreader, or `nil` for the iPhone's voice.
    public func play(_ reading: Reading, recording: Recording?) async {
        stop()
        self.reading = reading
        segment = 0
        playhead = 0
        activate()
        state = .playing
        guard let recording else {
            speakInstead(from: 0)
            return
        }
        self.recording = recording
        files = [0: recording.opening]
        isRestMissing = false
        isStudio = true
        observeSession()
        if let rest = recording.rest {
            Task { [weak self] in
                let file = await rest.value
                self?.arrived(file, for: reading)
            }
        }
        await start(part: 0, at: 0)
    }

    private func speakInstead(from index: Int) {
        removePlayer()
        starts += 1
        recording = nil
        isWaiting = false
        isStudio = false
        speak(from: index)
    }

    public func toggle() {
        switch state {
        case .playing: pause()
        case .paused: resume()
        case .idle: break
        }
    }

    public func pause() {
        guard state == .playing else { return }
        state = .paused
        if isStudio {
            player?.pause()
        } else {
            synthesizer.pauseSpeaking(at: .word)
        }
        settle(at: position)
        updateNowPlaying()
    }

    public func resume() {
        guard state == .paused else { return }
        activate()
        state = .playing
        if isStudio {
            if isWaiting, isRestMissing {
                speakInstead(from: segment)
                return
            }
            player?.playImmediately(atRate: Float(rate))
        } else {
            synthesizer.continueSpeaking()
        }
        run()
        updateNowPlaying()
    }

    public func stop() {
        removePlayer()
        starts += 1
        tokens.forEach(NotificationCenter.default.removeObserver)
        tokens = []
        recording?.rest?.cancel()
        recording = nil
        files = [:]
        isWaiting = false
        utterances = []
        synthesizer.stopSpeaking(at: .immediate)
        guard state != .idle else { return }
        state = .idle
        settle(at: 0)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    public func skip(_ step: Int) {
        guard let reading, state != .idle else { return }
        let target = segment + step
        if target >= reading.timeline.segments.count {
            stop()
        } else {
            go(toSegment: max(target, 0))
        }
    }

    public func go(toStory story: Int) {
        guard let index = reading?.timeline.segments.firstIndex(where: { $0.story == story }) else { return }
        go(toSegment: index)
    }

    public func setRate(_ value: Double) {
        rate = value
        guard state != .idle else { return }
        if isStudio {
            if state == .playing {
                player?.rate = Float(value)
                run()
            }
        } else if state == .playing {
            // A voice takes a new speed from the start of a part.
            speak(from: segment)
        }
        updateNowPlaying()
    }

    private func go(toSegment index: Int) {
        guard let reading, reading.timeline.segments.indices.contains(index) else { return }
        guard isStudio, let recording else {
            segment = index
            state = .playing
            speak(from: index)
            updateNowPlaying()
            return
        }
        let target = recording.parts.firstIndex { $0.contains(index) } ?? 0
        guard target == part, let player, !isWaiting else {
            Task { await start(part: target, at: index) }
            return
        }
        segment = index
        let from = reading.timeline.segments[index].start
        player.seek(to: CMTime(seconds: seconds(at: from), preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        settle(at: from)
        if state == .playing { run(from: from) }
        updateNowPlaying()
    }

    // MARK: The recording

    /// The stretch of the whole reading that a part covers, from 0 to 1.
    private var span: (from: Double, to: Double) {
        guard let reading, let recording, recording.parts.indices.contains(part) else { return (0, 1) }
        let segments = reading.timeline.segments
        let range = recording.parts[part]
        return (segments[range.lowerBound].start, segments[range.upperBound - 1].end)
    }

    /// Where a point of the whole reading is within the part being played.
    private func seconds(at fraction: Double) -> Double {
        let span = span
        return max(0, (fraction - span.from) / max(span.to - span.from, 0.0001)) * duration
    }

    private func start(part index: Int, at first: Int) async {
        guard let reading, let recording, recording.parts.indices.contains(index) else { return }
        removePlayer()
        starts += 1
        let mine = starts
        part = index
        segment = first
        settle(at: reading.timeline.segments[first].start)
        guard let file = files[index] else {
            // It arrives in a moment, or the iPhone's voice takes over.
            if isRestMissing, state == .playing {
                speakInstead(from: first)
                return
            }
            isWaiting = true
            updateNowPlaying()
            return
        }
        isWaiting = false
        let asset = AVURLAsset(url: file)
        let length = (try? await asset.load(.duration))?.seconds ?? 0
        guard self.reading == reading, isStudio, starts == mine else { return }
        guard length.isFinite, length > 1 else {
            speakInstead(from: first)
            return
        }
        duration = length
        let item = AVPlayerItem(asset: asset)
        item.audioTimePitchAlgorithm = .timeDomain
        let player = AVPlayer(playerItem: item)
        self.player = player
        let times = recording.parts[index].map { NSValue(time: CMTime(seconds: max(seconds(at: reading.timeline.segments[$0].start), 0.05), preferredTimescale: 600)) }
        boundaryObserver = player.addBoundaryTimeObserver(forTimes: times, queue: .main) { [weak self] in
            MainActor.assumeIsolated { self?.reachedBoundary() }
        }
        endToken = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.finishedPart() }
        }
        if first > recording.parts[index].lowerBound {
            await player.seek(to: CMTime(seconds: seconds(at: reading.timeline.segments[first].start), preferredTimescale: 600),
                              toleranceBefore: .zero, toleranceAfter: .zero)
            guard starts == mine else { return }
        }
        if state == .playing {
            player.playImmediately(atRate: Float(rate))
            run()
        }
        updateNowPlaying()
    }

    private func finishedPart() {
        guard let recording, part + 1 < recording.parts.count else {
            stop()
            return
        }
        let next = part + 1
        Task { await start(part: next, at: recording.parts[next].lowerBound) }
    }

    /// The second part is here, or isn't coming.
    private func arrived(_ file: URL?, for reading: Reading) {
        guard self.reading == reading, isStudio, recording != nil else { return }
        files[1] = file
        isRestMissing = file == nil
        guard isWaiting else { return }
        if file != nil {
            let first = segment
            Task { await start(part: 1, at: first) }
        } else if state == .playing {
            speakInstead(from: segment)
        }
    }

    private func removePlayer() {
        if let boundaryObserver { player?.removeTimeObserver(boundaryObserver) }
        boundaryObserver = nil
        if let endToken { NotificationCenter.default.removeObserver(endToken) }
        endToken = nil
        player?.pause()
        player = nil
    }

    private func reachedBoundary() {
        guard let reading, state == .playing else { return }
        segment = reading.timeline.index(at: position + 0.002)
    }

    // MARK: The iPhone's voice

    /// The best voice installed for the language: premium, then enhanced, then the built-in one.
    private static func voice(for language: String) -> AVSpeechSynthesisVoice? {
        let base = language.split(separator: "-").first.map(String.init) ?? language
        let all = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.split(separator: "-").first.map(String.init) == base }
        let exact = all.filter { $0.language == language }
        return (exact.isEmpty ? all : exact).max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: language)
    }

    private func speak(from index: Int) {
        guard let reading else { return }
        utterances = []
        synthesizer.stopSpeaking(at: .immediate)
        if tokens.isEmpty { observeSession() }
        let voice = Self.voice(for: reading.language)
        firstUtterance = index
        spoken = 0
        utterances = reading.timeline.segments[index...].map { part in
            let utterance = AVSpeechUtterance(string: part.text)
            utterance.voice = voice
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate + Float(rate - 1) * 0.2
            utterance.postUtteranceDelay = 0.4
            return utterance
        }
        utterances.forEach(synthesizer.speak)
        updateNowPlaying()
    }

    fileprivate func started(_ id: ObjectIdentifier) {
        guard let index = utterances.firstIndex(where: { ObjectIdentifier($0) == id }) else { return }
        segment = firstUtterance + index
        spoken = 0
        settle(at: position)
        if state == .playing { run(from: position) }
    }

    fileprivate func reached(_ fraction: Double, in id: ObjectIdentifier) {
        guard utterances.contains(where: { ObjectIdentifier($0) == id }) else { return }
        spoken = fraction
    }

    fileprivate func finished(_ id: ObjectIdentifier) {
        if let last = utterances.last, ObjectIdentifier(last) == id { stop() }
    }

    // MARK: Playhead

    private var position: Double {
        guard let reading, reading.timeline.segments.indices.contains(segment) else { return 0 }
        if isStudio {
            guard duration > 0, let player else { return reading.timeline.segments[segment].start }
            let span = span
            return min(max(span.from + (span.to - span.from) * player.currentTime().seconds / duration, 0), 1)
        }
        let part = reading.timeline.segments[segment]
        return part.start + (part.end - part.start) * spoken
    }

    private func settle(at value: Double) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { playhead = value }
    }

    /// One animation to the end of the recording, or of the part being read aloud.
    private func run(from start: Double? = nil) {
        guard let reading else { return }
        let start = start ?? position
        let end: Double
        let seconds: Double
        if isStudio {
            guard player != nil else { return }
            end = span.to
            seconds = (duration - self.seconds(at: start)) / rate
        } else {
            guard reading.timeline.segments.indices.contains(segment) else { return }
            let part = reading.timeline.segments[segment]
            end = part.end
            seconds = Double(part.text.count) / 14 / rate * (1 - spoken)
        }
        Task {
            // After the still frame, so the animation starts from the right place.
            await Task.yield()
            guard state == .playing else { return }
            withAnimation(.linear(duration: max(seconds, 0.1))) { playhead = end }
        }
    }

    // MARK: System

    private func activate() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
        connectRemote()
    }

    /// Calls and unplugged headphones pause the reading.
    private func observeSession() {
        let center = NotificationCenter.default
        tokens.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue
            if began { MainActor.assumeIsolated { self?.pause() } }
        })
        tokens.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let gone = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
            if gone { MainActor.assumeIsolated { self?.pause() } }
        })
    }

    private func connectRemote() {
        guard !hasRemote else { return }
        hasRemote = true
        let remote = MPRemoteCommandCenter.shared()
        func on(_ command: MPRemoteCommand, _ action: @escaping @MainActor @Sendable (ReadingPlayer) -> Void) {
            command.addTarget { @Sendable [weak self] _ in
                Task { @MainActor in
                    if let self { action(self) }
                }
                return .success
            }
        }
        on(remote.playCommand) { $0.resume() }
        on(remote.pauseCommand) { $0.pause() }
        on(remote.togglePlayPauseCommand) { $0.toggle() }
        on(remote.nextTrackCommand) { $0.skip(1) }
        on(remote.previousTrackCommand) { $0.skip(-1) }
    }

    private func updateNowPlaying() {
        guard let reading, state != .idle else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: reading.title,
            MPMediaItemPropertyArtist: "JustSummarize",
            MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? rate : 0,
        ]
        if isStudio {
            info[MPMediaItemPropertyPlaybackDuration] = duration
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = seconds(at: position)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

extension ReadingPlayer: AVSpeechSynthesizerDelegate {
    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in started(id) }
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in finished(id) }
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange,
                                              utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        let fraction = Double(characterRange.location) / Double(max((utterance.speechString as NSString).length, 1))
        Task { @MainActor in reached(fraction, in: id) }
    }
}
