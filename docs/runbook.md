# Runbook: PR-SMART-HOME-KIT

Source of every fact: files in this repo (checked 2026-12-25). Unknown = marked unknown.

## What it is
A documentation kit (no application code; `scripts/check.sh` and CI check the docs and compose files). Claude reads `CLAUDE.md` and walks the owner through `setup/01..07`. The real running system is the home setup the kit describes.

## How it runs (per `CLAUDE.md`, `setup/`, `docker/`)
- Synology DS425+: Home Assistant OS in Virtual Machine Manager (2 cores, 4 GB, port 8123 LAN only), Jellyfin, optional Frigate (host ports 5080 without login, 8971 with login, 8554) and qBittorrent (8080) via Container Manager, compose files in `docker/`.
- Apple HomePod mini is the Apple Home hub (Matter/Thread). Tailscale links NAS, Hetzner agent host, iPhone, Windows. No ports open to the internet.
- The agent talks to HA through the HA MCP Server integration over Tailscale, with a dedicated HA user and long-lived token (kept in the password manager).
- Ajax alarm: SIA integration, read only. Arm/disarm only via the cloud integration and with direct permission.

## Where it is deployed
- Repo: https://github.com/borntojesus/PR-SMART-HOME-KIT (from `lab.yaml`). Docs are imported into Web Lab (`lab.yaml`, section `docs`).
- The home system is on the owner's own hardware. Hostnames and IPs: unknown (not in repo).

## Health check
1. `tailscale status` from the agent host: NAS and HA VM visible by name (`setup/02-tailscale.md` step 3).
2. HA UI answers on port 8123 (LAN or Tailscale). From outside the home `scripts/ha-probe.sh` checks this every 5 minutes and alerts after 3 failures (`docs/alerts.md`).
3. Last nightly HA backup exists in the NAS backup folder; Hyper Backup task succeeded.
4. `docker ps` on NAS shows `frigate`, `jellyfin`, `qbittorrent` up (restart policy `unless-stopped`).

## Signs it is broken
- Agent cannot reach HA MCP: Tailscale down, token revoked, or HA VM stopped.
- No fresh backup in the NAS folder or failed Hyper Backup run.
- Frigate down or no recordings in `/volume1/surveillance/frigate`.

## Restore
- HA: restore the latest nightly backup into a fresh HA VM (`CLAUDE.md` says about 10 minutes). Test this quarterly on a test VM (`setup/07-backups.md`).
- Offsite: Hyper Backup to Hetzner over SFTP, encrypted; restore through Hyper Backup.
- More than 3 cameras: move HA to a NUC and restore the same backup.

## Known traps
- Do not expose ports; do not put tokens or passwords in the repo or chat.
- Agent NAS user: read photos/movies, write only to the Вхідні folder.
- Ajax: never arm/disarm without explicit permission.
- Prices in the kit are indicative (hotline.ua, Oct 2026), recheck before buying.
- The compose files in `docker/` hold no credentials (`scripts/check.sh` scans for them). Keep real values out of git; qBittorrent's WebUI password is set on first start, change it.

## Related
- Market research: `docs/research/market-2026-12-23.md`
- Tailscale/Hetzner agent host: see other fleet docs (not linked from this repo; unknown).

## Test status
`scripts/check.sh` also fails if the ports and containers here stop matching `docker/*.yml`. It also fails when a `setup/` step has no matching prompt in `prompts/`, a prompt names a missing step, or the README step range drifts. `scripts/test-check.sh` proves each check in `scripts/check.sh` fails on a planted defect. `scripts/test-ha-probe.sh` tests the HA down probe against a local stub server.
