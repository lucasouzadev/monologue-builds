#!/usr/bin/env bash
# Pre-check of the simulator before any long flow (seconds, not minutes). It answers one question: can a flow run here?
# Usage: tools/sim-preflight.sh <udid> [bundle_id] [app_path]. With app_path, the app is reinstalled after the launch check, so the
# flows still start from a clean install. Prints one "PREFLIGHT OK|FAIL <check>: <detail>" line per check and exits 1
# on the first failure, so a run (or an agent session) stops early with a clear reason instead of a list of broken flows.
set -uo pipefail
UDID="${1:?usage: sim-preflight.sh <udid> [bundle_id] [app_path]}"
BUNDLE="${2:-app.monologue.mobile}"
APP_PATH="${3:-}"
fail() { echo "PREFLIGHT FAIL $1: $2"; exit 1; }
ok() { echo "PREFLIGHT OK $1: $2"; }

state=$(xcrun simctl list devices -j | python3 -c "import json,sys; u=sys.argv[1]; print(next((d['state'] for v in json.load(sys.stdin)['devices'].values() for d in v if d['udid']==u), 'missing'))" "$UDID")
[ "$state" = "Booted" ] || fail simulator "state is '$state'; boot it (xcrun simctl boot + bootstatus -b) before the flows"
ok simulator "booted"

langs=$(xcrun simctl spawn "$UDID" defaults read -g AppleLanguages 2>/dev/null | tr -d ' \n')
case "$langs" in
  '("pt-BR"'*|'(pt-BR'*) ok language "pt-BR" ;;
  *) fail language "simulator language is ${langs:-unset}, the flows use Portuguese texts; run tools/sim-language.sh $UDID" ;;
esac

xcrun simctl get_app_container "$UDID" "$BUNDLE" >/dev/null 2>&1 || fail app "$BUNDLE is not installed; install the .app (xcrun simctl install) first"
ok app "installed"

# 90 s limit: a launch that never returns (seen on a cold simulator) must fail here, not hold the job for an hour.
rc=0; out=$(perl -e 'alarm shift; exec @ARGV' 90 xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE" 2>&1) || rc=$?
[ $rc -eq 142 ] && fail launch "simctl launch did not return within 90 s; the simulator is stuck opening apps"
[ $rc -eq 0 ] || fail launch "the app did not start: $(echo "$out" | tail -1 | cut -c1-160)"
pid=${out##*: }
sleep 6
if ! kill -0 "$pid" 2>/dev/null; then fail launch "the app closed within 6 s of opening (crash at start); read the crash log before running flows"; fi
xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
if [ -n "$APP_PATH" ]; then
  xcrun simctl uninstall "$UDID" "$BUNDLE" && xcrun simctl install "$UDID" "$APP_PATH" || fail app "reinstall after the launch check failed"
fi
ok launch "opened and stayed up for 6 s"

if [ -x "$HOME/.maestro/bin/maestro" ]; then
  v=$("$HOME/.maestro/bin/maestro" --version 2>/dev/null | tail -1)
  [ -n "$v" ] || fail maestro "maestro is installed but does not answer --version"
  ok maestro "$v"
fi
