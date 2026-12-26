#!/usr/bin/env bash
# External "Home Assistant is down" probe. Run it from a host outside the home
# (the agent host on Hetzner), for example from cron every 5 minutes.
# HA cannot report its own death, so this script does it from the outside.
#
# Env:
#   HA_URL              required, HA address over Tailscale, e.g. http://homeassistant:8123
#   FAILS_BEFORE_ALERT  failed checks in a row before an alert (default 3)
#   PROBE_STATE         state file (default ${XDG_STATE_HOME:-$HOME/.local/state}/ha-probe/state)
#   NOTIFY_CMD          command that sends a message, gets the text as its first argument;
#                       if empty, the message goes to stderr (cron then mails it, if set up)
#   PROBE_TIMEOUT       seconds per request (default 10)
#
# No token is needed: the probe only asks for the HA start page.
# Exit code: 0 when HA answered, 1 when it did not, 2 on a usage error
# (also: curl missing or the state file cannot be written).
set -uo pipefail

[ -n "${HA_URL:-}" ] || { echo "set HA_URL, e.g. http://homeassistant:8123" >&2; exit 2; }
fails_before_alert=${FAILS_BEFORE_ALERT:-3}
state=${PROBE_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/ha-probe/state}
timeout=${PROBE_TIMEOUT:-10}

case $fails_before_alert in ''|*[!0-9]*|0) echo "FAILS_BEFORE_ALERT must be a positive integer" >&2; exit 2;; esac
case $timeout in ''|*[!0-9]*|0) echo "PROBE_TIMEOUT must be a positive integer" >&2; exit 2;; esac

command -v curl >/dev/null 2>&1 || { echo "ha-probe: curl not found, install it; HA was not checked" >&2; exit 2; }

notify() {
  if [ -n "${NOTIFY_CMD:-}" ]; then
    # shellcheck disable=SC2086 # NOTIFY_CMD may hold a command with its own arguments
    $NOTIFY_CMD "$1" && return 0
    echo "ha-probe: notify command failed, will retry next run: $1" >&2
    return 1
  else
    echo "ha-probe: $1" >&2
  fi
}

# Without a writable state every run starts from 0 and the alert never fires, or a sent
# message is repeated on every run: fail loudly, and before anything is sent.
unwritable() { echo "ha-probe: cannot write state file $state; HA was not checked" >&2; exit 2; }
save() { { echo "$1" > "$state"; } 2>/dev/null || unwritable; }
mkdir -p "$(dirname "$state")" 2>/dev/null
{ : >> "$state"; } 2>/dev/null || unwritable # appends nothing, only proves the file is writable
fails=0; alerted=0
# State file holds two numbers: failed checks in a row, and 1 if a down alert was sent.
if [ -f "$state" ]; then read -r fails alerted < "$state" || true; fi
case $fails in ''|*[!0-9]*) fails=0;; esac
fails=$((10#$fails)) # leading zeros must not be read as octal
case $alerted in 1) ;; *) alerted=0;; esac

code=$(curl -s -o /dev/null -w '%{http_code}' --max-time "$timeout" "${HA_URL%/}/" 2>/dev/null) || code=000

if [ "$code" = 200 ]; then
  # A failed recovery message keeps the alert flag, so the next run tries again.
  if [ "$alerted" = 1 ] && ! notify "Home Assistant знову відповідає ($HA_URL)."; then
    save "0 1"; exit 0
  fi
  save "0 0"
  exit 0
fi

fails=$((fails + 1))
if [ "$fails" -ge "$fails_before_alert" ] && [ "$alerted" = 0 ]; then
  # Only a delivered alert counts: a failed send is retried on the next run.
  notify "Home Assistant не відповідає $fails перевірок поспіль ($HA_URL, код $code). Перевір віртуалку HA, NAS і Tailscale." && alerted=1
fi
save "$fails $alerted"
exit 1
