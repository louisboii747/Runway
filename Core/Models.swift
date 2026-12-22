import Foundation

public enum AlertThreshold: Int, CaseIterable, Identifiable, Sendable {
    case half = 50, threeQuarters = 75, nearLimit = 90
    public var id: Int { rawValue }
}

public struct SessionWasteMetric: Sendable {
    public let contextTokens: Int
    public let repeatedTokens: Int

    public init(contextTokens: Int, repeatedTokens: Int) {
        self.contextTokens = contextTokens
        self.repeatedTokens = repeatedTokens
    }
}

public struct Sample: Sendable {
    public let time: Date
    public let used: Double

    public init(time: Date, used: Double) {
        self.time = time
        self.used = used
    }
}

public struct BurnPace: Sendable {
    public let pointsPerHour: Double
    public let runsOutEarly: Bool

    public init(pointsPerHour: Double, runsOutEarly: Bool) {
        self.pointsPerHour = pointsPerHour
        self.runsOutEarly = runsOutEarly
    }
}

public struct AgentUsage: Identifiable, Sendable {
    public let agent: String
    public let window: String
    public let resetsAt: Date
    public let history: [Sample]
    public let waste: SessionWasteMetric?
    public var id: String { agent + "/" + window }
    public var remaining: Double { 100 - (history.last?.used ?? 0) }

    // One series per window, oldest first. Unknown quota belongs in source health.
    public init?(agent: String, window: String, resetsAt: Date, history: [Sample],
                 waste: SessionWasteMetric? = nil) {
        guard let last = history.last, last.time < resetsAt,
              history.allSatisfy({ (0...100).contains($0.used) }),
              zip(history, history.dropFirst()).allSatisfy({ $0.time < $1.time })
        else { return nil }
        self.agent = agent
        self.window = window
        self.resetsAt = resetsAt
        self.history = history
        self.waste = waste
    }

    public func countdown(at now: Date) -> String {
        let minutes = Int(ceil(resetsAt.timeIntervalSince(now) / 60))
        if minutes <= 0 { return "Reset due" }
        if minutes >= 1440 { return "\(minutes / 1440)d \(minutes % 1440 / 60)h" }
        if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
        return "\(minutes)m"
    }
}
