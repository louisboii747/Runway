import Core
import Foundation

@MainActor
public final class LocalPoller {
    private var task: Task<Void, Never>?

    public init() {}

    public func refresh(_ store: TelemetryStore, onRefresh: @escaping @MainActor () -> Void) {
        stop()
        task = Task {
            while !Task.isCancelled {
                await store.refresh()
                guard !Task.isCancelled else { return }
                onRefresh()
                do { try await Task.sleep(for: .seconds(60)) }
                catch { return }
            }
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
    }
}
