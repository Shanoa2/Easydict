//
//  OpenAICompatibleTTSConfiguration.swift
//  Easydict
//
//  Copyright © 2026 izual. All rights reserved.
//

import Defaults
import Foundation

// MARK: - OpenAICompatibleTTSConfiguration

/// Request settings for an OpenAI-compatible `/v1/audio/speech` endpoint.
///
/// The endpoint, model, and voice have no defaults because compatible services use
/// different values, and OpenAI retires its own speech models on 2027-01-06.
struct OpenAICompatibleTTSConfiguration: Equatable {
    // MARK: Lifecycle

    init(
        endpoint: String,
        apiKey: String,
        model: String,
        voice: String,
        speed: Double,
        instructions: String
    ) {
        self.endpoint = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        self.voice = voice.trimmingCharacters(in: .whitespacesAndNewlines)
        self.speed = min(max(speed, Self.speedRange.lowerBound), Self.speedRange.upperBound)
        self.instructions = instructions.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Reads the current user settings.
    init() {
        self.init(
            endpoint: Defaults[.openAICompatibleTTSEndpoint],
            apiKey: Defaults[.openAICompatibleTTSAPIKey],
            model: Defaults[.openAICompatibleTTSModel],
            voice: Defaults[.openAICompatibleTTSVoice],
            speed: Defaults[.openAICompatibleTTSSpeed],
            instructions: Defaults[.openAICompatibleTTSInstructions]
        )
    }

    // MARK: Internal

    /// Speed range accepted by the OpenAI speech API.
    static let speedRange: ClosedRange<Double> = 0.25 ... 4.0
    /// Maximum input length accepted by the OpenAI speech API.
    static let maxInputLength = 4096

    let endpoint: String
    let apiKey: String
    let model: String
    let voice: String
    let speed: Double
    let instructions: String

    /// Builds the speech request for already trimmed input text.
    func speechRequest(text: String) throws -> URLRequest {
        guard !endpoint.isEmpty, !model.isEmpty, !voice.isEmpty else {
            throw QueryError(
                type: .parameter,
                message: String(localized: "setting.tts.openai_compatible.error.incomplete_settings")
            )
        }

        guard let url = URL(string: endpoint),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil
        else {
            throw QueryError(
                type: .parameter,
                message: String(localized: "setting.tts.openai_compatible.error.invalid_endpoint")
            )
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // Self-hosted servers may load the model on their first request.
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(requestBody(text: text))
        return request
    }

    /// Identifies cached audio, so changing any voice setting synthesizes new audio.
    func cacheKey(for text: String) -> String {
        [endpoint, model, voice, String(speed), instructions, text].joined(separator: "\u{1F}")
    }

    // MARK: Private

    /// Optional fields are omitted at their defaults so stricter compatible servers accept the request.
    private struct RequestBody: Encodable {
        enum CodingKeys: String, CodingKey {
            case model, input, voice, speed, instructions
            case responseFormat = "response_format"
        }

        let model: String
        let input: String
        let voice: String
        let responseFormat: String
        let speed: Double?
        let instructions: String?
    }

    private func requestBody(text: String) -> RequestBody {
        RequestBody(
            model: model,
            input: text,
            voice: voice,
            responseFormat: "mp3",
            speed: speed == 1.0 ? nil : speed,
            instructions: instructions.isEmpty ? nil : instructions
        )
    }
}
