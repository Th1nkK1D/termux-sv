# Agent notes

This directory is `$SVDIR`, the live runit service directory of a Termux phone server. [`README.md`](README.md) is the map: layout, services, network access, new-device setup.

- Every service has `.bootstrap/<svc>/README.md` with `## Update` and `## Check` sections. Service-specific commands, ports and quirks live there, not in this file. Services that only run a Termux package share `.bootstrap/packages/README.md`.
- Adding a service: follow "Adding a service" in the README, including its docs.
- Updating everything: use the `update-services` skill (`.claude/skills/update-services/`).
- Never print or commit secrets or data (`~/.config/*`, `~/.nanobot/`, tokens). Only service definitions, build scripts and docs are tracked.
- Termux has no `/usr/bin/env`: scripts use the full `#!/data/data/com.termux/files/usr/bin/<sh|bash>` shebang.
- Commit messages: concise, conventional commits (`feat:`, `fix:`, `docs:`, ...), one line, no body.
