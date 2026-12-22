# Runway

Runway shows coding-agent quota and reset times in the macOS menu bar. It reads local Codex CLI rate-limit events and works offline. It requires no API keys, authentication files or external packages.

## Run on a Mac

Use macOS 14+ with Xcode 15.3+ and its command line tools. From the repository root run:

```sh
make build
make test
make run
```

Open Package.swift in Xcode to edit. `make app` builds and ad-hoc signs .build/Runway.app for local use. `make run` launches that bundle with LSUIElement enabled. Click the menu bar ring for quota cards, then Open Dashboard. Closing the window leaves Runway running. Quit from the popover.

## Choose a data source

Open **Dashboard → Overview → Source health**. The selection persists on this Mac. **Refresh Now** reads the latest local reports without contacting a service.

- **Automatic** (default) shows real quota when available and offers Demo when no fresh data is available.
- **Live** shows only real quota. Check Source health if no cards appear.
- **Demo** pauses local reads and shows labelled synthetic data, including illustrative Waste Audit metrics.

The menu bar shows the window with the least quota remaining. Orange warns that the current pace may exhaust quota before reset. Red means 10% or less remains. Open the popover to compare windows. Reports older than one hour or past their reset disappear from active quota until Codex reports again.

Launching another updated build opens the existing dashboard. Quit older builds once before upgrading because they predate the single-instance lock. Notification delivery and the HTTP endpoint remain disabled.

## Development

Core owns the models and store. Providers isolate data sources. Services handle polling and calculations. UI contains the macOS shell. See [architecture](docs/ARCHITECTURE.md) and [data sources](docs/DATA_SOURCES.md).

Linux builds only the shared targets with `swift build` and `swift test`. For Swift 6.0.3 on Linux with a GNU ld libswiftObservation link error, use `swift test -Xswiftc -use-ld=lld`. The macOS workflow also checks packaging.
