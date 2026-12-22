# Runway contributor rules

- Keep Core independent of SwiftUI, AppKit and vendor schemas. Add one AgentProvider per source. Wire providers at the app entry point. Views consume only normalised data.
- Read only local telemetry and, if needed, OS keychain metadata. Never request keys, read secrets, modify logs, transmit data or record prompts, paths or raw errors. Keep the loopback endpoint off by default and limited to read-only aggregates.
- Use synthetic fixtures and mock-first UI. Never commit user sessions or databases. Treat absent quota as unknown. Keep rolling windows distinct.
- Bound I/O, avoid main-thread parsing and busy loops, and keep polling cancellable.
- Run `swift build` and `swift test`. On macOS run `make app` and smoke-test `make run` including dashboard close/reopen and Quit. Check `git status --short` before committing.
