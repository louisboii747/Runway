import XCTest
import Core
import Providers
import Services

final class CodexTests: XCTestCase {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private let now = Date(timeIntervalSince1970: 1700000000)
    private var file: URL { root.appendingPathComponent("2026/12/22/a.jsonl") }

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    private func window(_ used: Double, _ minutes: Int = 300, _ reset: Int = 1700001000) -> String {
        #"{"used_percent":\#(used),"window_minutes":\#(minutes),"resets_at":\#(reset)}"#
    }

    private func record(_ primary: String, age: Int = 0, second: String = "null",
                        fields: String = "") -> String {
        let timestamp = now.addingTimeInterval(-Double(age)).formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
        return #"{"timestamp":"\#(timestamp)","type":"event_msg","payload":{"type":"token_count","rate_limits":{\#(fields)"primary":\#(primary),"secondary":\#(second)}}}"# + "\n"
    }

    private func write(_ text: String, to target: URL? = nil) throws {
        try Data(text.utf8).write(to: target ?? file, options: .atomic)
    }

    func testWindowsAndOutOfOrderDuplicates() async throws {
        let newest = record(window(32.5), second: window(55, 10080))
        try write(newest + "invalid\n" + record(window(20), age: 120) + newest +
                  record(window(0, 90), age: 60))
        let rows = try await CodexProvider(sessions: root).read(at: now)
        XCTAssertEqual(rows.map(\.window), ["90m", "5h", "7d"])
        XCTAssertEqual(rows.map(\.remaining), [100, 67.5, 45])
        XCTAssertEqual(rows.map(\.history.count), [1, 2, 1])
        XCTAssertEqual(rows[1].resetsAt.timeIntervalSince(now), 1000)
        XCTAssertEqual(BurnPaceCalculator.estimate(rows[1], at: now)?.pointsPerHour, 375)
        XCTAssertNil(BurnPaceCalculator.estimate(rows[0], at: now))
    }

    func testInvalidAndMissingFields() async throws {
        try write(record(window(-1)) + record(window(101)) + record(window(1, 0)) +
                  record(window(1, 300, 1700000000000)) + record("{}") +
                  record("false", second: window(90, 10080)))
        let rows = try await CodexProvider(sessions: root).read(at: now)
        XCTAssertEqual(rows.map(\.window), ["7d"])
    }

