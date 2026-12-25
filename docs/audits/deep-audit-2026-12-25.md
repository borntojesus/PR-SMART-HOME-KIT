# Deep audit: PR-SMART-HOME-KIT, 2026-12-25

Scope: everything tracked in `main` at `f1b5315`. The repo has no application code, no tests, no CI, no DB and no server. Authentication, input validation and migrations apply only to what the kit tells the owner to build, so findings are about the kit's instructions and compose files. No secret values were read (none are in the repo). No live site exists, so no requests were made.

## Summary

1. The kit is documentation plus 3 compose files. Nothing runs from this repo, so the risk is wrong or missing instructions, not code bugs.
2. One concrete defect: `docker/frigate.yml` publishes host port 5000, the default DSM HTTP port on Synology (assumption, see F1).
3. Biggest gaps are around the blackout scenario that the market research names as the main pain: no UPS, no graceful shutdown, no VM autostart, no alerts.
4. The agent path (HA token, `mcp-remote`, Tailscale reach of the Hetzner host) is under-specified for a token that can control a house.
5. Strategy drift: research verdict is "narrow" (cheap entry, blackout scenario), the kit still describes a ~124 000 UAH Apple+NAS house.

## Top 5 to do first

1. F1: fix Frigate port clash (done on this branch).
2. F4: add UPS, NUT shutdown and VM autostart steps (blackout is the stated main pain).
3. F5/F6: scope the agent's HA user and token (non-admin part done on this branch; token in Claude Desktop config still open).
4. F7: Tailscale ACLs and 2FA, so the Hetzner agent host cannot reach everything.
5. F11: alerts for backup failure and HA down.

## Already in a branch (not repeated)

- `origin/mac/offload-rel25-pr-smart-home-kit-011631` adds `docs/runbook.md` (what it is, health check, restore, known traps). Covers part of F11 (manual health check) and restore steps. One inaccuracy there: it says `docker/qbittorrent.yml` "may contain credential fields"; the file has none (`docker/qbittorrent.yml:1-12`). Fix when that branch is merged (F17).
- Earlier audits: none in the repo (`docs/audits` did not exist).

## Findings

| # | Impact | Effort | Area | Finding | Status |
|---|---|---|---|---|---|
| F1 | High | S | Failure mode | Frigate host port 5000 clashes with DSM | fixed |
| F2 | High | M | Authz | Frigate UI port is unauthenticated per upstream design | open |
| F3 | High | M | Security | qBittorrent in the kit: no VPN, default WebUI auth, not tied to the use case | open |
| F4 | High | M | Failure mode | No UPS, NUT shutdown, VM autostart despite blackout focus | open |
| F5 | High | S | Authz | Agent HA user not required to be non-admin; entity exposure not limited | fixed (partly) |
| F6 | Medium | S | Secrets | `mcp-remote` token handling on Windows unspecified | open |
| F7 | High | M | Authn/Authz | Tailscale: no ACLs, no 2FA, no key expiry guidance | open |
| F8 | Medium | S | Secrets | No `.gitignore` | fixed |
| F9 | Medium | S | Integrity | Unpinned images (`stable`, untagged) | open |
| F10 | High | S | Data integrity | Backup encryption keys not stored anywhere in the plan | fixed |
| F11 | Medium | M | Observability | No alerts for backup failure, HA down, disk health | open (runbook branch partly) |
| F12 | Medium | M | Docs vs reality | Frigate config file and folders never created in `setup/06` | open |
| F13 | Medium | M | Docs vs strategy | README and shopping list ignore the "narrow" verdict | open |
| F14 | Low | S | Docs | `<AGENT_NAME>` placeholder never explained | fixed |
| F15 | Low | S | Docs | `prompts/01.md` typo "Допоможи: допоможи" | fixed |
| F16 | Low | S | Docs | "Restore in 10 minutes" claim has no source | open |
| F17 | Low | S | Docs | Runbook branch misstates qbittorrent credentials | open (in branch) |
| F18 | Medium | M | Tests | No checks at all: compose lint, link check, secret scan | open |
| F19 | Low | S | Links | README links nowhere (Web Lab page, research) | open |
| F20 | Medium | S | Security | DSM hardening absent from `setup/01` | open |

