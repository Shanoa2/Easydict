//
//  OpenAICompatibleTTSSettingsView.swift
//  Easydict
//
//  Copyright © 2026 izual. All rights reserved.
//

import AVFoundation
import Defaults
import SFSafeSymbols
import SwiftUI

// MARK: - OpenAICompatibleTTSSettingsView

/// Edits the OpenAI-compatible TTS request settings and previews the result.
struct OpenAICompatibleTTSSettingsView: View {
    // MARK: Internal

    var body: some View {
        VStack(spacing: 0) {
            Text("setting.tts_service.options.openai_compatible")
                .font(.headline)
                .padding()

            Form {
                Section {
                    endpointRow
                    apiKeyRow
                } header: {
                    Text("setting.tts.openai_compatible.connection_header")
                }

                Section {
                    modelRow
                    voiceRow
                    speedRow
                    instructionsRow
                } header: {
                    Text("setting.tts.openai_compatible.speech_header")
                } footer: {
                    Text("setting.tts.openai_compatible.usage_note")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    previewRow
                } header: {
                    Text("setting.tts.openai_compatible.preview_header")
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack {
                Spacer()
                Button("setting.sheet.done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 640, height: 680)
        .onExitCommand {
            dismiss()
        }
        .onDisappear {
            previewTask?.cancel()
            previewPlayer?.stop()
        }
    }

    // MARK: Private

    private enum PreviewState: Equatable {
        case idle
        case loading
        case failed(String)
    }

    @Environment(\.dismiss) private var dismiss

    @State private var previewText = String(localized: "setting.tts.openai_compatible.preview_text_default")
    @State private var previewState = PreviewState.idle
    @State private var previewPlayer: AVAudioPlayer?
    @State private var previewTask: Task<(), Never>?

    @Default(.openAICompatibleTTSEndpoint) private var endpoint
    @Default(.openAICompatibleTTSAPIKey) private var apiKey
    @Default(.openAICompatibleTTSModel) private var model
    @Default(.openAICompatibleTTSVoice) private var voice
    @Default(.openAICompatibleTTSSpeed) private var speed
    @Default(.openAICompatibleTTSInstructions) private var instructions
}

extension OpenAICompatibleTTSSettingsView {
    private var endpointRow: some View {
        LabeledContent {
            TextField(
                text: $endpoint,
                prompt: Text(verbatim: "http://127.0.0.1:8880/v1/audio/speech")
            ) {
                EmptyView()
            }
            .frame(width: 300)
        } label: {
            AdvancedTabItemView(
                color: .blue,
                icon: .network,
                labelText: "setting.tts.openai_compatible.endpoint",
                subtitleText: "setting.tts.openai_compatible.endpoint_desc"
            )
        }
    }

    private var apiKeyRow: some View {
        LabeledContent {
            SecureTextField(
                title: "setting.tts.openai_compatible.api_key",
                placeholder: String(localized: "setting.tts.openai_compatible.api_key_placeholder"),
                text: $apiKey
            )
            .labelsHidden()
            .frame(width: 300)
        } label: {
            AdvancedTabItemView(
                color: .orange,
                icon: .keyFill,
                labelText: "setting.tts.openai_compatible.api_key"
            )
        }
    }

    private var modelRow: some View {
        LabeledContent {
            TextField(text: $model, prompt: Text(verbatim: "kokoro")) {
                EmptyView()
            }
            .frame(width: 300)
        } label: {
            AdvancedTabItemView(
                color: .purple,
                icon: .cpu,
                labelText: "setting.tts.openai_compatible.model"
            )
        }
    }

    private var voiceRow: some View {
        LabeledContent {
            TextField(text: $voice, prompt: Text(verbatim: "af_heart")) {
                EmptyView()
            }
            .frame(width: 300)
        } label: {
            AdvancedTabItemView(
                color: .indigo,
                icon: .waveform,
                labelText: "setting.tts.openai_compatible.voice"
            )
        }
    }

    private var speedRow: some View {
        LabeledContent {
            HStack {
                Slider(value: $speed, in: 0.5 ... 2.0, step: 0.05)
                Text(verbatim: String(format: "%.2f×", speed))
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
            .frame(width: 300)
        } label: {
            AdvancedTabItemView(
                color: .green,
                icon: .speedometer,
                labelText: "setting.tts.openai_compatible.speed"
            )
        }
    }

    private var instructionsRow: some View {
        LabeledContent {
            TextField(
                text: $instructions,
                prompt: Text("setting.tts.openai_compatible.instructions_placeholder")
            ) {
                EmptyView()
            }
            .frame(width: 300)
        } label: {
            AdvancedTabItemView(
                color: .mint,
                icon: .textBubble,
                labelText: "setting.tts.openai_compatible.instructions",
                subtitleText: "setting.tts.openai_compatible.instructions_desc"
            )
        }
    }

    private var previewRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField(text: $previewText) {
                    EmptyView()
                }
                .textFieldStyle(.roundedBorder)
                Button {
                    previewTask = Task { await playPreview() }
                } label: {
                    if previewState == .loading {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("setting.tts.openai_compatible.play", systemSymbol: .playFill)
                    }
                }
                .disabled(previewState == .loading || previewText.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if case let .failed(message) = previewState {
                Text(verbatim: message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            }
        }
    }

    @MainActor
    private func playPreview() async {
        previewPlayer?.stop()
        previewState = .loading

        do {
            let filePath = try await OpenAICompatibleTTSService().synthesizeAudioFile(
                previewText,
                language: .auto,
                configuration: OpenAICompatibleTTSConfiguration()
            )
            guard !Task.isCancelled else { return }

            let player: AVAudioPlayer
            do {
                player = try AVAudioPlayer(data: Data(contentsOf: URL(fileURLWithPath: filePath)))
            } catch {
                // Drop undecodable audio so the next preview requests it again.
                try? FileManager.default.removeItem(atPath: filePath)
                throw error
            }
            previewPlayer = player
            player.play()
            previewState = .idle
        } catch {
            previewState = .failed(error.localizedDescription)
        }
    }
}
