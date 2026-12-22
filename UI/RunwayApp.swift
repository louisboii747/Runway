import AppKit
import SwiftUI
import Core
import Providers
import Services

@main
struct RunwayApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = TelemetryStore(providers: [MockAgentProvider()])
    private let popover = NSPopover()
    private var item: NSStatusItem?
    private var dashboard: NSWindow?
    private var polling: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item = status
        status.button?.title = "Runway"
        status.button?.target = self
        status.button?.action = #selector(togglePopover)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: QuotaPopover(store: store) {
            [weak self] in self?.openDashboard()
        })
        polling = Task { [weak self, store] in
            await LocalPoller.run(store) { self?.updateStatus() }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { polling?.cancel() }

    private func updateStatus() {
        guard let button = item?.button else { return }
        guard let row = store.lowest else {
            button.title = "Runway"
            button.image = nil
            button.toolTip = nil
            return
        }
        let early = row.isFast(at: store.now)
        let ring = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let track = NSBezierPath(ovalIn: NSRect(x: 2, y: 2, width: 14, height: 14))
            track.lineWidth = 2.5
            // Normal rings are alpha masks. Only the warning ring supplies its own colour.
            let ink: NSColor = early ? .systemOrange : .black
            ink.withAlphaComponent(0.4).setStroke()
            track.stroke()
            let arc = NSBezierPath()
            arc.appendArc(withCenter: NSPoint(x: 9, y: 9), radius: 7, startAngle: 90,
                          endAngle: 90 - CGFloat(row.remaining) * 3.6, clockwise: true)
            arc.lineWidth = 2.5
            ink.setStroke()
            arc.stroke()
            return true
        }
        ring.isTemplate = !early
        button.image = ring
        button.imagePosition = .imageLeading
        // Leave the button untinted so AppKit can adapt the title to the menu bar.
        button.title = " Demo · \(row.agent) \(Int(row.remaining))% • \(row.countdown(at: store.now))"
        button.toolTip = early ? "Runway · Demo data · May run out before reset" : "Runway · Demo data"
    }

    @objc private func togglePopover() {
        guard let button = item?.button else { return }
        if popover.isShown { popover.performClose(nil) }
        else { popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY) }
    }

    private func openDashboard() {
        popover.performClose(nil)
        if dashboard == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: Dashboard(store: store)))
            window.title = "Runway"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 930, height: 580))
            window.center()
            dashboard = window
        }
        NSApp.activate(ignoringOtherApps: true)
        dashboard?.makeKeyAndOrderFront(nil)
    }
}
