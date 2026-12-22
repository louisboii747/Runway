# Local sources

## Codex CLI

Runway reads JSONL files under `~/.codex/sessions/`. An absolute `CODEX_HOME` in the launching process selects `$CODEX_HOME/sessions/` instead. Finder may lack variables set in an interactive shell. Runway keeps the roots separate to avoid mixing installations.

The reader checks the root and up to three numeric date levels, newest directories first. Discovery visits at most 32 directories and 2,048 entries per directory, stopping descent after finding 64 candidates. It checks up to 16 recently modified files. Symlink entries are skipped. A first read or replacement uses the last 512 KiB per file. Unchanged files skip parsing. A changed file resumes at the last complete newline after checking a short fingerprint. Rotation, shrinking, a changed boundary or excessive growth triggers a fresh tail. The cache holds up to 1,024 quota points per file. Sparse reports outside these bounds can be missed.

The verified schema uses an ISO 8601 event timestamp, type `event_msg`, payload type `token_count` and `payload.rate_limits`. Primary and secondary independently report `used_percent`, positive `window_minutes` and `resets_at` in Unix seconds. Observed durations include 300 and 10,080 minutes. Other explicit durations remain distinct. Remaining percentage is 100 minus the reported usage. Token totals provide no quota evidence.

Only the Codex pool and legacy events without a pool ID qualify. The latest valid event selects the scope. A process-local hash separates plans, pools and explicit accounts. Without account evidence, each file is isolated. This can omit a window available only in another session. An unmarked account change within a single file cannot be reliably identified.

Within that scope, each duration uses its newest valid reading. Duplicate samples collapse and history stops at a different reset or usage decrease. A partial final line waits for a newline. Reports older than an hour and expired windows are stale. A reset alone never implies a replenished balance.

Session files are read-only. Only telemetry fields are decoded from candidate events. No raw lines, account identifiers, paths or errors are published or saved. Runway does not read authentication files, export messages, contact providers or estimate live Waste Audit metrics.

## Other sources

MockAgentProvider supplies synthetic data exclusively in Demo. Claude Code, Gemini CLI and Cursor are unregistered stubs. Each future provider must validate explicit quota evidence with synthetic fixtures before registration.
