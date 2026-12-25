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
[ -f docker/frigate-config.example.yml ] || { echo "docker/frigate-config.example.yml missing"; status=1; }
# README must tell the reader to replace the agent name placeholder.
grep -q 'AGENT_NAME' README.md || { echo "README lacks AGENT_NAME instruction"; status=1; }
exit $status
