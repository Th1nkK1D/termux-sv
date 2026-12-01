# Agent notes

This directory is `$SVDIR`, the live runit service directory of a Termux phone server. [`README.md`](README.md) is the map: layout, services, network access, new-device setup.

- Every service folder has a `README.md` next to its `run` file, with `## Update` and `## Check` sections, plus its build/update scripts. Service-specific commands, ports and quirks live there, not in this file.
- Every non-dot folder here is started as a service, so never add one without a `run` file. Runit reserves `run`, `finish`, `check`, `down`, `control/`, `log/` and `supervise/` in a service folder; don't use those names for anything else.
- Adding a service: follow "Adding a service" in the README, including its docs.
- Updating everything: use the `update-services` skill (`.claude/skills/update-services/`).
- Never print or commit secrets or data (`~/.config/*`, `~/.nanobot/`, tokens). Only service definitions, build scripts and docs are tracked.
- Termux has no `/usr/bin/env`: scripts use the full `#!/data/data/com.termux/files/usr/bin/<sh|bash>` shebang.
- Commit messages: concise, conventional commits (`feat:`, `fix:`, `docs:`, ...), one line, no body.
