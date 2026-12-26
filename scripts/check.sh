#!/usr/bin/env bash
# Local checks: compose files are valid, no dash punctuation in kit text.
set -euo pipefail
cd "$(dirname "$0")/.."
status=0
if docker compose version >/dev/null 2>&1; then
  for f in docker/*.yml; do docker compose -f "$f" config -q || status=1; done
else
  echo "docker compose not found, compose check skipped"
fi
if git grep -nE '—|–' -- '*.md' ':!docs/audits' ':!docs/research'; then
  echo "dash punctuation found"; status=1
fi
# Relative markdown links must point to existing files.
while IFS= read -r hit; do
  f=${hit%%:*}; link=${hit#*:}; link=${link%%#*}
  [ -e "$(dirname "$f")/$link" ] || { echo "broken link in $f: $link"; status=1; }
done < <(git grep -noE '\]\([^)h#][^)]*\)' -- '*.md' ':!docs/research' | sed -E 's/^([^:]+):[0-9]+:\]\((.*)\)$/\1:\2/')
# DSM owns 5000/5001: no compose may publish them on the host.
if git grep -nE '"?(5000|5001):' -- 'docker/*.yml'; then echo "host port clashes with DSM"; status=1; fi
# No secrets in tracked files: JWT-like HA tokens, Tailscale keys, GitHub tokens, private keys.
if git grep -nE 'eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}|tskey-[A-Za-z0-9-]{10,}|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY' -- . ':!scripts/test-check.sh'; then
  echo "possible secret committed"; status=1
fi
# RTSP URLs in tracked files must use <PLACEHOLDER> credentials, never real ones.
if git grep -nE 'rtsp://[^<[:space:]/@]+:[^<[:space:]/@]+@' -- . ':!scripts/test-check.sh'; then
  echo "camera credentials committed"; status=1
fi
# Tailscale ACL example: valid JSON, agent never gets a wildcard or DSM ports, deny test present.
python3 - <<'PY' || status=1
import json, sys
d = json.load(open("docs/tailscale-acl.example.json"))
DSM = {5000, 5001}
def ports(spec):
    if spec == "*":
        return None  # everything
    out = set()
    for part in spec.split(","):
        lo, _, hi = part.partition("-")
        out |= set(range(int(lo), int(hi or lo) + 1))
    return out
bad = []
for r in d["acls"]:
    # a wildcard source also covers the agent
    if "tag:agent" in r["src"] or "*" in r["src"]:
        for dst in r["dst"]:
            spec = dst.rsplit(":", 1)[1]
            try:
                p = ports(spec)
            except ValueError:
                bad.append(dst); continue
            if p is None or p & DSM:
                bad.append(dst)
deny = {x for t in d.get("tests", []) if t.get("src") == "tag:agent" for x in t.get("deny", [])}
if bad:
    print("tailscale ACL gives the agent too much:", bad); sys.exit(1)
if not {"tag:nas:5001", "tag:nas:5000"} <= deny:
    print("tailscale ACL lacks deny test for DSM ports"); sys.exit(1)
PY
[ -f docker/frigate-config.example.yml ] || { echo "docker/frigate-config.example.yml missing"; status=1; }
# HA example packages: valid YAML, phone service stays a placeholder, no real tokens.
for f in docker/ha-*.example.yaml; do
  [ -e "$f" ] || continue
  if command -v ruby >/dev/null 2>&1; then
    ruby -ryaml -e 'YAML.safe_load(File.read(ARGV[0]))' "$f" 2>/dev/null || { echo "invalid YAML: $f"; status=1; }
  else
    echo "ruby not found, YAML check skipped for $f"
  fi
  grep -q 'notify\.mobile_app_YOUR_PHONE' "$f" || { echo "$f lacks the notify placeholder"; status=1; }
  if grep -nE 'notify\.mobile_app_[a-z0-9]' "$f"; then echo "$f has a real notify service"; status=1; fi
done
# NUT status is a list of flags ("OL CHRG", "OB DISCHRG LB"): exact state matches never fire.
if git grep -nE '^[[:space:]]*(to|from|state): *"?(OL|OB)' -- 'docker/ha-*.example.yaml'; then
  echo "exact NUT status match, test flags with a template instead"; status=1
fi
# A template sensor with a unit must not render the text "unknown": HA rejects non-numeric states.
if git grep -nE '%\}[[:space:]]*unknown' -- 'docker/ha-*.example.yaml'; then
  echo "template renders text unknown, use availability instead"; status=1
fi
# Blackout: "mains restored" goes out only after a sent "mains lost" (that one waits 30 s),
# gated by a helper the outage automation turns on, so a 2 s flicker sends nothing.
if command -v ruby >/dev/null 2>&1; then
  ruby -ryaml -e '
    d = YAML.safe_load(File.read("docker/ha-blackout.example.yaml"))
    a = d.fetch("automation").to_h { |x| [x["id"], x.to_yaml] }
    h = "input_boolean.blackout_notified"
    ok = d.fetch("input_boolean", {}).key?("blackout_notified") &&
      a["blackout_on_battery"].to_s.include?(h) && a["blackout_mains_back"].to_s.include?("is_state(\x27#{h}\x27, \x27on\x27)")
    exit(ok ? 0 : 1)' || { echo "docker/ha-blackout.example.yaml: mains restored is not gated by input_boolean.blackout_notified"; status=1; }
else
  echo "ruby not found, blackout restore gate check skipped"
fi
# Agent token rotation: same interval everywhere, and both places link the procedure.
for f in setup/05-hermes-and-mcp.md docs/agent-safety.md; do
  grep -qE 'Токен мін[а-яі]+ раз на пів року' "$f" || { echo "$f: token rotation interval missing or differs from 'раз на пів року'"; status=1; }
  grep -q 'docs/token-rotation.md' "$f" || { echo "$f does not link docs/token-rotation.md"; status=1; }
done
grep -q 'раз на пів року' docs/token-rotation.md || { echo "docs/token-rotation.md lacks the rotation interval"; status=1; }
# Docs must match compose: every published host port and container is in the runbook,
# and every port the runbook or setup/06 names is published (8123 is the HA VM, not compose).
python3 - <<'PY2' || status=1
import glob, re, sys
host_ports, names = set(), set()
for f in sorted(glob.glob("docker/*.yml")):
    for line in open(f, encoding="utf-8"):
        m = re.match(r'\s*-\s*"?(?:\[[0-9a-fA-F:]*\]:|[\d.]+:)?(\d+):\d+', line)  # optional bind IP (v4 or [v6])
        if m:
            host_ports.add(m.group(1))
        m = re.match(r'\s*container_name:\s*(\S+)', line)
        if m:
            names.add(m.group(1))
runbook = open("docs/runbook.md", encoding="utf-8").read()
bad = [f"runbook lacks host port {p}" for p in sorted(host_ports) if not re.search(rf"(?<!\d){p}(?!\d)", runbook)]
bad += [f"runbook lacks container {n}" for n in sorted(names) if f"`{n}`" not in runbook]
for f in ("docs/runbook.md", "setup/06-docker-apps.md"):
    for i, line in enumerate(open(f, encoding="utf-8"), 1):
        if not re.search(r"(?<![a-z])ports?\b|(?<![а-яіїєґ])порт(?:а|у|и|ів|ом|ам|ами|ах)?(?![а-яіїєґ])", line, re.I):  # not import/report/імпорт/експорт
            continue
        for p in re.findall(r"(?<![\d./:-])(\d{4,5})(?![\d-])", line):
            if p != "8123" and p not in host_ports:
                bad.append(f"{f}:{i}: port {p} is not published in docker/*.yml")
if bad:
    print("docs and compose disagree:", *bad, sep="\n  "); sys.exit(1)
PY2
# Main flow: every setup step has a prompt naming exactly that file, and every prompt
# points to a step that exists (prompt references are plain text, the link check misses them).
for f in setup/[0-9][0-9]-*.md; do
  n=$(basename "$f"); n=${n%%-*}
  p=prompts/$n.md
  [ -f "$p" ] || { echo "$f has no prompt $p"; status=1; continue; }
  grep -qF "$f" "$p" || { echo "$p does not name $f"; status=1; }
done
for p in prompts/*.md; do
  while read -r ref; do
    [ -f "$ref" ] || { echo "$p names missing $ref"; status=1; }
  done < <(grep -oE 'setup/[A-Za-z0-9._-]+\.md' "$p")
done
steps=(setup/[0-9][0-9]-*.md)
first=${steps[0]}
grep -qF "$first" prompts/00-start.md || { echo "prompts/00-start.md does not start at $first"; status=1; }
grep -qF "$first" CLAUDE.md || { echo "CLAUDE.md does not start at $first"; status=1; }
# README states the step range ("кроки 01-NN"): it must match the last setup file.
last=$(basename "${steps[${#steps[@]}-1]}"); last=${last%%-*}
grep -q "кроки 01-$last" README.md || { echo "README step range does not end at $last"; status=1; }
# Each setup step ends with a check and a failure path, and every step prompt asks for the check.
for f in setup/[0-9][0-9]-*.md; do
  grep -q '^Перевірка: ' "$f" || { echo "$f lacks a 'Перевірка:' line"; status=1; }
  grep -q '^Якщо не вийшло: ' "$f" || { echo "$f lacks an 'Якщо не вийшло:' line"; status=1; }
  # They must be the last two paragraphs: a step appended below the check would be skipped by it.
  tail2=$(grep -v '^[[:space:]]*$' "$f" | tail -n2 | sed -e 's/^Перевірка: .*/Перевірка: /' -e 's/^Якщо не вийшло: .*/Якщо не вийшло: /' | tr '\n' '|')
  case "$tail2" in "Перевірка: |Якщо не вийшло: |") ;; *) echo "$f must end with 'Перевірка:' then 'Якщо не вийшло:'"; status=1;; esac
  n=$(basename "$f"); n=${n%%-*}
  grep -q 'Перевірку' "prompts/$n.md" 2>/dev/null || { echo "prompts/$n.md does not ask for the check"; status=1; }
