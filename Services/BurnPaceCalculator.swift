import Core
import Foundation

public enum BurnPaceCalculator {
    public static func estimate(_ usage: AgentUsage, at date: Date) -> BurnPace? {
        guard let first = usage.history.first, let last = usage.history.last,
              last.time.timeIntervalSince(first.time) >= 60, last.time <= date,
              zip(usage.history, usage.history.dropFirst()).allSatisfy({ $0.used <= $1.used }), date < usage.resetsAt else { return nil }
        let rate = (last.used - first.used) * 3600 / last.time.timeIntervalSince(first.time)
        let projected = rate * usage.resetsAt.timeIntervalSince(date) / 3600
        return BurnPace(pointsPerHour: rate, runsOutEarly: projected > usage.remaining)
    }
}
