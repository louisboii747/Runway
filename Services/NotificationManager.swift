import Core

// Pure policy only. Demo data must never prompt for notification permission.
public enum NotificationManager {
    public static func crossed(from old: Double, to new: Double) -> [AlertThreshold] {
        AlertThreshold.allCases.filter { old < Double($0.rawValue) && Double($0.rawValue) <= new }
    }
}