done
# Resume flow: progress lives in progress.md, which never goes to git.
grep -q 'progress.md' prompts/continue.md 2>/dev/null || { echo "prompts/continue.md missing or does not read progress.md"; status=1; }
grep -q 'progress.md' prompts/00-start.md || { echo "prompts/00-start.md does not write progress.md"; status=1; }
grep -q 'progress.md' CLAUDE.md || { echo "CLAUDE.md does not mention progress.md"; status=1; }
# A file counts as done only when its check passed, so a resumed chat never skips a check.
for f in CLAUDE.md prompts/00-start.md prompts/continue.md; do
  grep -q 'перевірка пройдена' "$f" 2>/dev/null || { echo "$f does not record or require 'перевірка пройдена' in progress.md"; status=1; }
done
# Step prompts are often pasted alone into Claude Desktop, which does not load CLAUDE.md by itself:
# each must read CLAUDE.md and progress.md and keep appending to progress.md, like a resumed chat.
for p in prompts/[0-9][0-9].md prompts/continue.md; do
  [ "$p" = prompts/00.md ] && continue
  grep -q 'прочитай CLAUDE.md\|Прочитай CLAUDE.md' "$p" || { echo "$p does not read CLAUDE.md"; status=1; }
  grep -q 'дописуй рядок у progress.md' "$p" || { echo "$p does not keep writing progress.md"; status=1; }
