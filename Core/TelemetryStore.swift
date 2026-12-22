import Foundation
import Observation

public protocol AgentProvider: Sendable {
    var name: String { get }
    func read(at date: Date) async throws -> [AgentUsage]
}

public struct SourceHealth: Identifiable, Sendable {
    public let id: String
    public let status: String
}

@MainActor @Observable
public final class TelemetryStore {
    private let providers: [any AgentProvider]
    public private(set) var usages: [AgentUsage] = []
    public private(set) var sources: [SourceHealth] = []
    public private(set) var now: Date
    public var lowest: AgentUsage? { usages.min { $0.remaining < $1.remaining } }

    public init(providers: [any AgentProvider], now: Date = Date()) {
        self.providers = providers
        self.now = now
    }

    public func refresh(at date: Date = Date()) async {
        var readings: [AgentUsage] = []
        var health: [SourceHealth] = []
        for provider in providers {
            do {
                let rows = try await provider.read(at: date).filter { $0.resetsAt > date }
                readings += rows
                health.append(.init(id: provider.name, status: rows.isEmpty ? "No active quota" : "Available"))
            } catch {
                health.append(.init(id: provider.name, status: "Unavailable"))
            }
        }
        now = date
        usages = readings
        sources = health
    }
}
