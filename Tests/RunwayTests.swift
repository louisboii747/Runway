import XCTest
import Core
import Providers
import Services

private struct BrokenProvider: AgentProvider {
    let name = "Broken"
    struct Failure: Error {}
    func read(at date: Date) async throws -> [AgentUsage] { throw Failure() }
}

final class RunwayTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1700000000)

    @MainActor func testLowestAndIsolation() async throws {
        let store = TelemetryStore(providers: [BrokenProvider(), MockAgentProvider(start: start)])
        await store.refresh(at: start)
        XCTAssertEqual(store.sources.first?.status, "Unavailable")
        XCTAssertEqual(store.usages.count, 3)
        let lowest = try XCTUnwrap(store.lowest)
        XCTAssertEqual(lowest.agent, "Claude")
        XCTAssertEqual(lowest.remaining, 28)
        XCTAssertEqual(lowest.countdown(at: start), "1h 12m")
        let pace = try XCTUnwrap(BurnPaceCalculator.estimate(lowest, at: start))
        XCTAssertEqual(pace.pointsPerHour, 26)
        XCTAssertTrue(pace.runsOutEarly)
        XCTAssertEqual(BurnPaceCalculator.estimate(store.usages[1], at: start)?.runsOutEarly, false)
        await store.refresh(at: lowest.resetsAt)
        XCTAssertEqual(store.usages.first?.remaining, 100)
        XCTAssertNil(BurnPaceCalculator.estimate(store.usages[0], at: store.now))
    }

    func testInvalidSamples() {
        for used in [-1.0, 101, Double.nan] {
            XCTAssertNil(AgentUsage(agent: "A", window: "5h", resetsAt: start.addingTimeInterval(1),
                                    history: [.init(time: start, used: used)]))
        }
        XCTAssertNil(AgentUsage(agent: "A", window: "5h", resetsAt: start, history: []))
    }

    func testThresholds() {
        XCTAssertEqual(NotificationManager.crossed(from: 50, to: 90), [.threeQuarters, .nearLimit])
        XCTAssertTrue(NotificationManager.crossed(from: 95, to: 0).isEmpty)
        XCTAssertFalse(LocalHTTPServer.available)
    }
}
