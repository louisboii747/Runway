# Architecture

Runway is a dependency-free Swift package. Core defines AgentProvider, immutable quota snapshots, SourceStatus and the observable main-actor TelemetryStore. Providers and Services each depend only on Core. The AppKit entry point wires the live provider and a separate mock provider. SwiftUI views consume normalised snapshots.

## Process ownership

Before creating NSApplication, the delegate, providers or windows, SingleInstance registers for a payload-free local dashboard request and attempts a nonblocking exclusive advisory lock in the user's Application Support directory. Debug and packaged builds share the uk.louisdev.Runway identity, lock and source preference suite. A losing launcher sends the request and returns. Finder reopen events also route to the same dashboard.

The owner holds the descriptor for its lifetime. The kernel releases it on exit, including crashes. The empty file stays in place so contenders always lock the same inode. No process lookup or termination is required. The accessory app owns one status item, a transient popover and a reusable dashboard. Quit cancels polling, closes views and removes the status item. The notification observer belongs to the process owner.

## Refresh and display

LocalPoller starts a cancellable read and sleeps 60 seconds between batches. Refresh Now and mode changes cancel the previous loop. The store discards cancelled and superseded results. Switching modes clears old snapshots before reading the newly selected source. Automatic and Live both poll real providers. Only an explicit Demo selection uses synthetic readings.

The Codex actor performs discovery, parsing and history selection off the main actor. Source health reports the latest successful event time and detected durations. The store excludes expired and stale readings before selecting the lowest remaining balance.

Burn pace measures percentage points used per hour over a nondecreasing series spanning at least 60 seconds in one reset cycle. Orange indicates projected consumption above remaining quota before reset. A red ring takes priority at 90% usage. The status button uses AppKit's plain title and template image rendering. Only warning images supply their own colour.

Mode and alert preferences persist locally. Quota history stays in memory. NotificationManager calculates threshold crossings only. The HTTP stub has no listener. Any future endpoint must be opt-in, read-only, bound to 127.0.0.1 and limited to anonymous aggregates.
