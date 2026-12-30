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

    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var duration = 0.0
    @ObservationIgnored private var boundaryObserver: Any?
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

    /// - Parameter recording: the MP3, or `nil` for the iPhone's voice.
    public func play(_ reading: Reading, recording: URL?) async {
        stop()
        self.reading = reading
        segment = 0
        playhead = 0
        activate()
        if let recording {
            let asset = AVURLAsset(url: recording)
            let seconds = (try? await asset.load(.duration))?.seconds ?? 0
            guard self.reading == reading else { return }
            if seconds.isFinite, seconds > 1 {
                startRecording(asset, seconds: seconds)
                return
            }
        }
        isStudio = false
        state = .playing
        speak(from: 0)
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
            player?.playImmediately(atRate: Float(rate))
        } else {
            synthesizer.continueSpeaking()
        }
        run()
        updateNowPlaying()
    }

    public func stop() {
        if let boundaryObserver { player?.removeTimeObserver(boundaryObserver) }
        boundaryObserver = nil
        tokens.forEach(NotificationCenter.default.removeObserver)
        tokens = []
        player?.pause()
        player = nil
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
        segment = index
        let start = reading.timeline.segments[index].start
        if isStudio {
            player?.seek(to: CMTime(seconds: start * duration, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            settle(at: start)
            if state == .playing { run(from: start) }
        } else {
            state = .playing
            speak(from: index)
        }
        updateNowPlaying()
    }

    // MARK: The recording

    private func startRecording(_ asset: AVURLAsset, seconds: Double) {
        guard let reading else { return }
        let item = AVPlayerItem(asset: asset)
        item.audioTimePitchAlgorithm = .timeDomain
        let player = AVPlayer(playerItem: item)
        self.player = player
        duration = seconds
        isStudio = true
        state = .playing
        let starts = reading.timeline.segments.map { NSValue(time: CMTime(seconds: max($0.start * seconds, 0.05), preferredTimescale: 600)) }
        boundaryObserver = player.addBoundaryTimeObserver(forTimes: starts, queue: .main) { [weak self] in
            MainActor.assumeIsolated { self?.reachedBoundary() }
        }
        let center = NotificationCenter.default
        tokens.append(center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        })
        observeSession()
        player.playImmediately(atRate: Float(rate))
        run()
        updateNowPlaying()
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
            guard duration > 0, let player else { return 0 }
            return min(max(player.currentTime().seconds / duration, 0), 1)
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
            end = 1
            seconds = (1 - start) * duration / rate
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
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = position * duration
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
