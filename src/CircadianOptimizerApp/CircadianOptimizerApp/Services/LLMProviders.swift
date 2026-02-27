import Foundation

// MARK: - OpenAI Provider
/// OpenAI GPT integration for energy optimization coaching

class OpenAIProvider: LLMProvider {
    private let apiKey: String
    private let baseURL = "https://api.openai.com/v1/chat/completions"
    private let model: String

    init(model: String = "gpt-4o") {
        // Use our secure APIKeyManager
        self.apiKey = APIKeyManager.openAIAPIKey ?? ""
        self.model = model

    }

    func generateResponse(prompt: String) async throws -> String {

        // Check API key is available
        guard !apiKey.isEmpty else {
            print("[OpenAI] ERROR: No API key available")
            throw AIError.unauthorizedAccess
        }

        let messages = [
            [
                "role": "system",
                "content": prompt
            ]
        ]

        let requestBody: [String: Any] = [
            "model": model,
            "messages": messages,
            "max_tokens": 400, // More detailed responses with GPT-4o
            "temperature": 0.7,
            "top_p": 1.0,
            "frequency_penalty": 0.0,
            "presence_penalty": 0.0
        ]

        var request = URLRequest(url: URL(string: baseURL)!)
        request.httpMethod = "POST"

        let authHeader = "Bearer \(apiKey)"

        request.addValue(authHeader, forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("CircadianOptimizer/1.0", forHTTPHeaderField: "User-Agent")


        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        } catch {
            throw AIError.invalidResponse
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw AIError.networkError
            }

            // Handle different HTTP status codes

            switch httpResponse.statusCode {
            case 200:
                return try parseOpenAIResponse(data)
            case 401:
                throw AIError.unauthorizedAccess
            case 429:
                // Add delay for rate limits
                try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second delay
                throw AIError.rateLimitExceeded
            case 400...499:
                throw AIError.apiError("Client error: \(httpResponse.statusCode)")
            case 500...599:
                throw AIError.apiError("Server error: \(httpResponse.statusCode)")
            default:
                throw AIError.apiError("Unexpected status: \(httpResponse.statusCode)")
            }

        } catch let error as AIError {
            throw error
        } catch {
            throw AIError.networkError
        }
    }

    private func parseOpenAIResponse(_ data: Data) throws -> String {
        do {
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

            guard let json = json else {
                throw AIError.invalidResponse
            }

            // Check for API errors
            if let error = json["error"] as? [String: Any],
               let message = error["message"] as? String {
                throw AIError.apiError(message)
            }

            // Extract response
            guard let choices = json["choices"] as? [[String: Any]],
                  let firstChoice = choices.first,
                  let message = firstChoice["message"] as? [String: Any],
                  let content = message["content"] as? String else {
                throw AIError.invalidResponse
            }

            return content.trimmingCharacters(in: .whitespacesAndNewlines)

        } catch let error as AIError {
            throw error
        } catch {
            throw AIError.invalidResponse
        }
    }

    private static func getAPIKey() -> String {
        // Priority order for API key:
        // 1. Environment variable (for development)
        // 2. Keychain (for production)
        // 3. Bundle plist (for testing - NOT for production)

        // Check environment variable first
        if let envKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"], !envKey.isEmpty {
            return envKey
        }

        // Check keychain
        if let keychainKey = KeychainHelper.getAPIKey(service: "OpenAI") {
            return keychainKey
        }

        // Development fallback - load from Info.plist
        if let path = Bundle.main.path(forResource: "Info", ofType: "plist"),
           let plist = NSDictionary(contentsOfFile: path),
           let key = plist["OPENAI_API_KEY"] as? String, !key.isEmpty {
            return key
        }

        // For development - you can set this temporarily
        // IMPORTANT: Remove this before shipping to production
        return ""
    }
}

// MARK: - Claude Provider
/// Anthropic Claude integration for energy optimization coaching

class ClaudeProvider: LLMProvider {
    private let apiKey: String
    private let baseURL = "https://api.anthropic.com/v1/messages"
    private let model: String

    init(model: String = "claude-3-haiku-20240307") {
        self.apiKey = Self.getAPIKey()
        self.model = model
    }

    func generateResponse(prompt: String) async throws -> String {
        let requestBody: [String: Any] = [
            "model": model,
            "max_tokens": 250,
            "messages": [
                [
                    "role": "user",
                    "content": prompt
                ]
            ]
        ]

        var request = URLRequest(url: URL(string: baseURL)!)
        request.httpMethod = "POST"
        request.addValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.addValue("application/json", forHTTPHeaderField: "content-type")
        request.addValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        } catch {
            throw AIError.invalidResponse
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw AIError.networkError
            }

