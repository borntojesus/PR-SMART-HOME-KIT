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

## Update: independent review of `mac/offload-r11-pr-smart-home-kit-082635` (verify10 plus merge-ready note)

Verdict: MERGE: yes, with the fix in `mac/offload-vr11-pr-smart-home-kit-082831` (merge that branch, it contains r11, verify10 and everything before it). `origin/main` is already in its history.

Merge order: vr11 into `main`, nothing else. Do not merge r11, verify10 or earlier branches separately.

Real defects found and fixed:
- `scripts/check.sh` port mention filter fixed the English case (`imported`, `support`) but kept a bare substring match for `порт`. The docs are in Ukrainian, so a line like `Фото імпортовано у 2026, експорт з 2025` still failed CI with "port 2026 is not published". Fixed: `порт` must be a whole word with its case endings (`порту`, `порти`, `портів`, ...), not part of `імпорт`, `експорт`, `портал`.
- The bind IP regex accepted only IPv4, so `"[::1]:9443:443"` was skipped by the drift check. Fixed: optional `[v6]:` prefix too.
- Tests: `test-check.sh` gained `runbook-port-unknown-uk`, `runbook-port-ipv6-bound` and the must-pass case `import-year-not-port-uk`. The IPv6 and `імпорт` cases fail on the r11 `check.sh` (shown before committing).

Checked, no problem: `ha-probe.sh` retry logic (failed down alert retried with new count, failed recovery keeps the flag, no recovery message when no down alert was delivered), base 10 state parsing, `set -u` without `set -e` so a failed notify does not abort before the state write; `docs/audits/merge-ready.md` matches the diff.

Ran: `scripts/check.sh` exit 0; `scripts/test-check.sh` 29 of 29 ok; `scripts/test-ha-probe.sh` 26 of 26 ok; shellcheck clean. No type check, lint config or build exists in this repo.

Not verified: `docker compose config` (no Docker on this Mac, CI runs it); the probe against a real HA; IPv6 bind with no brackets is not valid compose syntax and is not handled.

## Update: independent review of `mac/offload-r12-pr-smart-home-kit-102520` (setup and prompt drift check, resume prompt, step checks)

Verdict: MERGE: yes, with the fixes in `mac/offload-vr12-pr-smart-home-kit-103119` (merge that branch, it contains r12, vr11 and everything before it). `git merge-tree` with current `origin/main` (`635c3c2`) is clean.

Merge order: vr12 into `main`, nothing else. It supersedes vr11 and r12; do not merge them separately.

Real defects found and fixed:
- Resume could skip a step's check. `progress.md` recorded only items ("файл, номер пункту"), and `prompts/continue.md` resumed from "the first step not in progress.md". After all items of a file were done but its «Перевірка» had not passed, a new chat moved on to the next file, against the rule in `CLAUDE.md` that a file is closed only by its check. Fixed: `CLAUDE.md` and `prompts/00-start.md` write a separate "перевірка пройдена" line, `prompts/continue.md` counts a file done only with that line and starts from the check when all items are there.
- The author's claim "every setup file ends with Перевірка and Якщо не вийшло" was not enforced: `check.sh` only looked for the lines anywhere. A new numbered step appended below the check (the natural way to extend a file) passed CI and would sit after the check. Fixed: the last two non-empty lines must be `Перевірка:` then `Якщо не вийшло:`.
- Step and prompt names were matched as regex substrings (`grep -q "$f"`, the dot matches anything); now fixed strings. The new code also had 3 shellcheck infos (`ls` in a pipe, word splitting of grep output); replaced with a glob array and a `while read` loop, shellcheck is clean again.
- Tests: `test-check.sh` gained `step-after-check`, `failure-before-check`, `continue-skips-check`, `start-no-check-record`. All four fail on the r12 `check.sh` (rc=0) and pass now.

