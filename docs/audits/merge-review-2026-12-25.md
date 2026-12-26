# Merge review 2026-12-25

Branch reviewed: `origin/mac/offload-pass3-pr-smart-home-kit-055256` (merged with current `main`, no conflicts).

## Verdict
MERGE: yes, after the one fix below. Only docs, one compose port, shell scripts and a CI workflow changed. No secrets, no new dependencies, no deploys.

## What the owner gets
Safer setup steps (DSM, Tailscale ACL, HA autostart, agent token rules), a short "what the agent must never do" list, a quarterly offline test, and a `check.sh` that CI runs on every push (dash punctuation, broken links, DSM port clash, committed secrets).

## Defects found and fixed
- `scripts/check.sh` failed on the repo itself: the secret scan matched the fake tokens planted in `scripts/test-check.sh`. So CI would be red and the "clean" test case failed. Fixed by excluding `scripts/test-check.sh` from the secret scan. After the fix `check.sh` exits 0 and `test-check.sh` passes all 7 cases (clean plus 6 planted defects).

## Checked, no problem
- `docker/frigate.yml`: host port moved to 5080 (5000 is DSM's); 8971 is Frigate's authenticated port, as `setup/06` says.
- `CLAUDE.md` softened the "10 minutes restore" claim to an estimate to verify; correct, it had no source.
- Setup additions are advice drawn from the repo's own rules; no prices, names or external facts were added.
- shellcheck is clean.

## Remaining risks
- `docker compose config` was not run (no Docker on this Mac); CI runner has it, so the first CI run validates the compose files.
- DSM menu names in `setup/01-nas.md` are marked "verify on your DSM version"; not verified against a real DSM.
- Frigate 0.14+ auth port behaviour taken from the repo text, not re-checked against Frigate docs.

## After merge
No deploy or migration. Watch the first CI run of `check` workflow. Owner decisions: none required.

## Update: branch `mac/offload-feat7-pr-smart-home-kit-082949` (Tailscale ACL example)

Verdict: MERGE: yes, after the hardening below (included in this branch). Merge order: this branch (feat7) after the pass3 and feat5 work it builds on (already in its history), then nothing else pending.

- Real defect: the new ACL check in `scripts/check.sh` only compared the port string to `*`, `5000`, `5001`. A rule giving the agent `tag:nas:400-5001` or `tag:nas:445,5001`, or a rule with source `*`, passed CI. Fixed: ports are parsed into sets (lists and ranges), any overlap with 5000/5001 or a wildcard fails, a wildcard source counts as the agent, unparsable ports fail.
- Tests: `scripts/test-check.sh` gained `acl-port-range`, `acl-port-list`, `acl-src-wildcard`. All 14 cases pass (clean plus 13 planted defects).
- Ran: `scripts/check.sh` exit 0, `scripts/test-check.sh` all ok. No build exists in this repo.
- Not verified: `docker compose config` (no Docker here, CI will); the ACL file was not loaded into a real Tailscale tailnet, so the `tests` block and the `tag:ha` node layout are unconfirmed; the `autogroup:member` rule gives the owner wide access by design.

## Update: branch `mac/offload-feat8-pr-smart-home-kit-101321` (runbook, blackout, alerts)

Verdict: MERGE: yes, with the fixes in `mac/offload-verify8-pr-smart-home-kit-154846` (merge that branch, it contains feat8). It merges into current `main` without conflicts and contains feat7 and pass3 in its history.

Merge order: verify8 (this review, on top of feat8, feat7, pass3) into `main`. Do not merge `mac/offload-rel25-pr-smart-home-kit-011631` separately: its runbook is already here with the F17 fix, merging rel25 would reintroduce the wrong qbittorrent line.

Real defects found and fixed:
- `docker/ha-blackout.example.yaml` compared the NUT status to exact strings (`to: "OB DISCHRG"`, `from: "OB DISCHRG" to: "OL"`, condition `state: "OL"`). NUT status is a list of flags: after mains returns it is normally `OL CHRG`, on low battery `OB DISCHRG LB`. So "mains restored" would almost never fire and "on battery" would miss `OB DISCHRG LB`. Fixed: template triggers and conditions test the `OB` / `OL` flag; "mains restored" fires only after a real `OB` state, not after an HA restart. The comment now says the entity must be the raw "Status data" sensor.
- `docker/ha-alerts.example.yaml`: the backup age template sensor has `unit_of_measurement: h` but rendered the text `unknown` when no backup time exists. HA rejects non-numeric states for sensors with a unit, so the sensor would error instead of going unknown, and the "no data for a day" alert would not fire. Fixed: `availability` template, the alert now waits for `unavailable` for 24 h. `docs/alerts.md` step 5 updated.
- Tests: `check.sh` now fails on exact NUT status matches and on a template rendering text `unknown`; `test-check.sh` gained `nut-exact-status` and `ha-unknown-text`. Both new checks fail on the original feat8 files (shown before committing).

Ran: `scripts/check.sh` exit 0; `scripts/test-check.sh` 18 of 18 ok (clean plus 17 planted defects); shellcheck clean; Ruby YAML parse of both HA packages ok; `git merge-tree` with `origin/main` clean. No type check, lint config or build exists in this repo.

Checked, no problem: runbook ports match `docker/frigate.yml` and `docker/qbittorrent.yml`; README links resolve; no secrets.

Not verified: `docker compose config` (no Docker here, CI runs it); neither HA package was loaded into a live Home Assistant, so entity names (`sensor.backup_last_successful_automatic_backup`, NUT sensors) and template behaviour are from HA documentation knowledge, not a run; DSM UPS menu names. The "HA down" alert still needs an external probe (open in the roadmap).

## Update: branch `mac/offload-feat10-pr-smart-home-kit-230707` (HA down probe, token rotation, runbook drift check)

Verdict: MERGE: yes, with the fixes in `mac/offload-verify10-pr-smart-home-kit-070240` (merge that branch, it contains feat10, verify8, feat8, feat7 and pass3). `git merge-tree` with current `main` is clean.

Merge order: verify10 into `main`, nothing else. It supersedes verify8 (already in its history); do not merge feat10 or verify8 separately.

Real defects found and fixed:
- `scripts/ha-probe.sh` marked the down alert as sent even when `NOTIFY_CMD` failed. One failed Telegram call (network blip on the agent host) meant no alert at all until HA came back, which is the exact case the probe exists for. Same for the recovery message. Fixed: the flag is set only after a successful send, a failed send is retried on the next run (the retried alert names the new count), a failed recovery message keeps the flag so the next run retries it.
- `scripts/ha-probe.sh` read a state count with a leading zero (`08`) as octal: bash arithmetic error and an alert saying "08 перевірок". Fixed with base 10 arithmetic.
- `scripts/check.sh` drift check skipped compose ports bound to an IP (`"127.0.0.1:9443:443"`), so such a port could be missing from the runbook and CI stayed green. Fixed: optional bind IP in the port regex.
- `scripts/check.sh` treated any line containing "port" as a port mention, including "imported", "report", "support", so a year on such a line (`imported in 2026`) failed CI. Fixed: whole word `port`/`ports` or `порт`.
- Tests: `test-ha-probe.sh` gained 8 cases (retry of alert and recovery, octal state); `test-check.sh` gained `runbook-port-ip-bound` plus two must-pass cases (`import-year-not-port`, `ip-bound-port-documented`). Every new case was shown to fail on the original feat10 scripts before committing. `docs/alerts.md` step 4 says a failed send is retried.

Ran: `scripts/check.sh` exit 0; `scripts/test-check.sh` 26 of 26 ok; `scripts/test-ha-probe.sh` 26 of 26 ok; shellcheck clean on all scripts. No type check, lint config or build exists in this repo.

Checked, no problem: token rotation check passes on the real docs and fails on drift and on a removed link; runbook ports and containers match `docker/*.yml`; step numbers cited in `docs/token-rotation.md` (`setup/05` steps 3 to 6, `setup/02` step 6) match the setup files; no secrets.

Not verified: `docker compose config` (no Docker here, CI runs it); the probe was not run against a real HA, so "start page answers 200 without login" is from HA behaviour knowledge (an HTTPS URL with a self-signed certificate or a redirect would count as down); HA token menu names in `docs/token-rotation.md`; the probe is not installed on the agent host and no notify command is chosen (owner step).
