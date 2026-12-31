#!/usr/bin/env bash
# Puts a synthetic past in the simulator's diary: a thought of two messages on 15/11 and one message alone on 16/11. Nothing else, so
# Hoje is empty and offers the link to 16/11. Runs right before flow qa49-01, with the app closed.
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
put 1794754800000-qaraiz <<'JSON'
{"id":"1794754800000-qaraiz","text":"Plano da viagem","createdAt":"2026-11-15T15:00:00.000Z"}
JSON
put 1794755400000-qaresposta <<'JSON'
{"id":"1794755400000-qaresposta","text":"reservar hotel","createdAt":"2026-11-15T15:10:00.000Z","continuationOf":"1794754800000-qaraiz","quotedText":"Plano da viagem","quotedPhoto":null}
JSON
put 1794841200000-qasolta <<'JSON'
{"id":"1794841200000-qasolta","text":"levar o passaporte","createdAt":"2026-11-16T15:00:00.000Z"}
JSON
