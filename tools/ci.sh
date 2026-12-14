#!/usr/bin/env bash
# Helper for the manual workflows of lucasouzadev/monologue-builds. Uses only the GitHub REST API through `gh api`
# (GraphQL is blocked in Claude Code cloud sessions, so `gh workflow run` does NOT work there).
#
#   tools/ci.sh ota [android|ios|all] [source_ref] [message]   publish a JS/asset-only OTA to channel "development"
#   tools/ci.sh stage [source_ref] [message]                    STAGING OTA (channel preview) — validate here BEFORE publishing to development
#   tools/ci.sh e2e-android [build_run_id]                      Maestro on an Android emulator (APK from a build.yml run)
#   tools/ci.sh lab-to-chat <lab_run_id> [private_clone]           Copies that run's lab screens to a private branch (1 day) and downloads them for the chat
#   tools/ci.sh e2e-compasso [source_ref]                       Maestro E2E of the CURRENT app (Compasso) on an iOS simulator (compiles a SIMULATOR build)
#   tools/ci.sh lab [source_ref] [fixture|all]                  lab screenshots on an iOS simulator (one SIMULATOR build, every screen; plaintext, 1 day)
#   tools/ci.sh lab-shots <run_id> [dir]                        download the lab screenshots of a run (plaintext lab exception only)
#   tools/ci.sh status [workflow-file]                          last 5 runs
#   tools/ci.sh wait <run_id>                                   block until the run completes, print conclusion
#   tools/ci.sh results <run_id>                                print every "RESULT <flow>: PASS|FAIL" line of the run
# Visual evidence is encrypted. See SECURE_QA_ARTIFACTS.md.
# Signed native builds require an explicit owner request.
set -euo pipefail

REPO="${BUILDS_REPO:-lucasouzadev/monologue-builds}"
BRANCH_DEFAULT="${SOURCE_REF:-main}"
BASELINE="${NATIVE_BASELINE:-08}"
APK_BUILD_RUN="${APK_BUILD_RUN:-37700302745}" # build.yml run whose APK the Android E2E installs (baseline 08: camera + scanner; OTA warm-up on top)

dispatch() { # workflow-file key=value...
  local wf="$1"; shift
  local args=(-f "ref=${CI_WORKFLOW_REF:-main}")
  for kv in "$@"; do args+=(-f "inputs[${kv%%=*}]=${kv#*=}"); done
  gh api -X POST "repos/$REPO/actions/workflows/$wf/dispatches" "${args[@]}"
  sleep 20
  gh api "repos/$REPO/actions/workflows/$wf/runs?per_page=1" --jq '.workflow_runs[0]|"run \(.id) \(.status) \(.html_url)"'
}

last_run_id() { gh api "repos/$REPO/actions/workflows/$1/runs?per_page=1" --jq '.workflow_runs[0].id'; }

wait_run() {
  until [ "$(gh api "repos/$REPO/actions/runs/$1" --jq .status)" = completed ]; do sleep 15; done
  gh api "repos/$REPO/actions/runs/$1" --jq .conclusion
}

results() {
  local job; job=$(gh api "repos/$REPO/actions/runs/$1/jobs" --jq '.jobs[0].id')
  gh api "repos/$REPO/actions/jobs/$job/logs" | grep -aE "RESULT |FATAL|AndroidRuntime" | cut -c30-140
}

