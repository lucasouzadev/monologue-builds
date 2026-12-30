#!/usr/bin/env bash
# Puts ONE synthetic message of a past day in the simulator's diary (a clean install has no past). Fixed id: the flow opens it by link.
# Runs right before flow qa48-02, with the app closed. Text, tag, a ticked task, a photo and what a copy must NOT take.
set -eu
sim="${SIM_UDID:-booted}"
app=app.monologue.mobile
here="$(cd "$(dirname "$0")" && pwd)"
xcrun simctl terminate "$sim" "$app" >/dev/null 2>&1 || true
data="$(xcrun simctl get_app_container "$sim" "$app" data)"
dir="$data/Documents/compasso-entries/1794754800000-qaantiga"
mkdir -p "$dir"
cp "$here/../fixtures/fx1.png" "$dir/photo.png"
cat > "$dir/entry.json" <<'JSON'
{"id":"1794754800000-qaantiga","text":"Lista do mes passado\n- [x] leite","createdAt":"2026-11-15T15:00:00.000Z","photo":"photo.png","tags":["casa"],"reaction":"❤️","favorite":true,"mediaNotes":[{"media":"photo.png","text":"nota da foto","x":0.5,"y":0.5}]}
JSON