## Details

**F1. Frigate vs DSM port.** `docker/frigate.yml:7` is `"5000:5000"`. Synology DSM web UI listens on 5000 (HTTP) and 5001 (HTTPS) by default (assumption from Synology defaults; not checked on a device). With default DSM the container cannot bind. Fix: map host `5080:5000`, container side unchanged. Check: `docker compose -f docker/frigate.yml config -q`, then on the NAS `ss -ltn | grep 5080` is free before start.

**F2. Frigate port without auth.** Upstream documents the unauthenticated internal port 5000 and an authenticated port 8971 for Frigate 0.14 and newer (assumption: from upstream docs, not re-read here). `docker/frigate.yml:7-8` publishes 5000 and RTSP 8554 on all interfaces of the NAS. Anyone in the LAN sees camera streams. Fix: publish `8971:8971` and bind the rest to `127.0.0.1`, or put the NAS on a LAN without guests; enable Frigate auth in its config. Check: from another LAN host `curl -sI http://NAS:5080` returns no stream without login.

**F3. qBittorrent.** `docker/qbittorrent.yml:7-8` exposes WebUI 8080 on all interfaces; no VPN sidecar; kit text (`setup/06-docker-apps.md:2`) calls it optional but it is unrelated to a smart home. Upstream linuxserver image generates a temporary WebUI password at first start (assumption; unverified). Fix: remove from the kit or move to an `optional/` folder with a warning, bind to `127.0.0.1` or LAN only, require changing the WebUI password. Needs an owner decision, so not changed.

**F4. Blackouts.** `setup/01-nas.md:4` says "NAS на резервне живлення, якщо є". `shopping-list.md` has no UPS or power station. Nothing in `setup/` covers: DSM UPS support (graceful shutdown), "restart after power failure", VM Manager autostart for the HA VM (`setup/03-home-assistant.md`). The market research (`docs/research/market-2026-12-23.md:106-113`) quotes outages up to 17 h in some regions. Fix: add UPS to the shopping list with 2 candidates, add a step 6 in `setup/01` for UPS settings and a step in `setup/03` for VM autostart (verify exact option names on DSM 7.3, not checked here). Check: pull the mains on a test day, NAS shuts down cleanly, comes back, HA reachable without touching anything.

**F5. Agent user.** `setup/05-hermes-and-mcp.md:2` says create a separate user and long-lived token but not "non-admin", not which entities the MCP server exposes, not rotation. HA's MCP Server exposes only entities exposed to Assist (assumption from HA docs; verify in the UI). Fix applied: user without admin rights and expose only needed entities, never locks, sirens or Ajax arming (consistent with `CLAUDE.md:12`). Open: rotation schedule.

**F6. Token on Windows.** `setup/05-hermes-and-mcp.md:4` adds the MCP via `mcp-remote` but does not say how the token is passed. The usual pattern puts it into `claude_desktop_config.json` in plain text on the Windows disk (assumption). Fix: document the exact entry, use an env var, keep the file out of backups and cloud sync, and use a token that is revocable and limited per F5. Check: search the Windows profile for the token string only by a local grep, never paste it into chat.

**F7. Tailscale.** `setup/02-tailscale.md:1-4` joins NAS, Hetzner, iPhone, Windows with one account and no ACLs. The Hetzner host runs an internet-reachable agent; if compromised it sees DSM, HA, Frigate. Fix: 2FA on the tailnet account, device approval, key expiry on the Hetzner node, ACL that lets the agent host reach only HA port 8123 and the SMB share. Check: from the agent host, `tailscale ping` and a port probe to DSM 5001 must fail.

