#!/usr/bin/env bash
# Proves scripts/check.sh fails on each planted defect and passes on a clean copy.
set -uo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0
run() { # name, setup-command
  rm -rf "$tmp/r"; mkdir "$tmp/r"
  git -C "$root" ls-files -z | tar -C "$root" --null -T - -cf - | tar -C "$tmp/r" -xf -
  (cd "$tmp/r" && git init -q && eval "$2" && git add -A && ./scripts/check.sh >"$tmp/out" 2>&1); rc=$?
  if [ "$1" = clean ]; then want=0; else want=1; fi
  if [ "$rc" -eq "$want" ]; then echo "ok   $1"; else echo "FAIL $1 (rc=$rc)"; cat "$tmp/out"; fail=1; fi
}
run clean true
run broken-link "echo '[x](nope.md)' >> README.md"
run dash "printf 'a \xe2\x80\x94 b\n' >> README.md"
run dsm-port "printf 'services:\n  a:\n    ports:\n      - \"5000:80\"\n' >> docker/jellyfin.yml"
run ha-token "echo 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJhYmNkZWZnaGlqa2xtbm9w.abcdefghij' >> setup/05-hermes-and-mcp.md"
run tailscale-key "echo 'tskey-auth-abcdefghijk123456' >> README.md"
run placeholder "sed -i.bak 's/AGENT_NAME/X/g' README.md && rm README.md.bak"
run camera-password "echo 'path: rtsp://admin:hunter2@192.168.1.5:554/s' >> docker/frigate-config.example.yml"
run acl-wildcard "sed -i.bak 's/tag:ha:8123/tag:ha:*/' docs/tailscale-acl.example.json && rm docs/tailscale-acl.example.json.bak"
run acl-port-range "sed -i.bak 's/tag:nas:445/tag:nas:400-5001/' docs/tailscale-acl.example.json && rm docs/tailscale-acl.example.json.bak"
run acl-port-list "sed -i.bak 's/tag:nas:445/tag:nas:445,5001/' docs/tailscale-acl.example.json && rm docs/tailscale-acl.example.json.bak"
run acl-src-wildcard "sed -i.bak 's/\"autogroup:member\"/\"*\"/' docs/tailscale-acl.example.json && rm docs/tailscale-acl.example.json.bak"
run acl-bad-json "echo '{' >> docs/tailscale-acl.example.json"
run acl-no-deny-test "sed -i.bak 's/\"tag:nas:5001\", //' docs/tailscale-acl.example.json && rm docs/tailscale-acl.example.json.bak"
run ha-yaml-broken "printf 'a: [\n' >> docker/ha-blackout.example.yaml"
run ha-real-notify "sed -i.bak 's/notify.mobile_app_YOUR_PHONE/notify.mobile_app_iphone_dima/' docker/ha-alerts.example.yaml && rm docker/ha-alerts.example.yaml.bak"
run nut-exact-status "printf '  - trigger:\n      - platform: state\n        entity_id: sensor.ups_status\n        to: \"OL\"\n' >> docker/ha-blackout.example.yaml"
run ha-unknown-text "printf '        state: >\n          {%% if x %%}unknown{%% endif %%}\n' >> docker/ha-alerts.example.yaml"
run blackout-restore-ungated "sed -i.bak \"s/is_state('input_boolean.blackout_notified', 'on')/true/\" docker/ha-blackout.example.yaml && rm docker/ha-blackout.example.yaml.bak"
run rotation-drift "sed -i.bak 's/раз на пів року/раз на рік/' docs/agent-safety.md && rm docs/agent-safety.md.bak"
run rotation-unlinked "sed -i.bak 's/, як у .docs\/token-rotation.md.//' setup/05-hermes-and-mcp.md && rm setup/05-hermes-and-mcp.md.bak"
run runbook-port-stale "sed -i.bak 's/\"8080:8080\"/\"8090:8080\"/' docker/qbittorrent.yml && rm docker/qbittorrent.yml.bak"
run runbook-port-unknown "echo '- Port 9999 is the extra UI.' >> docs/runbook.md"
run runbook-container-missing "sed -i.bak 's/container_name: jellyfin/container_name: jellyfin2/' docker/jellyfin.yml && rm docker/jellyfin.yml.bak"
run runbook-port-ip-bound "sed -i.bak 's/      - \"8080:8080\"/&\\
      - \"127.0.0.1:9443:443\"/' docker/qbittorrent.yml && rm docker/qbittorrent.yml.bak"
