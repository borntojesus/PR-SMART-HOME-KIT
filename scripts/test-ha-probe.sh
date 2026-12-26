#!/usr/bin/env bash
# Tests scripts/ha-probe.sh against a local stub server: alert after N failures,
# no duplicate alerts, one recovery message, usage errors.
set -uo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
stub_pid=
# shellcheck disable=SC2329 # called by the trap
cleanup() { [ -n "$stub_pid" ] && kill "$stub_pid" 2>/dev/null; wait 2>/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT
fail=0

# Stub HA: answers with the code written in $tmp/code (200 or 500).
cat > "$tmp/stub.py" <<'PY'
import http.server, sys, pathlib
code_file = pathlib.Path(sys.argv[1])
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(int(code_file.read_text().strip()))
        self.end_headers()
    def log_message(self, *a):
        pass
s = http.server.HTTPServer(("127.0.0.1", 0), H)
pathlib.Path(sys.argv[2]).write_text(str(s.server_port))
s.serve_forever()
PY
echo 200 > "$tmp/code"
python3 -I "$tmp/stub.py" "$tmp/code" "$tmp/port" & stub_pid=$!
for _ in $(seq 50); do [ -s "$tmp/port" ] && break; sleep 0.1; done
port=$(cat "$tmp/port")

# Notifier records every message on its own line.
# shellcheck disable=SC2016 # $1 belongs to the generated script
printf '#!/bin/sh\necho "$1" >> "%s/sent"\n' "$tmp" > "$tmp/notify"; chmod +x "$tmp/notify"
touch "$tmp/sent"

probe() { # url -> exit code of the probe
  HA_URL=$1 FAILS_BEFORE_ALERT=3 PROBE_STATE="$tmp/state" NOTIFY_CMD="$tmp/notify" PROBE_TIMEOUT=2 \
    "$root/scripts/ha-probe.sh"
}
expect() { # name, want, got
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (want $2, got $3)"; fail=1; fi
}
sent() { wc -l < "$tmp/sent" | tr -d ' '; }
up="http://127.0.0.1:$port"

probe "$up"; expect "up exits 0" 0 $?
expect "up sends nothing" 0 "$(sent)"

echo 500 > "$tmp/code"
probe "$up"; expect "500 exits 1" 1 $?
probe "$up" >/dev/null
expect "two failures send nothing" 0 "$(sent)"
probe "$up"
expect "third failure sends one alert" 1 "$(sent)"
grep -q 'не відповідає 3' "$tmp/sent"; expect "alert names the count" 0 $?
probe "$up"; probe "$up"
expect "no duplicate alerts" 1 "$(sent)"

echo 200 > "$tmp/code"
probe "$up"; expect "recovery exits 0" 0 $?
expect "recovery sends one message" 2 "$(sent)"
grep -q 'знову відповідає' "$tmp/sent"; expect "recovery text" 0 $?
probe "$up"
expect "no second recovery message" 2 "$(sent)"

# Closed port: nothing listens there once the stub is stopped.
kill "$stub_pid"; wait "$stub_pid" 2>/dev/null; stub_pid=
rm -f "$tmp/state"
probe "$up"; probe "$up"; probe "$up"
expect "connection refused counts as down" 3 "$(sent)"

# Recovery after a short blip (no alert sent) stays silent.
rm -f "$tmp/state"; : > "$tmp/sent"
echo "1 0" > "$tmp/state"
python3 -I "$tmp/stub.py" "$tmp/code" "$tmp/port2" & stub_pid=$!
for _ in $(seq 50); do [ -s "$tmp/port2" ] && break; sleep 0.1; done
probe "http://127.0.0.1:$(cat "$tmp/port2")"
expect "blip recovery sends nothing" 0 "$(sent)"

# Corrupt state is treated as a fresh start.
echo "garbage x" > "$tmp/state"
probe "http://127.0.0.1:$(cat "$tmp/port2")"; expect "corrupt state recovers" 0 $?
expect "corrupt state rewritten" "0 0" "$(cat "$tmp/state")"

# A failed alert send is retried on the next run, not lost.
# shellcheck disable=SC2016 # $1 belongs to the generated script
printf '#!/bin/sh\n[ -f "%s/notify-ok" ] || exit 1\necho "$1" >> "%s/sent"\n' "$tmp" "$tmp" > "$tmp/flaky"; chmod +x "$tmp/flaky"
flaky() { HA_URL=$1 FAILS_BEFORE_ALERT=3 PROBE_STATE="$tmp/state" NOTIFY_CMD="$tmp/flaky" PROBE_TIMEOUT=2 "$root/scripts/ha-probe.sh" 2>/dev/null; }
dead="http://127.0.0.1:$port" # first stub is stopped, nothing listens
rm -f "$tmp/state"; : > "$tmp/sent"
flaky "$dead"; flaky "$dead"; flaky "$dead"
expect "failed send leaves alert unsent" "3 0" "$(cat "$tmp/state")"
touch "$tmp/notify-ok"; flaky "$dead"
expect "failed alert retried on next run" 1 "$(sent)"
grep -q 'не відповідає 4' "$tmp/sent"; expect "retried alert names the new count" 0 $?
rm -f "$tmp/notify-ok"
flaky "http://127.0.0.1:$(cat "$tmp/port2")"
expect "failed recovery message keeps the alert flag" "0 1" "$(cat "$tmp/state")"
touch "$tmp/notify-ok"; flaky "http://127.0.0.1:$(cat "$tmp/port2")"
expect "recovery message retried" 2 "$(sent)"
expect "state clean after retried recovery" "0 0" "$(cat "$tmp/state")"

# Leading zeros in state are decimal, not octal.
echo "08 0" > "$tmp/state"; : > "$tmp/sent"
probe "$dead" 2>"$tmp/err"
expect "leading zero state counts on" "9 1" "$(cat "$tmp/state")"
grep -q 'value too great' "$tmp/err"; expect "no arithmetic error" 1 $?

# A state file that cannot be written must stop the probe loudly: otherwise every run
# reads 0 failures, the threshold is never reached and HA can stay down with no alert.
mkdir -p "$tmp/ro"; chmod 555 "$tmp/ro"; : > "$tmp/sent"
for _ in 1 2 3 4; do
  HA_URL=$dead FAILS_BEFORE_ALERT=3 PROBE_STATE="$tmp/ro/state" NOTIFY_CMD="$tmp/notify" PROBE_TIMEOUT=2 \
    "$root/scripts/ha-probe.sh" 2>"$tmp/err"; rc=$?
done
expect "unwritable state is an error exit" 2 "$rc"
grep -q 'cannot write state' "$tmp/err"; expect "unwritable state is reported" 0 $?
chmod 555 "$tmp/ro"

# A read-only state file that says an alert was sent must not send the recovery message
# on every run: the probe has to stop before it notifies anybody.
live="http://127.0.0.1:$(cat "$tmp/port2")"; echo "0 1" > "$tmp/rostate"; chmod 444 "$tmp/rostate"; : > "$tmp/sent"
for _ in 1 2 3; do
  HA_URL=$live PROBE_STATE="$tmp/rostate" NOTIFY_CMD="$tmp/notify" PROBE_TIMEOUT=2 \
    "$root/scripts/ha-probe.sh" 2>"$tmp/err"; rc=$?
done
expect "read-only state is an error exit" 2 "$rc"
expect "read-only state sends no repeated recovery" 0 "$(sent)"
grep -q 'Permission denied' "$tmp/err"; expect "no raw shell error" 1 $?
chmod 644 "$tmp/rostate"

# Threshold 1 with an unwritable state must not send a down alert on every run either.
: > "$tmp/sent"
for _ in 1 2 3; do
  HA_URL=$dead FAILS_BEFORE_ALERT=1 PROBE_STATE="$tmp/ro/state" NOTIFY_CMD="$tmp/notify" PROBE_TIMEOUT=2 \
    "$root/scripts/ha-probe.sh" 2>/dev/null
done
chmod 755 "$tmp/ro"
expect "unwritable state with threshold 1 sends no alert spam" 0 "$(sent)"

# Without curl the probe cannot tell anything about HA: no false "HA is down" alert.
mkdir -p "$tmp/bin"; for t in bash dirname mkdir; do ln -sf "$(command -v $t)" "$tmp/bin/$t"; done
rm -f "$tmp/state"; : > "$tmp/sent"
for _ in 1 2 3; do
  PATH="$tmp/bin" HA_URL=$up FAILS_BEFORE_ALERT=3 PROBE_STATE="$tmp/state" NOTIFY_CMD="$tmp/notify" PROBE_TIMEOUT=2 \
    "$tmp/bin/bash" "$root/scripts/ha-probe.sh" 2>/dev/null; rc=$?
done
expect "missing curl is a usage error" 2 "$rc"
expect "missing curl sends no down alert" 0 "$(sent)"

# Usage errors.
HA_URL='' "$root/scripts/ha-probe.sh" 2>/dev/null; expect "missing HA_URL is a usage error" 2 $?
HA_URL=x FAILS_BEFORE_ALERT=0 "$root/scripts/ha-probe.sh" 2>/dev/null; expect "zero threshold is a usage error" 2 $?
HA_URL=x FAILS_BEFORE_ALERT=abc "$root/scripts/ha-probe.sh" 2>/dev/null; expect "text threshold is a usage error" 2 $?

exit $fail
