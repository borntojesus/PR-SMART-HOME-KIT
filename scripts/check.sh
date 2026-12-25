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
# Agent token rotation: same interval everywhere, and both places link the procedure.
for f in setup/05-hermes-and-mcp.md docs/agent-safety.md; do
  grep -qE 'Токен мін[а-яі]+ раз на пів року' "$f" || { echo "$f: token rotation interval missing or differs from 'раз на пів року'"; status=1; }
  grep -q 'docs/token-rotation.md' "$f" || { echo "$f does not link docs/token-rotation.md"; status=1; }
done
grep -q 'раз на пів року' docs/token-rotation.md || { echo "docs/token-rotation.md lacks the rotation interval"; status=1; }
# README must tell the reader to replace the agent name placeholder.
grep -q 'AGENT_NAME' README.md || { echo "README lacks AGENT_NAME instruction"; status=1; }
exit $status
