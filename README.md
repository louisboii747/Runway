# Runway

A local macOS menu bar utility for coding-agent quotas. This scaffold starts in **demo mode**. No account, key, agent installation or external package is required.

## Run on a Mac

Use macOS 14+ with Xcode 15.3+ and its command line tools. From the repository root run:

```sh
make build
make test
make run
```

Open Package.swift in Xcode to edit. `make app` builds and ad-hoc signs .build/Runway.app for local use. `make run` launches that bundle with LSUIElement enabled. Click the menu bar ring for quota cards, then Open Dashboard. Closing the window leaves Runway running. Quit from the popover.

The demo starts with Claude at 28% remaining and updates once a minute. History is synthetic. Alert preferences persist locally. No notifications are delivered, no HTTP socket opens and no real sessions are read. The menu bar is the only entry point in this version.

## Development

Core owns the models and store. Providers isolate data sources. Services handle polling and calculations. UI contains the macOS shell. See [architecture](docs/ARCHITECTURE.md) and [data sources](docs/DATA_SOURCES.md).

Linux builds only the shared targets with `swift build` and `swift test`. For Swift 6.0.3 on Linux with a GNU ld libswiftObservation link error, use `swift test -Xswiftc -use-ld=lld`. The macOS workflow also checks packaging.
