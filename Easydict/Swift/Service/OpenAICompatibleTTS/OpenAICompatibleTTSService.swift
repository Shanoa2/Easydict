//
//  OpenAICompatibleTTSService.swift
//  Easydict
//
//  Copyright © 2026 izual. All rights reserved.
//

import Alamofire
import Foundation

// MARK: - OpenAICompatibleTTSService

/// Speaks text through an OpenAI-compatible `/v1/audio/speech` endpoint.
///
/// This service only provides text-to-speech. It is resolved by
/// `QueryServiceFactory.ttsService(withTypeId:)` and is not listed as a query service.
@objc(EZOpenAICompatibleTTSService)
@objcMembers
final class OpenAICompatibleTTSService: QueryService {
    // MARK: Internal

    override func serviceType() -> ServiceType {
        .openAICompatibleTTS
    }

    override func name() -> String {
        String(localized: "setting.tts_service.options.openai_compatible")
    }

    override func supportLanguagesDictionary() -> MMOrderedDictionary {
        MMOrderedDictionary()
    }

    override func supportedQueryType() -> EZQueryTextType {
        []
    }

    override func intelligentQueryTextType() -> EZQueryTextType {
        []
    }

    override func translate(
        _ text: String,
        from: Language,
        to: Language
    ) async throws
        -> QueryResult {
        throw QueryError(type: .unsupportedQueryType)
    }

    /// Returns a local audio file path synthesized with the current settings.
    override func textToAudio(
        _ text: String,
        fromLanguage: Language,
        accent: String?
    ) async throws
        -> String? {
        try await synthesizeAudioFile(
            text,
            language: fromLanguage,
            configuration: OpenAICompatibleTTSConfiguration()
        )
    }

    /// Synthesizes audio, reusing a cached file for identical text and settings.
    ///
    /// The model detects the spoken language itself; `language` only names the cache file.
    func synthesizeAudioFile(
        _ text: String,
        language: Language,
        configuration: OpenAICompatibleTTSConfiguration
    ) async throws
        -> String {
        let input = (text as NSString).trimmingToMaxLength(OpenAICompatibleTTSConfiguration.maxInputLength)
        guard !input.isEmpty else {
            throw QueryError(type: .parameter)
        }

        let filePath = audioPlayer.getWordAudioFilePath(
            configuration.cacheKey(for: input),
            language: language,
            accent: nil,
            serviceType: serviceType()
        )
        if FileManager.default.fileExists(atPath: filePath) {
            return filePath
        }

        let audioData = try await requestAudioData(configuration.speechRequest(text: input))
        try audioData.write(to: URL(fileURLWithPath: filePath), options: .atomic)
        return filePath
    }

    /// Extracts a readable message from an error body returned by OpenAI or a compatible server.
    func apiErrorMessage(from data: Data?) -> String? {
        guard let data, !data.isEmpty else { return nil }

        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let error = object["error"] as? [String: Any], let message = error["message"] as? String {
                return message
            }
            for key in ["error", "detail", "message"] {
                if let message = object[key] as? String {
                    return message
                }
            }
        }

        let text = String(decoding: data.prefix(500), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    // MARK: Private

    private func requestAudioData(_ request: URLRequest) async throws -> Data {
        let response = await AF.request(request).serializingData().response

        // A session task error after the headers arrive means the body is truncated.
        if let error = response.error, response.response == nil || error.isSessionTaskError {
            throw QueryError(type: .api, message: error.localizedDescription)
        }

        let statusCode = response.response?.statusCode ?? 0
        let mimeType = response.response?.mimeType ?? ""
        let isTextBody = mimeType.hasPrefix("application/json") || mimeType.hasPrefix("text/")
        guard 200 ..< 300 ~= statusCode, !isTextBody, let data = response.data, !data.isEmpty else {
            // Streaming servers can send 200 before generation fails, leaving an empty body.
            let isEmptySuccess = 200 ..< 300 ~= statusCode && !isTextBody
            let message = isEmptySuccess
                ? String(localized: "setting.tts.openai_compatible.error.empty_audio")
                : apiErrorMessage(from: response.data) ?? HTTPURLResponse.localizedString(forStatusCode: statusCode)
            logError("OpenAI-compatible TTS failed (\(statusCode)): \(message)")
            throw QueryError(type: .api, message: "HTTP \(statusCode): \(message)")
        }

        return data
    }
}