Checked, no problem: every setup file has a matching prompt naming it, every prompt reference resolves, README range "кроки 01-07" matches, `progress.md` is ignored by git, no dashes or secrets in the new text.

Ran: `scripts/check.sh` exit 0; `scripts/test-check.sh` 44 of 44 ok; `scripts/test-ha-probe.sh` all ok; shellcheck clean. No type check, lint config or build exists in this repo.

Not verified: `docker compose config` (no Docker on this Mac, CI runs it); the resume flow was not tried in a real Claude Desktop chat; the «Перевірка» texts (DSM menu names, HA and Tailscale behaviour) were not run against live systems. Pre-existing, not from r12: under `LC_ALL=C` `check.sh` fails the token rotation check on Cyrillic text (CI uses a UTF-8 locale, so CI is green).

## Update: independent review of `mac/offload-r13-pr-smart-home-kit-113921` (probe exit 2, blackout restore gate)

Verdict: MERGE: yes, with the fix in `mac/offload-vr13-pr-smart-home-kit-114428` (merge that branch, it contains r13, vr12 and everything before it). `git merge-tree` with current `origin/main` (`635c3c2`) is clean.

Merge order: vr13 into `main`, nothing else. It supersedes r13 and vr12; do not merge them separately.

Real defect found and fixed:
- r13 checked the state file only when saving, after curl and after `notify`. A read-only state file holding `0 1` (alert sent) with HA up sent «Home Assistant знову відповідає» on every run, every 5 minutes, and then exited 2. With `FAILS_BEFORE_ALERT=1` and an unwritable state directory it sent the down alert on every run. The redirect error also leaked a raw `Permission denied` line despite `2>/dev/null` (redirect order). Fixed: the probe proves the state file is writable (append of nothing) before curl and before any message, and exits 2 without sending; `docs/alerts.md` step 4 says so and that exit 2 means HA is not checked at all.
- Tests: `test-ha-probe.sh` gained `read-only state sends no repeated recovery`, `no raw shell error`, `unwritable state with threshold 1 sends no alert spam`. All three failed on the r13 script (3 messages sent) before the fix.
- Small: `check.sh` now prints a line when the Ruby blackout gate check is skipped, as it does for the compose check.

Author claims checked: missing curl exits 2 and sends nothing (true); unwritable state directory exits 2 (true, but see the defect above); blackout restore is gated by `input_boolean.blackout_notified`, a flicker under 30 s sends neither message, the helper has no `initial` so HA restores it after a NAS shutdown and the `homeassistant: start` trigger or the `OL` template trigger sends the restore once NUT reports mains (logic correct on paper). The author's curl test points at the stopped stub (`$up` after the first stub is killed); it still proves the exit 2, since without curl nothing is contacted.

Ran: `scripts/check.sh` exit 0; `scripts/test-check.sh` 45 of 45 ok; `scripts/test-ha-probe.sh` 34 of 34 ok; shellcheck clean. No type check, lint config or build exists in this repo.

Not verified: the blackout package in a live Home Assistant (template trigger timing at startup, NUT sensor names, `input_boolean` restore); a failed outage notification still leaves the helper on, so a restore message can arrive without a delivered outage message; exit 2 of the probe reaches the owner only if cron mail is set up on the agent host (owner step); `docker compose config` (no Docker on this Mac, CI runs it).

## Update: independent review of `mac/offload-r14-pr-smart-home-kit-124519` (first launch routes)

Verdict: MERGE: yes, with the fixes in `mac/offload-vr14-pr-smart-home-kit-125012` (merge that branch, it contains r14, vr13 and everything before it). `git merge-tree` with current `origin/main` is clean.

Merge order: vr14 into `main`, nothing else. It supersedes r14 and vr13; do not merge them separately.

