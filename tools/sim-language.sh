#!/usr/bin/env bash
# Puts a booted iOS simulator in Portuguese (Brazil) and reboots it, so the app shows the texts the Maestro flows use.
# Why: the app follows the device language ("auto"), and the CI simulators are English; every string moved to t() turned a
# flow's Portuguese text into English ("Hoje" -> "Today") and broke it. Usage: tools/sim-language.sh <udid>
set -u
udid="${1:?udid}"
xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array pt-BR
xcrun simctl spawn "$udid" defaults write -g AppleLocale -string pt_BR
xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b >/dev/null
lang=$(xcrun simctl spawn "$udid" defaults read -g AppleLanguages 2>/dev/null | tr -d ' \n()"')
echo "Simulator language: ${lang:-unknown}"
# A fresh reboot answers bootstatus before it can open apps: the first `simctl launch` then hung for 90 s (lab run 49421455048).
# Open and close a system app once, with a time limit, so the next launch is the app's own and starts at once.
perl -e 'alarm shift; exec @ARGV' 120 xcrun simctl launch "$udid" com.apple.Preferences >/dev/null 2>&1 || echo "Warm-up launch slow (continuing)"
xcrun simctl terminate "$udid" com.apple.Preferences >/dev/null 2>&1 || true
case "$lang" in pt-BR*) ;; *) echo "The simulator did not take pt-BR; the flows' texts would not match."; exit 1 ;; esac
