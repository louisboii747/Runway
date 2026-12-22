import Core
import Foundation

// Deliberately inert until each format has sanitised fixture coverage.
public struct ClaudeProvider: AgentProvider {
    public let name = "Claude Code"
    public init() {}
    public func read(at date: Date) async throws -> [AgentUsage] { [] }
}

public struct CodexProvider: AgentProvider {
    public let name = "Codex"
    public init() {}
    public func read(at date: Date) async throws -> [AgentUsage] { [] }
}

public struct GeminiProvider: AgentProvider {
    public let name = "Gemini CLI"
    public init() {}
    public func read(at date: Date) async throws -> [AgentUsage] { [] }
}

public struct CursorProvider: AgentProvider {
    public let name = "Cursor"
    public init() {}
    public func read(at date: Date) async throws -> [AgentUsage] { [] }
}
