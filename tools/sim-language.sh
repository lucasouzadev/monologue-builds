#!/usr/bin/env bash
# Puts a booted iOS simulator in Portuguese (Brazil) and reboots it, so the app shows the texts the Maestro flows use.
# Why: the app follows the device language ("auto"), and the CI simulators are English; every string moved to t() turned a
# flow's Portuguese text into English ("Hoje" -> "Today") and broke it. Usage: tools/sim-language.sh <udid>
set -u
udid="${1:?udid}"
# Each simctl call has a time limit, so a hung simulator stops the step with the call that hung (macOS has no `timeout`).
limit() { local s=$1; shift; local rc=0; perl -e 'alarm shift; exec @ARGV' "$s" "$@" || rc=$?; [ $rc -eq 142 ] && echo "simctl $3 took more than $s s; the simulator hung there"; return $rc; }
lang=$(limit 60 xcrun simctl spawn "$udid" defaults read -g AppleLanguages 2>/dev/null | tr -d ' \n()"')
case "$lang" in
  pt-BR*) echo "Simulator already in pt-BR (set before boot), no reboot needed" ;;
  *)
    limit 60 xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array pt-BR
    limit 60 xcrun simctl spawn "$udid" defaults write -g AppleLocale -string pt_BR
    limit 120 xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    limit 180 xcrun simctl boot "$udid" || exit 1
    limit 400 xcrun simctl bootstatus "$udid" -b >/dev/null || exit 1
    lang=$(limit 60 xcrun simctl spawn "$udid" defaults read -g AppleLanguages 2>/dev/null | tr -d ' \n()"')
    ;;
esac
echo "Simulator language: ${lang:-unknown}"
# A fresh reboot answers bootstatus before it can open apps: the first `simctl launch` then hung for 90 s (lab run 49421455048).
# Open and close a system app once, with a time limit, so the next launch is the app's own and starts at once.
perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$udid" com.apple.Preferences >/dev/null 2>&1 || echo "Warm-up launch slow (continuing)"
xcrun simctl terminate "$udid" com.apple.Preferences >/dev/null 2>&1 || true
case "$lang" in pt-BR*) ;; *) echo "The simulator did not take pt-BR; the flows' texts would not match."; exit 1 ;; esac
