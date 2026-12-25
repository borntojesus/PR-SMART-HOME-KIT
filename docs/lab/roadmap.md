# Roadmap: next 10 steps

Ordered by impact from the audit and research. Each is a decision unless noted.

1. Merge the runbook branch `mac/offload-rel25-pr-smart-home-kit-011631` and fix its qbittorrent line (F17). Effort S.
2. Pin image tags and decide on qBittorrent (F9, F3). S.
3. Write the blackout scenario: UPS, NUT shutdown, VM autostart, then inverter, outage schedule, boiler rule (F4, research section 6 point 5). M.
4. Harden the agent path: Tailscale ACLs, 2FA, token handling on Windows, rotation (F6, F7). M. Built: `docs/tailscale-acl.example.json` with built-in `tests` plus `docs/tailscale-acl.md`; `check.sh` fails if the agent gets a wildcard or DSM port. Open: verify tags against the real tailnet, rotation schedule.
5. Add alerts: backup failure, HA down, disk health (F11). M.
6. Add the cheap-start tier to `shopping-list.md` and a matching setup track (F13). M.
7. Frigate config example and folder steps; close the port question (F2, F12). M. Built: folder steps and authenticated port 8971 published; example `docker/frigate-config.example.yml` added (CPU detector, 7 days motion-only recording, placeholders; option names to verify against the Frigate version in use). `check.sh` now fails on camera passwords in RTSP URLs. Open: tune the detector for the real NAS.
8. Add CI: compose lint, link check, secret scan, dash check (F18). M. Built: compose, dash, relative link and DSM port checks in `scripts/check.sh`; secret pattern scan and README placeholder check added; `scripts/test-check.sh` proves each check fails on a planted defect and runs in CI. `gitleaks` over history found nothing (run once locally).
9. Run the 14-day demand test from the research (one page, one OLX ad, one chat post, 500 UAH prepayment; threshold 3 prepayments). Needs owner approval for public posts. M.
10. Link README to the Web Lab page and research once imported (F19), and publish the repo only with the owner's approval. S.
11. Offline-first fallback (idea): `docs/offline-check.md` written as a quarterly procedure. Next: run it once on the real NAS and fill the table. S.