Real defects found and fixed:
- The resume path undid the new route. `prompts/00-start.md` sends a chat to `prompts/continue.md` whenever `progress.md` exists, but `continue.md` knew only setup steps and resumed from "the first undone item", which for a newcomer who only went shopping is `setup/01-nas.md` item 1, «Встав диски», with no NAS at home. The start prompt also never said to record the shopping pass in `progress.md`. Fixed: the start prompt writes a `shopping-list.md` line; `continue.md` asks first whether NAS and disks are on hand when only shopping lines exist.
- A NAS without disks went to `setup/01-nas.md` (the answer options were "нічого" and "є NAS"), while `CLAUDE.md` says to start there only when NAS and disks are there. Fixed: "Є NAS з дисками" goes to setup, NAS without disks goes to the shopping list, in both files.
- "The agent name is asked at step 05" lived only in the start prompt. A chat resumed with `continue.md` never sees it, and `prompts/05.md` did not ask. Fixed: `prompts/05.md` asks for the name if it is not known, `CLAUDE.md` says the same.
- Tests: `check.sh` gained three checks; `test-check.sh` gained `continue-no-shopping-resume`, `start-nas-without-disks`, `step05-no-agent-name`, all failing on planted defects; `start-no-shopping-route` now replaces every occurrence (the file names the list twice now).

Author claims checked: resume from `progress.md` in the start prompt (true), one question with three options (true), no purchase without «так» (true), README «Перші 5 хвилин» (true), five new drift tests in `test-check.sh` that fail on planted defects (true).

Ran: `scripts/check.sh` exit 0; `scripts/test-check.sh` 53 of 53 ok; `scripts/test-ha-probe.sh` 34 of 34 ok; shellcheck clean. No type check, lint config or build exists in this repo.

Not verified: the first launch in a real Claude Desktop chat with a newcomer (the checks are text drift checks, they do not prove how Claude behaves); `docker compose config` (no Docker on this Mac, CI runs it).

## Update: independent review of `mac/offload-r15-pr-smart-home-kit-144559` (no changes)

The r15 branch does not exist on `origin`: its author changed and pushed nothing and reports the tree equals vr14 (`d8eb59a`). Reviewed vr14 instead, the last unit of work being the r14 first launch routes.

Verdict: MERGE: yes, with the fix in `mac/offload-vr15-pr-smart-home-kit-144953` (merge that branch, it contains vr14, r14 and everything before it). `git merge-tree` with current `origin/main` (`635c3c2`) is clean.

Merge order: vr15 into `main`, nothing else. It supersedes vr14; do not merge vr14, r14 or earlier branches separately. There is nothing to merge from r15.

Real defect found and fixed:
- The first question and its routes did not match. `prompts/00-start.md` offered three answers (`нічого не куплено; є NAS з дисками; є NAS і HomePod mini`) but routed only «нічого» or «NAS без дисків» to shopping and «NAS з дисками» to setup. The third answer had no route, and «NAS без дисків», which vr14 added a route for, was never offered, so a person with a bare NAS would most likely pick «є NAS і HomePod mini» and Claude would have to guess, the same «Встав диски» without disks case vr14 meant to close. Fixed: the answers are `нічого не куплено; є NAS без дисків; є NAS з дисками`, each route quotes its answer («...»), and with a NAS with disks Claude marks what is still missing (HomePod mini for step 04) in `shopping-list.md` with no purchase without «так». README «Перші 5 хвилин» names the NAS without disks case too.
- Tests: `check.sh` now extracts the offered answers and fails when one has no «answer» route or when «є NAS без дисків» is not offered; `test-check.sh` gained `start-unrouted-answer` and `start-no-diskless-answer`. The vr14 `check.sh` passes (rc=0) with an unrouted answer planted; the new one fails.

Author claims checked: no commit and nothing pushed (true, the branch is absent on `origin`); first launch, resume and shopping drift tests in `test-check.sh` fail on planted defects (true); 34 probe tests (true, 34 of 34 ok); «Світло повернулось» gated on a sent «Світло зникло» (true on paper, checked by the Ruby gate check). The claim that the remaining scenarios need live HA or a real chat is fair; this review's defect was still catchable in text.

