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
exit $status
