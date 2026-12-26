# Merge readiness: `mac/offload-r11-pr-smart-home-kit-082635`, 2026-12-26

Base: `origin/mac/offload-verify10-pr-smart-home-kit-070240` at `2bc7d23`. `origin/main` is at `635c3c2`, which is already in this branch's history, so merging `main` in was a no-op ("Already up to date", no conflicts). The branch is 3 commits plus this file ahead of `main`.

## What changes for the owner

- `scripts/ha-probe.sh` (the external "HA is down" probe for the agent host): if the notify command fails (for example a network blip on the Telegram call), the alert is no longer lost. It is retried on the next cron run. A failed recovery message is retried the same way. Before this, one failed send meant silence until HA came back.
- `scripts/ha-probe.sh`: a state file count with a leading zero (`08`) no longer breaks the script with a bash octal error.
- `scripts/check.sh`: compose ports bound to an IP (`"127.0.0.1:9443:443"`) are now checked against `docs/runbook.md`; words like "imported", "report", "support" no longer count as port mentions, so a year next to them does not fail CI.
- `docs/alerts.md` step 4 says a failed send is retried.
- Tests for each of the above in `scripts/test-ha-probe.sh` and `scripts/test-check.sh`; review notes appended to `docs/audits/merge-review-2026-12-25.md`.

## Checks run on this branch (2026-12-26)

- `scripts/check.sh`: exit 0 (compose check skipped: no `docker compose` on this Mac, CI runs it).
- `scripts/test-check.sh`: 26 of 26 ok.
- `scripts/test-ha-probe.sh`: 26 of 26 ok.
- `shellcheck scripts/*.sh`: clean.
- Relative links in all tracked `.md` files resolve.
- The repo has no package manager, type checker, linter config or build step, so there is nothing else to run.

## Cleanup

Looked for duplicate docs, dead code and unused dependencies. None found: the two audit files cover different things (deep audit of `main`, merge reviews), there are no dependency manifests, every script is used by CI or the docs. Nothing removed.

## Risks

- Behaviour change: with a broken `NOTIFY_CMD` the probe now writes an error to stderr on every run until the command works, instead of once. With cron mail configured this means one mail per run (every 5 minutes) while the notify command is broken.
- The probe was never run against a real Home Assistant. "Start page answers 200 without login" is from HA behaviour knowledge; an HTTPS URL with a self-signed certificate or a redirect counts as down.
- `docker compose config` was not run here; it runs in CI on push.

## What the owner must do

No migrations, no new settings. The probe is still not installed on the agent host: follow `docs/alerts.md` (crontab line, choose `NOTIFY_CMD`). If the probe is already installed, copying the new `scripts/ha-probe.sh` over it is enough; the state file format (`fails alerted`) is unchanged.

## Rollback

Repo only, nothing deployed. Revert the merge commit on `main` (`git revert -m 1 <merge>`), or revert `e592720` and `9bc2137` to restore the old scripts. On the agent host, put back the previous `ha-probe.sh`; the state file works with both versions.