cmd="${1:-}"; shift || true
case "$cmd" in
  ota)
    dispatch ota.yml "platform=${1:-android}" "channel=${OTA_CHANNEL:-development}" "source_ref=${2:-$BRANCH_DEFAULT}" \
      "native_baseline=$BASELINE" "message=${3:-OTA}" ;;
  stage)   # MANDATORY step 1 of every round: publish the JS to the STAGING stream (channel preview). Never touches the owner's devices.
    # An OTA only reaches binaries of its own runtime (native baseline). The iOS simulator binary is compiled per run with $BASELINE, but the Android emulator installs an APK from a
    # past build.yml run (APK_BUILD_RUN, baseline $ANDROID_EMULATOR_BASELINE): without its own OTA it silently keeps running OLD JS and every Android E2E result is stale (found 2026-10-23).
    OTA_CHANNEL=preview dispatch ota.yml "platform=all" "channel=preview" "source_ref=${1:-$BRANCH_DEFAULT}" "native_baseline=$BASELINE" "message=${2:-staging}"
    if [ "${ANDROID_EMULATOR_BASELINE:-23}" != "$BASELINE" ]; then
      OTA_CHANNEL=preview dispatch ota.yml "platform=android" "channel=preview" "source_ref=${1:-$BRANCH_DEFAULT}" "native_baseline=${ANDROID_EMULATOR_BASELINE:-23}" "message=${2:-staging} (android emulator runtime)"
    fi ;;
  e2e-android)
    dispatch e2e-android.yml "build_run_id=${1:-${STAGING_APK_BUILD_RUN:-$APK_BUILD_RUN}}" "only=${E2E_ONLY:-}" ;;
  e2e-compasso)
    dispatch e2e-compasso.yml "authorize_native_build=true" "source_ref=${1:-$BRANCH_DEFAULT}" "channel=${E2E_CHANNEL:-development}" "only=${E2E_ONLY:-}" ;;
  lab)
    dispatch lab-simulator.yml "authorize_native_build=true" "source_ref=${1:-$BRANCH_DEFAULT}" "fixture=${2:-all}" ;;
  lab-shots)
    run="${1:?run id}"; dir="${2:-lab-shots-$run}"; mkdir -p "$dir"
    art=$(gh api "repos/$REPO/actions/runs/$run/artifacts" --jq '.artifacts[] | select(.name | startswith("monologue-lab-screens-")) | .id' | head -1)
    test -n "$art" || { echo "no lab screens artifact on run $run (expired after 1 day?)" >&2; exit 1; }
    gh api "repos/$REPO/actions/artifacts/$art/zip" > "$dir/screens.zip" && (cd "$dir" && unzip -oq screens.zip && rm screens.zip)
    ls "$dir" ;;
  lab-to-chat)
    # The agents' network cannot download Actions artifacts. A push of qa-shots/<run> to the PRIVATE app repo starts its
    # qa-shots-relay.yml, which copies only lab-*.png of that lab-simulator run there for one day; the API can read them.
    run="${1:?lab run id}"; src="${2:-../monologue}"; dir="lab-shots-$run"; app=lucasouzadev/monologue
    git -C "$src" fetch -q origin main && git -C "$src" push -q --force origin "origin/main:refs/heads/qa-shots/$run"
    for _ in $(seq 1 30); do
      sleep 10
      names=$(gh api "repos/$app/contents/shots?ref=qa-shots/$run" --jq '.[].name' 2>/dev/null) && [ -n "$names" ] && break
    done
    test -n "${names:-}" || { echo "relay did not finish; see the Actions tab of $app" >&2; exit 1; }
    mkdir -p "$dir"
    for n in $names; do gh api -H 'Accept: application/vnd.github.raw' "repos/$app/contents/shots/$n?ref=qa-shots/$run" > "$dir/$n"; done
    ls "$dir" ;;
  e2e-ios|e2e-ios-cached)
    echo "Retired legacy iOS suite. Use tools/ci.sh e2e-compasso for a new simulator build." >&2
    exit 2 ;;
  status)
    gh api "repos/$REPO/actions/${1:+workflows/$1/}runs?per_page=5" --jq '.workflow_runs[]|[.id,.name,.status,.conclusion,.created_at]|@tsv' ;;
  wait) wait_run "${1:?run id}" ;;
  results) results "${1:?run id}" ;;
  shots)
    echo "Use the encrypted run artifact. See SECURE_QA_ARTIFACTS.md." >&2
    exit 2 ;;
  *) sed -n 2,16p "$0"; exit 1 ;;
esac