**F8. No `.gitignore`.** Repo root has none. The kit tells users to make tokens and compose env. Fix applied: ignore `.env*`, `*.token`, `*.key`, `secrets/`, `.DS_Store`. Check: `git check-ignore .env`.

**F9. Unpinned images.** `docker/frigate.yml:3` uses `:stable`, `docker/jellyfin.yml:3` and `docker/qbittorrent.yml:3` have no tag (so `latest`). A silent major upgrade can break Frigate config. Fix: pin tags after checking current releases (not done here: no network, and the version is a decision). Check: `docker compose config` shows pinned tags.

**F10. Backup keys.** `setup/07-backups.md:2` says encrypted but not where the key lives. HA backups hold integrations' secrets. Loss of the Hyper Backup key means the offsite copy is useless. Fix applied: store the Hyper Backup key and the HA backup encryption key in the password manager, separate from the NAS. Check: the quarterly restore (`setup/07:3`) must succeed using only the key from the password manager.

**F11. Alerts.** Nothing says how the owner learns about a failed backup, a stopped VM, a failing disk. Fix: DSM notifications (push/mail) for Hyper Backup and S.M.A.R.T., one HA automation notifying on "backup older than 36 h", optional Uptime Kuma reached over Tailscale. Check: stop the HA VM, a notification arrives within the chosen interval.

**F12. Frigate config.** `docker/frigate.yml:13-14` mounts `/volume1/docker/frigate/config` and `/volume1/surveillance/frigate`. `setup/06-docker-apps.md` never says to create them or to write `config.yml` (cameras, detector, retention). Detector choice (CPU, OpenVINO on the NAS iGPU) is unknown here. Fix: add a minimal config example and the folder steps. Check: container logs show cameras connected.

**F13. Strategy drift.** Research verdict (`docs/research/market-2026-12-23.md:159-173`): free kit, cheap entry (HA Green or old mini PC), first scenario "blackouts". README, `shopping-list.md`, `CLAUDE.md` still assume NAS plus HomePod. Fix: add a `shopping-list.md` tier "cheap start", a `setup/` track for the blackout scenario. Decision for the owner.

**F14/F15. Small docs.** `README.md` never says to replace `<AGENT_NAME>` (used in `CLAUDE.md:3`, `prompts/05.md`, `setup/05`, `shopping-list.md:3`). `prompts/01.md` begins "Допоможи: допоможи". Both fixed.

**F16. Unsourced claim.** `CLAUDE.md:15` "бекап HA відновлюється за 10 хвилин" has no test or source. Fix: say "очікувано" or measure it once during the first quarterly restore.

**F17.** See "Already in a branch".

**F18. Checks.** Nothing validates the repo. Cheap set, no installs on this Mac: `docker compose -f <file> config -q` per file, a link check on `*.md`, `gitleaks` or `git grep` for token patterns, a grep for dash punctuation (`—`, `–`) in client-facing text (`CLAUDE.md` rule). Run in a GitHub Action on `ubuntu-latest` or on the homelab runner. Effort M.

**F19. Links.** `README.md` has no link to the Web Lab page for this project or to the research. Fix: add after the Web Lab import is live; exact URL unknown (likely `weblab.antonyuk.org/smart-home-kit/docs/<slug>`, assumption).

**F20. DSM hardening.** `setup/01-nas.md` lacks: 2FA for admin, disabling the default `admin` account, auto-block, QuickConnect off, no port forwarding. Matches the "no open ports" claim in `CLAUDE.md:8` only if QuickConnect is off. Fix: add 4 lines.

## What is good and must stay

- One step at a time, ask before irreversible actions (`CLAUDE.md:15-20`, every `prompts/*.md`).
- Secrets rule: tokens only in a password manager (`CLAUDE.md:19`).
- No ports open to the internet, everything over Tailscale (`setup/02:4`).
- Ajax read-only by default, arming only with direct permission (`CLAUDE.md:12`, `setup/04:5`).
- Dedicated agent user on the NAS with write only to one folder (`setup/05:5`).
- Offsite encrypted backup plus a quarterly restore test (`setup/07`).
- Market research states what it did not find (`docs/research/market-2026-12-23.md:176`).