run runbook-port-unknown-uk "echo '- Порту 9999 немає в compose.' >> docs/runbook.md"
run runbook-port-ipv6-bound "sed -i.bak 's/      - \"8080:8080\"/&\\
      - \"[::1]:9443:443\"/' docker/qbittorrent.yml && rm docker/qbittorrent.yml.bak"
run setup-step-no-prompt "mv prompts/07.md prompts/old-07.md"
run prompt-names-wrong-step "sed -i.bak 's/setup\/03-home-assistant.md/setup\/03-ha.md/' prompts/03.md && rm prompts/03.md.bak"
run setup-renamed "mv setup/06-docker-apps.md setup/06-apps.md"
run start-prompt-drift "sed -i.bak 's/setup\/01-nas.md/setup\/02-tailscale.md/' prompts/00-start.md && rm prompts/00-start.md.bak"
run readme-step-range "touch setup/08-extra.md && echo 'setup/08-extra.md' > prompts/08.md"
run no-continue-prompt "rm prompts/continue.md"
run start-no-progress "sed -i.bak 's/progress.md/notes.md/g' prompts/00-start.md && rm prompts/00-start.md.bak"
run progress-tracked "sed -i.bak '/^progress.md$/d' .gitignore && rm .gitignore.bak"
run setup-no-check "sed -i.bak '/^Перевірка: /d' setup/04-homepod-apple-home.md && rm setup/04-homepod-apple-home.md.bak"
run setup-no-failure-path "sed -i.bak '/^Якщо не вийшло: /d' setup/07-backups.md && rm setup/07-backups.md.bak"
run step-after-check "printf '\\n8. Extra step.\\n' >> setup/03-home-assistant.md"
run failure-before-check "printf 'Перевірка: moved.\\n' >> setup/05-hermes-and-mcp.md && sed -i.bak '/^Перевірка: [^m]/d' setup/05-hermes-and-mcp.md && rm setup/05-hermes-and-mcp.md.bak"
run continue-skips-check "sed -i.bak 's/перевірка пройдена/готово/g' prompts/continue.md && rm prompts/continue.md.bak"
run start-no-check-record "sed -i.bak 's/перевірка пройдена/готово/g' prompts/00-start.md && rm prompts/00-start.md.bak"
run prompt-skips-check "sed -i.bak 's/ Наприкінці.*//' prompts/02.md && rm prompts/02.md.bak"
run start-no-shopping-route "sed -i.bak 's/shopping-list.md/list.md/g' prompts/00-start.md && rm prompts/00-start.md.bak"
run start-no-resume-route "sed -i.bak 's/prompts\/continue.md/prompts\/resume.md/' prompts/00-start.md && rm prompts/00-start.md.bak"
run start-route-missing-file "git mv -q shopping-list.md buy.md 2>/dev/null || mv shopping-list.md buy.md"
run claude-no-shopping-route "sed -i.bak 's/shopping-list.md/list.md/g' CLAUDE.md && rm CLAUDE.md.bak"
run continue-no-shopping-resume "sed -i.bak 's/shopping-list.md/list.md/g' prompts/continue.md && rm prompts/continue.md.bak"
run start-nas-without-disks "sed -i.bak 's/«є NAS з дисками»: /«є NAS»: /' prompts/00-start.md && rm prompts/00-start.md.bak"
run start-unrouted-answer "sed -i.bak 's/є NAS з дисками)/є NAS з дисками; є NAS і HomePod mini)/' prompts/00-start.md && rm prompts/00-start.md.bak"
run start-no-diskless-answer "sed -i.bak 's/є NAS без дисків; //' prompts/00-start.md && rm prompts/00-start.md.bak"
run step05-no-agent-name "sed -i.bak 's/якщо ще не знаєш імʼя мого агента, спершу спитай його. Потім //' prompts/05.md && rm prompts/05.md.bak"
run readme-no-first-minutes "sed -i.bak '/^## Перші 5 хвилин/d' README.md && rm README.md.bak"
run step-prompt-no-progress "sed -i.bak 's/ Після кожного «готово» і після пройденої.*//' prompts/04.md && rm prompts/04.md.bak"
run continue-no-progress-write "sed -i.bak 's/дописуй рядок у progress.md/пиши далі/' prompts/continue.md && rm prompts/continue.md.bak"
run step-prompt-no-claude-md "sed -i.bak 's/Спершу прочитай CLAUDE.md і /Спершу прочитай /' prompts/06.md && rm prompts/06.md.bak"
run step-prompt-no-prev-check "sed -i.bak 's/«setup\/04-homepod-apple-home.md, перевірка пройдена»/попередній крок/' prompts/05.md && rm prompts/05.md.bak"
run claude-no-defer "sed -i.bak '/«відкладено»/d' CLAUDE.md && rm CLAUDE.md.bak"
run claude-defers-base-step "sed -i.bak 's/Кроки 01, 02 і 03 не відкладай/Будь-який крок можна відкласти/' CLAUDE.md && rm CLAUDE.md.bak"
run continue-no-defer "sed -i.bak 's/Файл із рядком «відкладено» теж не зроблений: [^.]*\. //' prompts/continue.md && rm prompts/continue.md.bak"
run start-no-defer "sed -i.bak 's/; крок, для якого цього бракує, відклади, як сказано в CLAUDE.md//' prompts/00-start.md && rm prompts/00-start.md.bak"
run step-prompt-deferred-prev "sed -i.bak 's/ чи «setup\/04-homepod-apple-home.md, відкладено»//' prompts/05.md && rm prompts/05.md.bak"
run base-step-needs-hetzner "sed -i.bak 's/^Перевірка: /Перевірка: з Hetzner порт DSM 5001 недоступний, /' setup/02-tailscale.md && rm setup/02-tailscale.md.bak"
run step02-needs-ha-vm "sed -i.bak 's/^Перевірка: /Перевірка: 8123 віртуалки HA відповідає, /' setup/02-tailscale.md && rm setup/02-tailscale.md.bak"
run step05-no-dsm-deny "sed -i.bak 's/, з Hetzner порт DSM 5001 недоступний//' setup/05-hermes-and-mcp.md && rm setup/05-hermes-and-mcp.md.bak"
run continue-no-finished-state "sed -i.bak 's/дім зібраний/все/' prompts/continue.md && rm prompts/continue.md.bak"
run continue-drops-periodic "sed -i.bak 's/, docs\/offline-check.md//' prompts/continue.md && rm prompts/continue.md.bak"
run periodic-interval-drift "sed -i.bak 's/раз на квартал/раз на рік/' docs/offline-check.md && rm docs/offline-check.md.bak"
run periodic-doc-missing "rm docs/blackout.md && sed -i.bak '/blackout.md/d' README.md && rm README.md.bak"
# Words like "imported" are not port mentions: a year next to them must not fail the check.
pass() { # name, setup-command: check.sh must still pass
  rm -rf "$tmp/r"; mkdir "$tmp/r"
  git -C "$root" ls-files -z | tar -C "$root" --null -T - -cf - | tar -C "$tmp/r" -xf -
  (cd "$tmp/r" && git init -q && eval "$2" && git add -A && ./scripts/check.sh >"$tmp/out" 2>&1); rc=$?
  if [ "$rc" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1 (rc=$rc)"; cat "$tmp/out"; fail=1; fi
}
pass import-year-not-port "echo '- Docs were imported in 2026, support since 2025.' >> docs/runbook.md"
pass import-year-not-port-uk "echo '- Фото імпортовано у 2026, експорт з 2025.' >> docs/runbook.md"
pass ip-bound-port-documented "sed -i.bak 's/\"8080:8080\"/\"127.0.0.1:8080:8080\"/' docker/qbittorrent.yml && rm docker/qbittorrent.yml.bak"
exit $fail
