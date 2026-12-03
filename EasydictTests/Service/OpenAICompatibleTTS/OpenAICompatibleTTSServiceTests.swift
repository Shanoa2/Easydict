//
//  OpenAICompatibleTTSServiceTests.swift
//  EasydictTests
//
//  Copyright © 2026 izual. All rights reserved.
//

import AVFoundation
@testable import Easydict
import Foundation
import Testing

// MARK: - OpenAICompatibleTTSServiceTests

@Suite("OpenAICompatibleTTSService", .serialized)
struct OpenAICompatibleTTSServiceTests {
    // MARK: Internal

    @Test(
        "missing endpoint, model, or voice is rejected",
        arguments: [
            ("", "kokoro", "af_heart"),
            ("http://127.0.0.1:8880/v1/audio/speech", " ", "af_heart"),
            ("http://127.0.0.1:8880/v1/audio/speech", "kokoro", ""),
        ]
    )
    func rejectsIncompleteSettings(endpoint: String, model: String, voice: String) {
        #expect(throws: QueryError.self) {
            try makeConfiguration(endpoint: endpoint, model: model, voice: voice).speechRequest(text: "hello")
        }
    }

    @Test("speed is clamped to the accepted range")
    func clampsSpeed() {
        #expect(makeConfiguration(speed: 9).speed == OpenAICompatibleTTSConfiguration.speedRange.upperBound)
        #expect(makeConfiguration(speed: 0).speed == OpenAICompatibleTTSConfiguration.speedRange.lowerBound)
    }

    @Test("request omits optional fields at their defaults")
    func requestOmitsDefaultOptionalFields() throws {
        let request = try makeConfiguration().speechRequest(text: "hello")
        let body = try requestBody(request)

        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "http://127.0.0.1:8880/v1/audio/speech")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(body["model"] as? String == "kokoro")
        #expect(body["input"] as? String == "hello")
        #expect(body["voice"] as? String == "af_heart")
        #expect(body["response_format"] as? String == "mp3")
        #expect(body["speed"] == nil)
        #expect(body["instructions"] == nil)
    }

    @Test("request sends the API key, speed, and instructions")
    func requestIncludesConfiguredOptions() throws {
        let configuration = makeConfiguration(apiKey: " sk-test ", speed: 1.5, instructions: "Speak slowly.")
        let request = try configuration.speechRequest(text: "hello")
        let body = try requestBody(request)

        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer sk-test")
        #expect(body["speed"] as? Double == 1.5)
        #expect(body["instructions"] as? String == "Speak slowly.")
    }

    @Test("non-HTTP endpoints are rejected", arguments: ["ftp://example.com/speech", "not a url", "/v1/audio/speech"])
    func rejectsInvalidEndpoint(endpoint: String) {
        #expect(throws: QueryError.self) {
            try makeConfiguration(endpoint: endpoint).speechRequest(text: "hello")
        }
    }

    @Test("cache key changes with any voice setting")
    func cacheKeyTracksSettings() {
        let base = makeConfiguration()

        #expect(base.cacheKey(for: "hello") == makeConfiguration().cacheKey(for: "hello"))
        #expect(base.cacheKey(for: "hello") != base.cacheKey(for: "hello!"))
        #expect(base.cacheKey(for: "hello") != makeConfiguration(voice: "af_bella").cacheKey(for: "hello"))
        #expect(base.cacheKey(for: "hello") != makeConfiguration(speed: 1.2).cacheKey(for: "hello"))
        #expect(base.cacheKey(for: "hello") != makeConfiguration(instructions: "Calm.").cacheKey(for: "hello"))
    }

    @Test("error bodies from OpenAI and compatible servers become readable messages")
    func parsesErrorMessages() {
        let service = OpenAICompatibleTTSService()
        let openAIError = Data(#"{"error":{"message":"You have no credits remaining.","type":"insufficient_quota"}}"#
            .utf8)
        let fastAPIError = Data(#"{"detail":"Voice not found"}"#.utf8)

        #expect(service.apiErrorMessage(from: openAIError) == "You have no credits remaining.")
        #expect(service.apiErrorMessage(from: fastAPIError) == "Voice not found")
        #expect(service.apiErrorMessage(from: Data("Bad Gateway".utf8)) == "Bad Gateway")
        #expect(service.apiErrorMessage(from: nil) == nil)
    }

    @Test("factory resolves the TTS-only service without listing it as a query service")
    func factoryResolvesTTSOnlyService() {
        let factory = QueryServiceFactory.shared

        #expect(factory.ttsService(withTypeId: ServiceType.openAICompatibleTTS.rawValue) is OpenAICompatibleTTSService)
        #expect(factory.ttsService(withTypeId: ServiceType.youdao.rawValue) is YoudaoService)
        #expect(factory.service(withTypeId: ServiceType.openAICompatibleTTS.rawValue) == nil)
        #expect(!factory.allServiceTypes.contains(.openAICompatibleTTS))
    }

    @Test("default TTS setting round-trips the new service type")
    func ttsServiceTypeBridgeRoundTrips() {
        let bridge = TTSServiceType.bridge
        let serialized = bridge.serialize(.openAICompatible)

        #expect(serialized == ServiceType.openAICompatibleTTS.rawValue)
        #expect(bridge.deserialize(serialized) == .openAICompatible)
    }

    @Test(
        "configured endpoint synthesizes playable audio",
        .tags(.integration, .requiresLocalEnvironment)
    )
    func synthesizesPlayableAudio() async throws {
        let service = OpenAICompatibleTTSService()
        let configuration = OpenAICompatibleTTSConfiguration()
        let text = "Easydict speech check \(UUID().uuidString.prefix(8))"

        let filePath = try await service.synthesizeAudioFile(text, language: .english, configuration: configuration)
        defer { try? FileManager.default.removeItem(atPath: filePath) }

        let player = try AVAudioPlayer(data: Data(contentsOf: URL(fileURLWithPath: filePath)))
        #expect(player.duration > 0.3)
    }

    // MARK: Private

    private func makeConfiguration(
        endpoint: String = "http://127.0.0.1:8880/v1/audio/speech",
        apiKey: String = "",
        model: String = "kokoro",
        voice: String = "af_heart",
        speed: Double = 1.0,
        instructions: String = ""
    )
        -> OpenAICompatibleTTSConfiguration {
        OpenAICompatibleTTSConfiguration(
            endpoint: endpoint,
            apiKey: apiKey,
            model: model,
            voice: voice,
            speed: speed,
            instructions: instructions
        )
    }

    private func requestBody(_ request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}
