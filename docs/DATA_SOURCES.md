# Local sources

Only MockAgentProvider is registered. The following are candidate paths and formats to validate against sanitised fixtures. Layouts may vary by version.

| Provider | Candidate path | Evidence to look for |
| --- | --- | --- |
| Claude Code | ~/.claude/projects/**/*.jsonl | Session messages and token usage metadata. Require explicit limit evidence for quota. |
| Codex CLI | ~/.codex/sessions/**/*.jsonl | Inspect event_msg records with payload.type equal to token_count. Look for payload.rate_limits primary and secondary windows with used_percent, window_minutes and resets_at. |
| Gemini CLI | ~/.gemini/tmp/*/chats/session-*.json | Session and turn metadata, possibly token totals. Quota availability is unverified. |
| Cursor (phase 2) | ~/Library/Application Support/Cursor/User/globalStorage/state.vscdb | SQLite state. Verify relevant keys first and require read-only access without journal or sidecar writes. |

Start with synthetic Codex fixtures. Validate reset timestamp units and window durations. Keep the newest valid sample per window and timestamp, split cycles at resets, skip malformed or incomplete lines and ignore unrelated content. Test rotation and truncation before enabling incremental reads. Never infer remaining quota from token counts alone. Never read auth files, export messages or persist raw events.
