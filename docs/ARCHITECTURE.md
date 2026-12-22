# Architecture

Runway uses a dependency-free Swift package. Core defines AgentProvider, immutable snapshots and an observable main-actor TelemetryStore. Providers and Services each depend only on Core. The macOS executable assembles them in AppDelegate. A future Rust tray client can implement the same data contract without depending on AppKit.

A cancellable poll reads providers serially on launch and then sleeps for 60 seconds between refreshes. Each provider returns one AgentUsage per unique agent/window, with strictly ordered percentage-used samples in the current reset cycle. Provider failures become generic health messages. Expired windows drop out. The store publishes one batch and selects the lowest remaining percentage.

Pace is the change in percentage points divided by elapsed hours. Orange means sustained usage at that rate would consume more than the remaining balance before reset. A single sample has no pace. Waste flags are illustrative heuristics and cannot establish actual billing.

The accessory app owns an NSStatusItem, transient SwiftUI popover and one lazily created dashboard window. Only alert preferences persist. History lives in memory. NotificationManager calculates upward crossings only. Future delivery should deduplicate per window and confirm reset from fresh data. The HTTP stub has no listener. Any implementation must be opt-in, read-only, bound to 127.0.0.1 and exclude session content and identifiers.
