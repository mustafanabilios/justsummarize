import Core
import SwiftUI

struct RecordView: View {
    let onFinish: (URL) -> Void
    let onImport: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var recorder = AudioRecorder()
    @State private var error: AppError?
    @State private var recording: URL?

    var body: some View {
        @Bindable var settings = model.settings
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    LabeledContent("Spoken language") {
                        Picker("Spoken language", selection: $settings.spokenLanguage) {
                            ForEach(OutputLanguages.supported, id: \.self) { code in
                                Text(verbatim: LanguageNames.native(code)).tag(code)
                            }
                        }
                        .labelsHidden()
                    }
                    .card()
                    .disabled(recorder.isRecording)

                    waveform
                    // Rendered by the system clock, so no timer of our own is needed.
                    Group {
                        if let start = recorder.startedAt {
                            Text(start, style: .timer)
                        } else {
                            Text(verbatim: "0:00")
                        }
                    }
                    .font(.largeTitle.weight(.semibold))
                    .monospacedDigit()

                    recordButton

                    if let error {
                        Text(verbatim: error.message).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
                    }
                    if let recording, !recorder.isRecording {
                        Button("Summarize recording") { onFinish(recording) }
                            .buttonStyle(PrimaryButtonStyle())
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    Button("Import an audio file", systemImage: "folder", action: onImport)
                        .frame(minHeight: 44)
                        .disabled(recorder.isRecording)
                }
                .padding(Theme.spacing)
                .animation(Motion.bouncy, value: recorder.isRecording)
            }
            .pageBackground()
            .navigationTitle("Voice")
            // The microphone and the newsreader can't share the room.
            .onAppear { model.news.player.pause() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Never records in the background.
            if phase == .background { finishRecording() }
        }
        .onDisappear { recorder.stop() }
        .sensoryFeedback(.impact(weight: .medium), trigger: recorder.isRecording)
        .interactiveDismissDisabled(recorder.isRecording)
    }

    private var waveform: some View {
        HStack(spacing: 4) {
            ForEach(Array(recorder.levels.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .fill(recorder.isRecording ? Theme.accentFill : Theme.accentSoft)
                    .frame(maxWidth: .infinity)
                    .frame(height: 6 + CGFloat(level) * 90)
            }
        }
        .frame(height: 100)
        .animation(reduceMotion ? nil : .spring(response: 0.18, dampingFraction: 0.7), value: recorder.levels)
        .accessibilityHidden(true)
    }

    private var recordButton: some View {
        Button {
            if recorder.isRecording {
                finishRecording()
            } else {
                Task {
                    error = nil
                    recording = nil
                    do { try await recorder.start() } catch let failure as AppError { error = failure } catch { self.error = .microphoneDenied }
                }
            }
        } label: {
            ZStack {
                Circle().stroke(Theme.danger.opacity(0.35), lineWidth: 4).frame(width: 88, height: 88)
                RoundedRectangle(cornerRadius: recorder.isRecording ? 8 : 36)
                    .fill(Theme.danger)
                    .frame(width: recorder.isRecording ? 34 : 72, height: recorder.isRecording ? 34 : 72)
            }
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9))
        .accessibilityLabel(recorder.isRecording ? "Stop recording" : "Start recording")
    }

    private func finishRecording() {
        guard recorder.isRecording else { return }
        recording = recorder.stop()
    }
}
