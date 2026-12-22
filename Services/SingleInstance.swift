import Foundation

public final class InstanceLock: Sendable {
    private let descriptor: Int32

    public init?(at url: URL) throws {
        let fd = open(url.path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { throw CocoaError(.fileWriteUnknown) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let busy = errno == EWOULDBLOCK
            close(fd)
            if busy { return nil }
            throw CocoaError(.fileWriteUnknown)
        }
        descriptor = fd
    }

    deinit { close(descriptor) }
}

#if os(macOS)
public final class SingleInstance: NSObject {
    public static let identity = "uk.louisdev.Runway"
    private static let request = Notification.Name(identity + ".openDashboard")
    private var lock: InstanceLock?
    private let activate: () -> Void

    public init?(activate: @escaping () -> Void) throws {
        self.activate = activate
        super.init()
        let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                     appropriateFor: nil, create: true)
            .appendingPathComponent(Self.identity, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(receive), name: Self.request, object: nil,
                           suspensionBehavior: .deliverImmediately)
        lock = try InstanceLock(at: directory.appendingPathComponent("instance.lock"))
        if lock == nil {
            center.removeObserver(self)
            center.postNotificationName(Self.request, object: nil, userInfo: nil, deliverImmediately: true)
            return nil
        }
    }

    @objc private func receive(_ notification: Notification) {
        if lock != nil { activate() }
    }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }
}
#endif
