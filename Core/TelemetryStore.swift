import Foundation
import Observation

public protocol AgentProvider: Sendable {
    var name: String { get }
    func read(at date: Date) async throws -> [AgentUsage]
}

public enum SourceMode: String, CaseIterable, Sendable {
    case automatic = "Automatic", live = "Live", demo = "Demo"
}

public enum SourceStatus: String, Error, Sendable {
    case connected = "Connected"
    case waiting = "Waiting for telemetry"
    case stale = "Stale"
    case denied = "Permission denied"
    case missing = "Not detected"
    case unsupported = "Unsupported format"
    case failed = "Read error"
}

public struct SourceHealth: Identifiable, Sendable {
    public let id: String
    public let status: SourceStatus
    public let updated: Date?
    public let windows: [String]
}

@MainActor @Observable
public final class TelemetryStore {
    private let providers: [any AgentProvider]
    private let demo: (any AgentProvider)?
    private let defaults: UserDefaults
    private var generation = 0
    public private(set) var mode: SourceMode
    public private(set) var usages: [AgentUsage] = []
    public private(set) var sources: [SourceHealth] = []
    public private(set) var now: Date
    public var lowest: AgentUsage? { usages.min { $0.remaining < $1.remaining } }
    public var isDemo: Bool { mode == .demo }
    public var updated: Date? { sources.compactMap(\.updated).max() }
    public static let freshness: TimeInterval = 3600

    public init(providers: [any AgentProvider], demo: (any AgentProvider)? = nil,
                defaults: UserDefaults = .standard, now: Date = Date()) {
        self.providers = providers
        self.demo = demo
        self.defaults = defaults
        self.now = now
        mode = demo == nil ? .live : SourceMode(rawValue: defaults.string(forKey: "sourceMode") ?? "") ?? .automatic
    }

    public func select(_ value: SourceMode) {
        guard mode != value, value != .demo || demo != nil else { return }
        generation += 1
        mode = value
        defaults.set(value.rawValue, forKey: "sourceMode")
        usages = []
        sources = []
    }

    public func refresh(at date: Date = Date()) async {
        generation += 1
        let request = generation
        var readings: [AgentUsage] = []
        var health: [SourceHealth] = []
        for provider in isDemo ? [demo].compactMap({ $0 }) : providers {
            guard !Task.isCancelled, generation == request else { return }
            var status = SourceStatus.waiting
            var updated = sources.first { $0.id == provider.name }?.updated
            var windows: [String] = []
            do {
                let rows = try await provider.read(at: date)
                if let latest = rows.compactMap({ $0.history.last?.time }).max() {
                    updated = latest
                    windows = rows.map(\.window)
                    let active = rows.filter {
                        $0.resetsAt > date && date.timeIntervalSince($0.history.last!.time) <= Self.freshness
                    }
                    status = active.isEmpty ? .stale : .connected
                    readings += active
                }
            } catch {
                status = error as? SourceStatus ?? .failed
            }
            health.append(.init(id: provider.name, status: status, updated: updated, windows: windows))
        }
        guard !Task.isCancelled, generation == request else { return }
        now = date
        usages = readings
        sources = health
    }
}
