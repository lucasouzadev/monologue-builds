#!/usr/bin/env bash
# Takes the lab screenshots on a booted iOS simulator: ONE build, every requested screen, light and dark.
#   tools/lab-shots.sh <udid> <app-path> <out-dir> <fixture>...
# Each screen starts from a fresh install (uninstall + install) and is opened with the launch argument `-labStart <fixture>`.
# Deliberately NOT `set -e`: a simctl call that fails (e.g. `terminate` of an app that is not running, exit 3) must never end the
# run. That was the old lab-simulator.yml bug: GitHub runs steps with `bash -e`, so its tolerant helper never got the chance.
# Each call has a time limit; a screen counts only if its PNG exists and is not blank. Output is content-free (names, sizes).
set -u
UDID="$1"; APP="$2"; OUT="$3"; shift 3
BUNDLE=app.monologue.mobile
WAIT="${LAB_WAIT:-14}"
mkdir -p "$OUT"

# Run with a time limit; print a content-free note on failure; never fail.
try() { local t="$1"; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@" >/dev/null 2>&1; local rc=$?; [ "$rc" -eq 0 ] || echo "LAB note: '$2 $3' exit $rc"; return "$rc"; }

ok=0; bad=0
for FIXTURE in "$@"; do
  printf '%s' "$FIXTURE" | grep -Eq '^[a-z0-9][a-z0-9-]{0,63}$' || { echo "LAB skip: bad fixture id"; bad=$((bad+1)); continue; }
  try 60 xcrun simctl uninstall "$UDID" "$BUNDLE" || true
  if ! try 180 xcrun simctl install "$UDID" "$APP"; then echo "LAB FAIL $FIXTURE: install"; bad=$((bad+2)); continue; fi
  for APPEARANCE in light dark; do
    shot="$OUT/lab-$FIXTURE-$APPEARANCE.png"
    try 60 xcrun simctl ui "$UDID" appearance "$APPEARANCE" || true
    try 30 xcrun simctl terminate "$UDID" "$BUNDLE" || true   # exit 3 when nothing runs: expected, ignored
    if ! try 90 xcrun simctl launch "$UDID" "$BUNDLE" -labStart "$FIXTURE"; then
      sleep 5; try 90 xcrun simctl launch "$UDID" "$BUNDLE" -labStart "$FIXTURE" || { echo "LAB FAIL $FIXTURE/$APPEARANCE: launch"; bad=$((bad+1)); continue; }
    fi
    sleep "$WAIT"   # cold start, the redirect or the diary start (up to 4.5 s), and the entry motion
    for attempt in 1 2 3; do
      try 60 xcrun simctl io "$UDID" screenshot "$shot" && break
      sleep 3
    done
    size=$(stat -f%z "$shot" 2>/dev/null || stat -c%s "$shot" 2>/dev/null || echo 0)
    # A blank (one-colour) full-screen PNG compresses to a few KB; any real screen is far larger.
    if [ "$size" -gt 20000 ]; then ok=$((ok+1)); echo "LAB OK   $FIXTURE/$APPEARANCE: $size bytes"
    else bad=$((bad+1)); echo "LAB FAIL $FIXTURE/$APPEARANCE: missing or blank ($size bytes)"; fi
  done
done
echo "LAB summary: $ok screens OK, $bad failed"
{ echo "LAB_OK=$ok"; echo "LAB_BAD=$bad"; } > "$OUT/../lab-result.env"
[ "$ok" -gt 0 ] && [ "$bad" -eq 0 ]