            switch httpResponse.statusCode {
            case 200:
                return try parseClaudeResponse(data)
            case 401:
                throw AIError.unauthorizedAccess
            case 429:
                // Add delay for rate limits
                try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second delay
                throw AIError.rateLimitExceeded
            case 400...499:
                throw AIError.apiError("Client error: \(httpResponse.statusCode)")
            case 500...599:
                throw AIError.apiError("Server error: \(httpResponse.statusCode)")
            default:
                throw AIError.apiError("Unexpected status: \(httpResponse.statusCode)")
            }

        } catch let error as AIError {
            throw error
        } catch {
            throw AIError.networkError
        }
    }

    private func parseClaudeResponse(_ data: Data) throws -> String {
        do {
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

            guard let json = json else {
                throw AIError.invalidResponse
            }

            // Check for API errors
            if let error = json["error"] as? [String: Any],
               let message = error["message"] as? String {
                throw AIError.apiError(message)
            }

            // Extract response from Claude format
            guard let content = json["content"] as? [[String: Any]],
                  let firstContent = content.first,
                  let text = firstContent["text"] as? String else {
                throw AIError.invalidResponse
            }

            return text.trimmingCharacters(in: .whitespacesAndNewlines)

        } catch let error as AIError {
            throw error
        } catch {
            throw AIError.invalidResponse
        }
    }

    private static func getAPIKey() -> String {
        // Similar to OpenAI, but for Claude
        if let envKey = ProcessInfo.processInfo.environment["CLAUDE_API_KEY"], !envKey.isEmpty {
            return envKey
        }

        if let keychainKey = KeychainHelper.getAPIKey(service: "Claude") {
            return keychainKey
        }

        if let path = Bundle.main.path(forResource: "Info", ofType: "plist"),
           let plist = NSDictionary(contentsOfFile: path),
           let key = plist["CLAUDE_API_KEY"] as? String, !key.isEmpty {
            return key
        }

        return ""
    }
}

// MARK: - Mock Provider for Testing
/// Mock LLM provider for testing and development

class MockLLMProvider: LLMProvider {
    private let responses: [String]
    private var currentIndex = 0

    init(responses: [String] = []) {
        self.responses = responses.isEmpty ? Self.defaultResponses : responses
    }

    func generateResponse(prompt: String) async throws -> String {
        // Simulate network delay
        try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second

        // Cycle through mock responses
        let response = responses[currentIndex % responses.count]
        currentIndex += 1

        return response
    }

    private static let defaultResponses = [
        "Your energy naturally peaks around this time due to your circadian rhythm, making it ideal for focused work. Based on your recent patterns, you typically perform 25% better during morning hours compared to afternoon sessions.",

        "This timing aligns with your cortisol levels, which are highest 2-3 hours after waking. Your brain's prefrontal cortex is most active now, perfect for tasks requiring sustained attention and complex thinking.",

        "Your afternoon energy dip is completely normal - it's when adenosine (sleepiness pressure) peaks and your core body temperature naturally drops. A brief recovery break now will help you maintain consistent energy for the rest of your day.",

        "Based on your sleep data, you're operating at optimal cognitive capacity right now. Your recent 8-hour sleep with good efficiency has primed your brain for peak performance in analytical tasks."
    ]
}

// MARK: - Keychain Helper
/// Secure storage for API keys

class KeychainHelper {
    static func saveAPIKey(_ key: String, service: String) -> Bool {
        let data = key.data(using: .utf8)!

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "api-key",
            kSecValueData as String: data
        ]

        // Delete existing item
        SecItemDelete(query as CFDictionary)

        // Add new item
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    static func getAPIKey(service: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "api-key",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let key = String(data: data, encoding: .utf8) {
            return key
        }

        return nil
    }

    static func deleteAPIKey(service: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "api-key"
        ]

        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess
    }
}

// MARK: - Provider Factory
/// Factory for creating appropriate LLM providers

enum LLMProviderType {
    case openAI
    case claude
    case mock
}

class LLMProviderFactory {
    static func createProvider(type: LLMProviderType = .openAI) -> LLMProvider {
        switch type {
        case .openAI:
            return OpenAIProvider()
        case .claude:
            return ClaudeProvider()
        case .mock:
            return MockLLMProvider()
        }
    }

    static func createBestAvailableProvider() -> LLMProvider {
        // Try OpenAI first, fall back to Claude, then mock for testing
        if OpenAIProvider.isAvailable() {
            return OpenAIProvider()
        } else if ClaudeProvider.isAvailable() {
            return ClaudeProvider()
        } else {
            #if DEBUG
            return MockLLMProvider()
            #else
            return MockLLMProvider()
            #endif
        }
    }
}

extension OpenAIProvider {
    static func isAvailable() -> Bool {
        return !getAPIKey().isEmpty
    }
}

extension ClaudeProvider {
    static func isAvailable() -> Bool {
        return !getAPIKey().isEmpty
    }
}