# Changelog

## 0.2.0

The first public version.

- `vile record`, `tap`, `play` and `replay` save a coding agent's conversation and play it back, for agents that speak ACP
  version 1, the draft of version 2, or Codex's `app-server` protocol.
- `vile check` finds out whether a real agent respects "no", stops when cancelled, and leaves nothing running.
- `vile audit` looks for keys in recordings. Recordings are cleaned before they are written.
- `--sandbox` runs an agent under `sandbox-exec` or `bwrap`.
- The Blood library has a recording player, a scripted agent, and a reader for streamed answers from OpenAI Responses,
  Anthropic Messages and Chat Completions servers.
