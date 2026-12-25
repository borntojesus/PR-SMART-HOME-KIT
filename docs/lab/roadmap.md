# Roadmap: next 10 steps

Ordered by impact from the audit and research. Each is a decision unless noted.

1. Runbook: done on this branch (`docs/runbook.md`, qbittorrent line and ports fixed, F17). Merge to main is the owner's call.
2. Pin image tags and decide on qBittorrent (F9, F3). S.
3. Blackout scenario: written (`docs/blackout.md`, `docker/ha-blackout.example.yaml`). Open: test on the real NAS, inverter, outage schedule, boiler rule.
4. Harden the agent path: Tailscale ACLs, 2FA, token handling on Windows, rotation (F6, F7). M. Built: `docs/tailscale-acl.example.json` with built-in `tests` plus `docs/tailscale-acl.md`; `check.sh` fails if the agent gets a wildcard or DSM port. Rotation: `docs/token-rotation.md` (planned swap without downtime, leak response, Tailscale node key expiry), interval kept at the repo's existing "раз на пів року" and `check.sh` fails if the docs drift. Open: verify tags against the real tailnet, HA menu names for tokens.
5. Alerts: written (`docs/alerts.md`, `docker/ha-alerts.example.yaml`, YAML check in `check.sh`). HA down: `scripts/ha-probe.sh` (external probe for the agent host, cron, alert after 3 failures, one recovery message) with `scripts/test-ha-probe.sh` in CI. Open: verify the backup sensor name in the real HA, install the probe on the agent host and pick the notify command.
6. Add the cheap-start tier to `shopping-list.md` and a matching setup track (F13). M.
7. Frigate config example and folder steps; close the port question (F2, F12). M. Built: folder steps and authenticated port 8971 published; example `docker/frigate-config.example.yml` added (CPU detector, 7 days motion-only recording, placeholders; option names to verify against the Frigate version in use). `check.sh` now fails on camera passwords in RTSP URLs. Open: tune the detector for the real NAS.
8. Add CI: compose lint, link check, secret scan, dash check (F18). M. Built: compose, dash, relative link and DSM port checks in `scripts/check.sh`; secret pattern scan and README placeholder check added; `scripts/test-check.sh` proves each check fails on a planted defect and runs in CI. `gitleaks` over history found nothing (run once locally). Docs vs compose: `check.sh` fails when a published host port or container is missing from `docs/runbook.md`, or the runbook or `setup/06` names a port no compose publishes (the drift the merge reviews checked by hand).
9. Run the 14-day demand test from the research (one page, one OLX ad, one chat post, 500 UAH prepayment; threshold 3 prepayments). Needs owner approval for public posts. M.
10. Link README to the Web Lab page and research once imported (F19), and publish the repo only with the owner's approval. S.
11. Offline-first fallback (idea): `docs/offline-check.md` written as a quarterly procedure. Next: run it once on the real NAS and fill the table. S.
