import AppKit
import SwiftUI
import Core
import Providers
import Services

@main
@MainActor
enum RunwayApp {
    static func main() {
        var delegate: AppDelegate?
        var pending = false
        do {
            guard let owner = try SingleInstance(activate: {
                if let delegate { delegate.openDashboard() }
                else { pending = true }
            }) else { return }
            withExtendedLifetime(owner) {
                let app = NSApplication.shared
                app.setActivationPolicy(.accessory)
                delegate = AppDelegate()
                app.delegate = delegate
                if pending { delegate?.openDashboard() }
                app.run()
            }
        } catch {
            fputs("Runway could not establish exclusive ownership.\n", stderr)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = TelemetryStore(providers: [CodexProvider()], demo: MockAgentProvider(),
                                       defaults: UserDefaults(suiteName: SingleInstance.identity) ?? .standard)
    private let popover = NSPopover()
    private var item: NSStatusItem?
    private var dashboard: NSWindow?
    private let polling = LocalPoller()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Runway", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let appItem = NSMenuItem()
        appItem.submenu = appMenu
        menu.addItem(appItem)
        menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        NSApp.mainMenu = menu
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item = status
        status.button?.title = "Runway"
        status.button?.target = self
        status.button?.action = #selector(togglePopover)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: QuotaPopover(store: store) {
            [weak self] in self?.openDashboard()
        })
        refresh()
    }

    private func refresh() {
        updateStatus()
        polling.refresh(store) { [weak self] in self?.updateStatus() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openDashboard()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) {
        polling.stop()
        popover.close()
        popover.contentViewController = nil
        dashboard?.close()
        dashboard = nil
        if let item { NSStatusBar.system.removeStatusItem(item) }
        item = nil
    }

    private func updateStatus() {
        guard let button = item?.button else { return }
        guard let row = store.lowest else {
            button.title = "Runway"
            button.image = nil
            button.toolTip = nil
            return
        }
        let early = row.isFast(at: store.now)
        let critical = row.remaining <= 10
        let ring = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let track = NSBezierPath(ovalIn: NSRect(x: 2, y: 2, width: 14, height: 14))
            track.lineWidth = 2.5
            // Normal rings are alpha masks. Only the warning ring supplies its own colour.
            let ink: NSColor = critical ? .systemRed : early ? .systemOrange : .labelColor
            ink.withAlphaComponent(critical ? 0.8 : 0.45).setStroke()
            track.stroke()
            let arc = NSBezierPath()
            arc.appendArc(withCenter: NSPoint(x: 9, y: 9), radius: 7, startAngle: 90,
                          endAngle: 90 - CGFloat(row.remaining) * 3.6, clockwise: true)
            arc.lineWidth = 2.5
            ink.setStroke()
            arc.stroke()
            return true
        }
        ring.isTemplate = !early && !critical
        button.image = ring
        button.imagePosition = .imageLeading
        // Leave the button untinted so AppKit can adapt the title to the menu bar.
        let prefix = store.isDemo ? " Demo ·" : ""
        button.title = "\(prefix) \(row.agent) \(row.percentage)% · \(row.countdown(at: store.now))"
        button.toolTip = "Runway · \(store.dataLabel) · \(row.window)" + (early ? " · May run out before reset" : "")
    }

    @objc private func togglePopover() {
        guard let button = item?.button else { return }
        if popover.isShown { popover.performClose(nil) }
        else { popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY) }
    }

    func openDashboard() {
        popover.performClose(nil)
        if dashboard == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: Dashboard(store: store) { [weak self] in self?.refresh() }))
            window.title = "Runway"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 930, height: 580))
            window.center()
            dashboard = window
        }
        NSApp.activate()
        if dashboard?.isMiniaturized == true { dashboard?.deminiaturize(nil) }
        dashboard?.makeKeyAndOrderFront(nil)
    }
}
