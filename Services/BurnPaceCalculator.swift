import Core
import Foundation

public enum BurnPaceCalculator {
    public static func estimate(_ usage: AgentUsage, at date: Date) -> BurnPace? {
        guard let first = usage.history.first, let last = usage.history.last,
              first.time < last.time, last.used >= first.used, date < usage.resetsAt else { return nil }
        let rate = (last.used - first.used) * 3600 / last.time.timeIntervalSince(first.time)
        let projected = rate * usage.resetsAt.timeIntervalSince(date) / 3600
        return BurnPace(pointsPerHour: rate, runsOutEarly: projected > usage.remaining)
    }
}