Ran: `scripts/check.sh` exit 0 (also under `en_US.UTF-8`); `scripts/test-check.sh` 55 of 55 ok; `scripts/test-ha-probe.sh` 34 of 34 ok; shellcheck clean. No type check, lint config or build exists in this repo.

Not verified: the first launch in a real Claude Desktop chat (drift checks prove the text, not Claude's behaviour); `docker compose config` (no Docker on this Mac, CI runs it); HA packages in a live Home Assistant.

## Update: independent review of `mac/offload-r16-pr-smart-home-kit-160647` (step prompts record progress, deferred steps, finished house)

Reviewed `b6caa23..7e12dd6` (four commits on top of vr15). Fix and this note are on `mac/offload-vr16-pr-smart-home-kit-161940`.

Verdict: MERGE: yes, with the fix in vr16 (merge vr16, it contains r16, vr15 and everything before it). `git merge-tree` with current `origin/main` (`635c3c2`) is clean.

Merge order: vr16 into `main`, nothing else. Do not merge r16, vr15 or earlier branches separately.

Real defect found and fixed:
- The new deferral rule was a dead end for the case it names. CLAUDE.md and README promise that without a Hetzner server Claude defers steps 05 and 07 and goes on, and steps 01 to 03 cannot be deferred. But the «Перевірка» of `setup/02-tailscale.md` required `tailscale status` on the agent server, DSM 5001 closed from Hetzner and port 8123 of the HA VM answering. Without Hetzner that check can never pass, so the owner is stuck at step 02 forever; and even with Hetzner it cannot pass before step 03 creates the HA VM, while the step 03 prompt warns when step 02 has not passed. The author saw the Hetzner half and left it as "the owner's call"; it is a contradiction inside the branch, not a decision.
- Fixed: step 02's check now needs only the owner's devices (NAS sees iPhone and Windows, DSM opens from iPhone over Tailscale, 2FA and device approval on); item 2 adds the Hetzner node now if it exists, otherwise items 2, 6 and 7 for it are done at step 05. Step 05 item 3 says so, and step 05's check gained the agent server part (NAS and HA VM visible, DSM 5001 closed, 8123 open), where both the server and HA exist.
- Tests: `check.sh` fails when the check of step 01, 02 or 03 needs the Hetzner/agent server, when step 02's check needs 8123, or when step 05's check drops the 5001 test; `test-check.sh` gained `base-step-needs-hetzner`, `step02-needs-ha-vm`, `step05-no-dsm-deny`, each failing on the planted defect. Roadmap item 14 updated.

Author claims checked: step prompts 01 to 07 read CLAUDE.md and progress.md and append to it (true); 02 to 07 warn on an unpassed previous step, 05 to 07 accept «відкладено» (true; 02 to 04 rightly do not, 01 to 03 cannot be deferred); `continue.md` handles deferred files and the finished house, oldest periodic check first, restore minutes recorded (true); each periodic doc exists and states its interval (true, `check.sh` enforces it); the new drift tests fail on planted defects (true); shellcheck clean (true).

Minor, not fixed: a periodic restore test writes the same «setup/07-backups.md, перевірка пройдена» marker as finishing step 07; harmless, the latest date is what counts. No rule for a failed periodic check beyond the step's «Якщо не вийшло».

Ran: `scripts/check.sh` exit 0 (also under `en_US.UTF-8`); `scripts/test-check.sh` 71 of 71 ok; `scripts/test-ha-probe.sh` 34 of 34 ok; shellcheck clean. No type check, lint config or build exists in this repo.

Not verified: the flow in a real Claude Desktop chat (drift checks prove the text, not Claude's behaviour); the new step 02 check on real DSM and Tailscale; `docker compose config` (no Docker on this Mac, CI runs it).