## What I could not check

- Any real NAS, DSM option names, VM Manager autostart, default ports on a device.
- Upstream behaviour of Frigate, qBittorrent image and HA MCP Server against current docs (written from knowledge, marked as assumptions).
- Current image versions, current prices, whether the GitHub repo is public.
- Whether Web Lab has already imported `lab.yaml`, so the live URL is unknown. No live site requests were made.

## Fixes 2026-12-25

Fixed (commit 570b27a):
- F2 (docs): setup/06 warns that port 5080 has no login, points to 8971; compose unchanged because the HA VM needs the port.
- F4 (docs): UPS, graceful shutdown and restart-after-power-loss in setup/01, VM autostart in setup/03.
- F6: token handling on Windows in setup/05.
- F7: 2FA, device approval, key expiry, ACL in setup/02.
- F11: DSM and HA alert steps in setup/03.
- F12: Frigate folders and config.yml step in setup/06.
- F16: CLAUDE.md marks the 10 minute restore as an estimate.
- F18: `scripts/check.sh` (compose config, dash grep) and `.github/workflows/check.yml`. Compose check skipped locally, Docker Compose is not installed here.
- F20: DSM hardening in setup/01.
- F3 (docs only): setup/06 says qBittorrent is unrelated and to change its password.

Already fixed before: F1, F5 (partly), F8, F10, F14, F15.

Rejected: none, all findings checked against the files and are real.

Needs the owner: F3 removal of qBittorrent, F9 pinned image versions, F13 strategy and "cheap start" tier, UPS candidates and prices in the shopping list (F4), F19 Web Lab URL, F17 (fix when the runbook branch is merged), F5 rotation schedule choice.

## Second pass 2026-12-25

Reviewed the fix branch as a stranger. Facts in the setup edits match the audit; no change reverted.

- Corrected: F2 fix told the owner to use port 8971 but compose did not publish it; `docker/frigate.yml` now maps `8971:8971` and `setup/06` says so. The audit line "compose unchanged" is superseded by this. Also, `scripts/check.sh` silently skipped everything when Docker is absent, so it proved little locally; it now also checks relative markdown links and that no compose publishes host ports 5000 or 5001 (DSM). Verified a planted broken link fails the script.
- Finished: roadmap items 7 and 8 partly (see roadmap); README links the new doc.
- Built: `docs/agent-safety.md` (idea "agent safety checklist", from the repo's own rules, no external facts), linked from `setup/05` and README.
- Needs the owner: unchanged from above (F3, F9, F13, F19, UPS candidates, rotation choice); secret scan and a sample Frigate `config.yml` remain open because they need current upstream docs.
- Unverified: `docker compose config` was not run (Docker absent); 8971 as Frigate's authenticated port is from upstream knowledge, not re-read.

## Third pass 2026-12-25

- Proved by running: merged pass2 cleanly; `scripts/check.sh` and shellcheck pass; `gitleaks` over 16 commits found no leaks; new `scripts/test-check.sh` shows check.sh fails on a broken link, dash, DSM port 5000, HA-token-like string, Tailscale key and missing placeholder note, and passes clean (7/7). Commit: see git log "test(scripts)".
- Fixed: check.sh had no secret scan and no README placeholder check; both added.
- Built: `scripts/test-check.sh` (also in CI), `docs/offline-check.md` (quarterly offline procedure, from repo architecture only), README link, roadmap item 11.
- Still unproven: `docker compose config` (no Docker here), port 8971 as Frigate's authenticated port, real DSM and HA behaviour, the offline procedure itself on real hardware, the CI workflow on GitHub.
- Needs the owner: F3, F9, F13, F19, UPS candidates, rotation choice, public repo decision; example Frigate `config.yml` needs upstream docs.
