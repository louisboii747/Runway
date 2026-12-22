import Foundation
import Core

public actor CodexProvider: AgentProvider {
    public let name = "Codex"
    private let discovery: CodexDiscovery
    private var reader = CodexReader()

    public init(sessions: URL? = nil) {
        discovery = sessions.map(CodexDiscovery.init) ?? .local
    }

    public func read(at date: Date) async throws -> [AgentUsage] {
        let points: Set<QuotaPoint>
        do {
            points = try reader.read(discovery.recentFiles(), now: date)
        } catch CocoaError.fileReadNoSuchFile {
            throw SourceStatus.missing
        } catch CocoaError.fileReadNoPermission {
            throw SourceStatus.denied
        }
        guard let latest = points.max(by: { ($0.time, $0.scope) < ($1.time, $1.scope) }) else { return [] }
        let selected = points.filter { $0.scope == latest.scope }
        let windows = Dictionary(grouping: selected, by: \.minutes)
        return windows.keys.sorted().compactMap { minutes in
            let ordered = windows[minutes, default: []].sorted {
                ($0.time, $0.used, $0.reset) > ($1.time, $1.used, $1.reset)
            }
            guard let newest = ordered.first else { return nil }
            var history: [Sample] = []
            for point in ordered {
                guard point.reset == newest.reset else { break }
                if let previous = history.last {
                    guard point.used <= previous.used else { break }
                    if previous.time == point.time { continue }
                }
                history.append(Sample(time: point.time, used: point.used))
            }
            let label = minutes.isMultiple(of: 1440) ? "\(minutes / 1440)d"
                : minutes.isMultiple(of: 60) ? "\(minutes / 60)h" : "\(minutes)m"
            return AgentUsage(agent: name, window: label, resetsAt: newest.reset, history: history.reversed())
        }
    }
}
