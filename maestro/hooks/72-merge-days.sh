#!/usr/bin/env bash
# Puts a synthetic diary with three days that have content (10/11, 15/11 and today), with empty days between them, so "Mesclar" has
# days to step through. Runs right before flow 72-merge-days, with the app closed.
set -eu
sim="${SIM_UDID:-booted}"
app=app.monologue.mobile
xcrun simctl terminate "$sim" "$app" >/dev/null 2>&1 || true
data="$(xcrun simctl get_app_container "$sim" "$app" data)"
entries="$data/Documents/compasso-entries"
rm -rf "${data:?}/Documents/compasso-entries"
put() {
  mkdir -p "$entries/$1"
  cat > "$entries/$1/entry.json"
}
put 1794322800000-qadez <<'JSON'
{"id":"1794322800000-qadez","text":"regar as plantas","createdAt":"2026-11-10T15:00:00.000Z"}
JSON
put 1794754800000-qaquinze <<'JSON'
{"id":"1794754800000-qaquinze","text":"pagar o aluguel","createdAt":"2026-11-15T15:00:00.000Z"}
JSON
now="$(date -u +%s)000"
put "$now-qahoje" <<JSON
{"id":"$now-qahoje","text":"comprar leite","createdAt":"$(date -u +%Y-%m-%dT%H:%M:%S.000Z)"}
JSON
