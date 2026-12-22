import Core
import Foundation

public enum LocalPoller {
    @MainActor public static func run(_ store: TelemetryStore, onRefresh: @MainActor () -> Void) async {
        while !Task.isCancelled {
            await store.refresh()
            onRefresh()
            do { try await Task.sleep(for: .seconds(60)) }
            catch { return }
        }
    }
}
