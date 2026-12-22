import Core
import Foundation

public struct MockAgentProvider: AgentProvider {
    public let name = "Demo data"
    private let start: Date
    public init(start: Date = Date()) { self.start = start }

    public func read(at date: Date) async throws -> [AgentUsage] {
        let specs: [(String, String, Int, Int, Double, Double, Int, Int)] = [
            ("Claude", "5h", 300, 72, 72, 26, 158000, 42000),
            ("Codex", "5h", 300, 163, 43, 9, 61000, 4800),
            ("Gemini", "7d", 10080, 3360, 21, 0.4, 31500, 1100)
        ]
        return specs.compactMap { agent, window, duration, left, used, rate, tokens, repeated in
            let elapsed = max(0, date.timeIntervalSince(start) / 60)
            let offset = elapsed + Double(duration - left)
            let position = offset.truncatingRemainder(dividingBy: Double(duration))
            let reset = date.addingTimeInterval((Double(duration) - position) * 60)
            let current = offset < Double(duration) ? used + elapsed * rate / 60 : position * rate / 60
            let history = (0...12).reversed().compactMap { index -> Sample? in
                let minutes = Double(index * 5)
                guard minutes <= position else { return nil }
                let delta = rate * pow(minutes / 60, 1.35)
                return Sample(time: date.addingTimeInterval(-60 * minutes),
                              used: min(100, max(0, current - delta)))
            }
            return AgentUsage(agent: agent, window: window, resetsAt: reset, history: history,
                              waste: .init(contextTokens: tokens, repeatedTokens: repeated))
        }
    }
}
