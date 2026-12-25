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
