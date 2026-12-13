---
name: update-services
description: Update every service and package in this Termux service directory (pkg upgrade, rebuilds, per-service updates), then verify everything is running and healthy. Use when asked to update, upgrade or refresh the services, or to check they still work after an update.
---

# Update all services and verify

Generic procedure. Service-specific commands, ports, health checks, rollbacks and quirks live in
each service's `<svc>/README.md`, never here. Read them; do not rely on memory.

`$SVDIR` is this directory. Rules that always apply:

- Never print secrets (`~/.config/*`, `~/.nanobot/config.json`, tokens, `setup_token`).
- Don't push, and don't commit on your own: leave version bumps and README edits uncommitted until
  the user says yes to the question in step 7.
- One service at a time. Don't start the next until the previous is verified or rolled back.
- If an action would cut the connection you are working over (restarting sshd, the tunnel or
  Tailscale-facing proxy while connected through it), validate its config first, do it last, and
  tell the user before doing it.

## 1. Inventory

```sh
cd $SVDIR && sv status */ && git status --short
```

- Services are the folders containing `run` (dot-folders are never services).
- Each service's docs and scripts are in its own folder: `<svc>/README.md`, next to `run`.
- Services that run a Termux package (`cloudflared`, `sshd`, `ssh-agent`) are updated by `pkg`,
  not rebuilt; their READMEs say so (`ssh-agent` points to `sshd/README.md`).
- Read the README's update and check sections for every service before touching anything.

## 2. Baseline

Record, to compare later: which services are up and which are down on purpose (a `down` file that
git tracks, e.g. `ssh-agent`, must stay down), and the health check result of each running service
as its README defines it. If something is already broken, say so now. Don't count it as caused by
the update.

## 3. Packages first

Toolchains (Go, Node, Python) feed the rebuilds, so upgrade them before the services built on them.

```sh
pkg update && pkg upgrade
```

Keep local config when dpkg asks. Afterwards:

- `git status --short`: a new `?? <svc>/down` means the upgrade stopped that service. Start it with
  `sv-enable <svc>` (see the root README, "After `pkg upgrade`").
- Note which toolchain versions changed. A new Python minor version or glibc/Go change can break
  compiled dependencies; the READMEs say what to rebuild.

## 4. Per-service update

For each service, in the order that makes dependencies work (proxies and tunnels last):

1. Follow its README's update section (an `update.sh`/`build.sh`/`install.sh` in the service folder,
   or the documented manual steps). Use the README's pinning and rollback instructions.
2. Restart it with `sv restart <svc>`. Services that take a while to open their port are noted in
   their README; wait for that, don't assume failure.
3. Verify it (section 5) before moving on.
4. Once it is verified, bump the pinned version in the repo to the one now running (the default in
   its `install.sh`/`build.sh`, or its lock file) so a rebuild reproduces it. Don't bump a pin for a
   service that was rolled back or not verified.
5. If it fails and the README has a rollback, use it, re-verify, report, and carry on with the rest.

Skip, and report as skipped, anything that needs another machine or the user (for example a
bundle built elsewhere and copied over) or has no update path. Never improvise a destructive
step (wiping data, deleting a venv) that the README doesn't prescribe.

## 5. Verify

For every service, all of:

- `sv status <svc>` is `run:` with the same up/down state as the baseline. Check twice, a few
  seconds apart: an uptime that keeps resetting means a crash loop.
- The README's health check passes (port or endpoint answers, CLI status command, a smoke test).
- `tail -n 30 $LOGDIR/sv/<svc>/current` shows no new errors since the restart.
- Anything the README says to re-check after an update (patches still applied, version, etc.).

Then check the system as a whole: `sv status */` against the baseline, and the paths users
actually reach (tunnel, tailnet proxy, SSH) if the READMEs define a check for them.

## 6. Capture what you learned

Fix gaps where they are found:

- A README with no update or check section, or wrong commands: work out the right ones, confirm
  they work, and write them into that README under `## Update` / `## Check`.
- A new quirk or failure mode: add it to that service's README.
- A new service folder with no README: create `<name>/README.md` (what it is, paths,
  update, check).
- Only touch this skill if the generic procedure itself is wrong.

## 7. Report

Short table per service: previous version → new version (if known), updated / skipped / rolled
back, verified or not. List anything left for the user (skipped services, README edits to commit,
services still down). State plainly what was not verified.

Finish by asking the user whether to commit the bumped pinned versions and README edits (name the
files). Only on a yes, put every bumped service in the same single conventional one-line commit
(for example `chore: bump liwan to 1.10.0 and wakapi to 2.20.0`, or `chore: bump service versions`
when the list is long); never push.