done
# A step prompt names the previous step's passed check, so a skipped step is noticed before starting.
for p in prompts/[0-9][0-9].md; do
  n=$(basename "$p" .md); [ "$n" = 01 ] && continue
  prev=$(printf '%02d' $((10#$n - 1))); pf=$(compgen -G "setup/$prev-*.md" | head -n1) || true
  [ -n "$pf" ] || continue
  grep -qF "«$pf, перевірка пройдена»" "$p" || { echo "$p does not ask whether $pf passed its check"; status=1; }
done
# A step that lacks a device or service is deferred, not a dead end, and never one the rest stands on.
for f in CLAUDE.md prompts/continue.md; do
  grep -q '«відкладено»' "$f" || { echo "$f does not handle a deferred step ('відкладено')"; status=1; }
done
grep -q 'Кроки 01, 02 і 03 не відкладай' CLAUDE.md || { echo "CLAUDE.md lets steps 01-03 be deferred"; status=1; }
# Steps 01-03 cannot be deferred, so their check must not need the Hetzner server (deferrable,
# step 05) or the HA VM before step 03 makes it; the agent server's tailnet check lives in step 05.
for f in setup/01-*.md setup/02-*.md setup/03-*.md; do
  if grep '^Перевірка: ' "$f" | sed 's/[^.]*перевіряються на кроці 05[^.]*\.//' | grep -qi 'hetzner\|сервер[а-я]* агента'; then
    echo "$f check needs the Hetzner server, but the step cannot be deferred"; status=1
  fi
done
if grep '^Перевірка: ' setup/02-*.md | sed 's/[^.]*перевіряються на кроці 05[^.]*\.//' | grep -q '8123'; then
  echo "setup/02 check needs the HA VM, which step 03 creates"; status=1
fi
grep '^Перевірка: ' setup/05-*.md | grep -q '5001' || { echo "setup/05 check does not test that the agent server cannot reach DSM 5001"; status=1; }
grep -q 'відклади' prompts/00-start.md || { echo "prompts/00-start.md does not defer a step that lacks hardware"; status=1; }
for p in prompts/05.md prompts/06.md prompts/07.md; do
  grep -q '«setup/[^»]*, відкладено»' "$p" || { echo "$p warns about a deferred previous step as if it failed"; status=1; }
done
# Finished house: the resume prompt offers the periodic checks, each named doc exists
# and still states the interval the prompt promises (quarterly or every half year).
grep -q 'дім зібраний' prompts/continue.md || { echo "prompts/continue.md has no finished state"; status=1; }
for pair in setup/07-backups.md:квартал docs/offline-check.md:квартал docs/blackout.md:квартал \
            docs/agent-safety.md:квартал docs/token-rotation.md:'пів року'; do
  f=${pair%%:*}; every=${pair#*:}
  grep -qF "$f" prompts/continue.md || { echo "prompts/continue.md does not offer the periodic check in $f"; status=1; }
  [ -f "$f" ] || { echo "prompts/continue.md names missing $f"; status=1; continue; }
  grep -qi "раз на $every" "$f" || { echo "$f no longer says 'раз на $every', prompts/continue.md promises it"; status=1; }
done
grep -qx 'progress.md' .gitignore || { echo ".gitignore does not ignore progress.md"; status=1; }
# README must tell the reader to replace the agent name placeholder.
grep -q 'AGENT_NAME' README.md || { echo "README lacks AGENT_NAME instruction"; status=1; }
# First launch: a newcomer without hardware is routed to the shopping list, not to "insert disks",
# an existing progress.md resumes instead of restarting, and the README says what happens first.
for f in shopping-list.md prompts/continue.md; do
  grep -qF "$f" prompts/00-start.md || { echo "prompts/00-start.md does not route to $f"; status=1; }
  [ -f "$f" ] || { echo "prompts/00-start.md names missing $f"; status=1; }
done
grep -qF 'shopping-list.md' CLAUDE.md || { echo "CLAUDE.md does not route a newcomer without hardware to shopping-list.md"; status=1; }
# A resumed chat after shopping only must not jump to "insert disks"; a NAS without disks goes shopping;
# the agent name is asked at step 05 even when the chat was resumed and never saw prompts/00-start.md.
grep -qF 'shopping-list.md' prompts/continue.md || { echo "prompts/continue.md does not resume a shopping-only progress.md"; status=1; }
grep -qF '«є NAS з дисками»: почни з setup/01-nas.md' prompts/00-start.md || { echo "prompts/00-start.md sends a NAS without disks to setup/01-nas.md"; status=1; }
# Every answer the first question offers has its own route ("«answer»"), and a NAS without disks is offered.
opts=$(sed -n 's/.*що вже є вдома (\([^)]*\)).*/\1/p' prompts/00-start.md)
[ -n "$opts" ] || { echo "prompts/00-start.md lacks the first question with its answers"; status=1; }
case ";$opts;" in *"; є NAS без дисків;"*|*";є NAS без дисків;"*) ;; *) echo "prompts/00-start.md does not offer 'є NAS без дисків'"; status=1;; esac
while IFS= read -r o; do
  o=$(printf '%s' "$o" | sed -e 's/^ *//' -e 's/ *$//'); [ -n "$o" ] || continue
  grep -qF "«${o}»" prompts/00-start.md || { echo "prompts/00-start.md offers '$o' but has no route for it"; status=1; }
done < <(printf '%s\n' "$opts" | tr ';' '\n')
grep -q 'імʼя' prompts/05.md || { echo "prompts/05.md does not ask for the agent name"; status=1; }
grep -q '^## Перші 5 хвилин' README.md || { echo "README lacks the 'Перші 5 хвилин' section"; status=1; }
exit $status
