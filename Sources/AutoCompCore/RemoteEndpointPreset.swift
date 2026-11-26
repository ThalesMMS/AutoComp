import Foundation

public enum RemoteEndpointPreset: String, CaseIterable, Identifiable, Sendable {
    case lmStudio
    case ollama
    case llamaCpp
    case vLLMLocalAI
    case custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .lmStudio:
            return "LM Studio"
        case .ollama:
            return "Ollama"
        case .llamaCpp:
            return "llama.cpp server"
        case .vLLMLocalAI:
            return "vLLM / LocalAI"
        case .custom:
            return "Custom"
        }
    }

    public var defaultBaseURL: String? {
        switch self {
        case .lmStudio:
            return "http://127.0.0.1:1234"
        case .ollama:
            return "http://127.0.0.1:11434"
        case .llamaCpp:
            return "http://127.0.0.1:8080"
        case .vLLMLocalAI:
            return "http://127.0.0.1:8000"
        case .custom:
            return nil
        }
    }

    public func matches(baseURL: String) -> Bool {
        guard let defaultBaseURL else {
            return false
        }
        return defaultBaseURL == baseURL
    }

    public static func preset(forBaseURL baseURL: String) -> RemoteEndpointPreset {
        allCases.first(where: { $0.matches(baseURL: baseURL) }) ?? .custom
    }
}
