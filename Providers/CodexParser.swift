import Foundation

struct QuotaPoint: Hashable {
    let scope: Int
    let time: Date
    let minutes: Int
    let reset: Date
    let used: Double
}

struct CodexParser {
    private struct Event: Decodable {
        let timestamp: String
        let type: String
        let payload: Payload
        let account_id: String?
    }

    private struct Payload: Decodable {
        let type: String
        let rate_limits: Limits?
        let account_id: String?
    }

    private struct Limits: Decodable {
        let limit_id: String?
        let account_id: String?
        let plan_type: String?
        let primary: Window?
        let secondary: Window?

        enum CodingKeys: String, CodingKey {
            case limit_id, account_id, plan_type, primary, secondary
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            limit_id = try values.decodeIfPresent(String.self, forKey: .limit_id)
            account_id = try values.decodeIfPresent(String.self, forKey: .account_id)
            plan_type = try values.decodeIfPresent(String.self, forKey: .plan_type)
            primary = try? values.decode(Window.self, forKey: .primary)
            secondary = try? values.decode(Window.self, forKey: .secondary)
        }
    }

    private struct Window: Decodable {
        let used_percent: Double
        let window_minutes: Int
        let resets_at: Int64
    }

    private let decoder = JSONDecoder()
    private let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private let seconds = Date.ISO8601FormatStyle()

    func isSessionHeader(_ line: Data) -> Bool {
        struct Header: Decodable { let type: String }
        return (try? decoder.decode(Header.self, from: line))?.type == "session_meta"
    }

    func parse(_ line: Data, file: UInt64, now: Date) -> [QuotaPoint]? {
        guard let event = try? decoder.decode(Event.self, from: line),
              event.type == "event_msg", event.payload.type == "token_count" else { return nil }
        guard let limits = event.payload.rate_limits,
              limits.limit_id == nil || limits.limit_id == "codex" else { return [] }
        guard let time = (try? fractional.parse(event.timestamp)) ?? (try? seconds.parse(event.timestamp)),
              time <= now else { return nil }
        var scope = Hasher()
        if let account = limits.account_id ?? event.payload.account_id ?? event.account_id, !account.isEmpty {
            scope.combine(account)
        } else {
            scope.combine(file)
        }
        scope.combine(limits.plan_type)
        scope.combine(limits.limit_id)
        let key = scope.finalize()
        return [limits.primary, limits.secondary].compactMap { window in
            guard let window, (0...100).contains(window.used_percent),
                  window.window_minutes > 0, (1...253402300799).contains(window.resets_at) else { return nil }
            let reset = Date(timeIntervalSince1970: Double(window.resets_at))
            guard reset > time else { return nil }
            return QuotaPoint(scope: key, time: time, minutes: window.window_minutes,
                              reset: reset, used: window.used_percent)
        }
    }
}