    func testIsolationAndSharedAccountDeduplication() async throws {
        let other = root.appendingPathComponent("other.jsonl")
        let scope = #""account_id":"A","limit_id":"codex","#
        let same = record(window(30), age: 10, fields: scope)
        try write(same + record(window(40), fields: #""limit_id":"other","#))
        try write(same + record(window(20), age: 150, fields: scope) +
                  record(window(22, 10080), age: 20, fields: #""account_id":"B","#), to: other)
        let provider = CodexProvider(sessions: root)
        let rows = try await provider.read(at: now)
        XCTAssertEqual(rows.map(\.window), ["5h"])
        XCTAssertEqual(rows.first?.history.map(\.used), [20, 30])
        try write(record(window(3)))
        let anonymous = try await provider.read(at: now)
        XCTAssertEqual(anonymous.first?.history.map(\.used), [3])
    }

    func testCycleAndShortIntervals() async throws {
        try write(record(window(2)) + record(window(1), age: 10) +
                  record(window(88, 300, 1699999990), age: 200))
        let rows = try await CodexProvider(sessions: root).read(at: now)
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.history.map(\.used), [1, 2])
        XCTAssertNil(BurnPaceCalculator.estimate(row, at: now))
    }

    func testPartialAppendRotationAndTruncation() async throws {
        let provider = CodexProvider(sessions: root)
        let line = record(window(30))
        try write(record(window(20), age: 100) + line.dropLast(12))
        var rows = try await provider.read(at: now)
        XCTAssertEqual(rows.first?.remaining, 80)
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(line.suffix(12).utf8))
        rows = try await provider.read(at: now)
        XCTAssertEqual(rows.first?.history.count, 2)
        try handle.truncate(atOffset: 0)
        try handle.write(contentsOf: Data(record(window(4)).utf8))
        try handle.close()
        rows = try await provider.read(at: now)
        XCTAssertEqual(rows.first?.remaining, 96)
        try write(record(window(12)))
        rows = try await provider.read(at: now)
        XCTAssertEqual(rows.first?.history.map(\.used), [12])
    }

    @MainActor func testSourceStatesAndExpiredReset() async throws {
        let store = TelemetryStore(providers: [CodexProvider(sessions: root)])
        for (text, status) in [("", SourceStatus.waiting), ("{}\n", .unsupported),
                               (record(window(20), age: 4000), .stale),
                               (record(window(92, 300, 1699999990), age: 30), .stale)] {
            try write(text)
            await store.refresh(at: now)
            XCTAssertEqual(store.sources.first?.status, status)
            XCTAssertTrue(store.usages.isEmpty)
        }
        try FileManager.default.removeItem(at: root)
        await store.refresh(at: now)
        XCTAssertEqual(store.sources.first?.status, .missing)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    @MainActor func testModesPersistWithoutMixing() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let provider = CodexProvider(sessions: root)
        let mock = MockAgentProvider(start: now)
        let store = TelemetryStore(providers: [provider], demo: mock, defaults: defaults)
        XCTAssertEqual(store.mode, .automatic)
        await store.refresh(at: now)
        XCTAssertTrue(store.usages.isEmpty)
        store.select(.demo)
        await store.refresh(at: now)
        XCTAssertEqual(store.usages.count, 3)
        XCTAssertEqual(TelemetryStore(providers: [provider], demo: mock, defaults: defaults).mode, .demo)
        store.select(.live)
        XCTAssertTrue(store.usages.isEmpty)
        await store.refresh(at: now)
        XCTAssertTrue(store.usages.isEmpty)
        try write(record(window(1)))
        for mode in [SourceMode.live, .automatic] {
            store.select(mode)
            await store.refresh(at: now)
            XCTAssertEqual(store.usages.map(\.remaining), [99])
            XCTAssertNil(store.lowest?.waste)
        }
    }

    func testTailBoundaryAndSymlinks() async throws {
        try write(String(repeating: "x", count: 600000) + "\n" + record(window(61)))
        let target = root.appendingPathComponent("ignored.txt")
        try write(record(window(99)), to: target)
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("link.jsonl"),
                                                  withDestinationURL: target)
        let rows = try await CodexProvider(sessions: root).read(at: now)
        XCTAssertEqual(rows.map(\.remaining), [39])
    }

    @MainActor func testNoQuotaFromTokenCounts() async throws {
        try write(#"{"timestamp":"2023-11-14T22:13:20Z","type":"event_msg","payload":{"type":"token_count","info":{"total_tokens":400}}}"# + "\n")
        let store = TelemetryStore(providers: [CodexProvider(sessions: root)])
        await store.refresh(at: now)
        XCTAssertEqual(store.sources.first?.status, .waiting)
        XCTAssertTrue(store.usages.isEmpty)
    }

    func testConcurrentOwnership() async throws {
        let url = root.appendingPathComponent("race")
        let locks = try await withThrowingTaskGroup(of: InstanceLock?.self) { group in
            for _ in 0..<8 { group.addTask { try InstanceLock(at: url) } }
            var owners: [InstanceLock] = []
            for try await lock in group {
                if let lock { owners.append(lock) }
            }
            return owners
        }
        XCTAssertEqual(locks.count, 1)
    }

    func testExclusiveLockAndReacquisition() throws {
        let path = root.appendingPathComponent("lock")
        do {
            let lock = try XCTUnwrap(InstanceLock(at: path))
            try withExtendedLifetime(lock) {
                XCTAssertNil(try InstanceLock(at: path))
            }
        }
        XCTAssertNotNil(try InstanceLock(at: path))
    }
}
