# monologue-builds

Public CI repository for the private `lucasouzadev/monologue` app: native builds, OTA updates and Maestro E2E on
GitHub-hosted runners. It contains **no app source** (the workflows check the private repo out with `SOURCE_REPO_TOKEN`).
Everything is `workflow_dispatch` (manual); nothing runs on push/PR/schedule.

| Workflow | Purpose | Needs owner permission |
| --- | --- | --- |
| `ota.yml` | JS/asset-only EAS Update to channel `development` / `preview` / `production` / `testers`, platform `all/ios/android` | No (standing authorization) |
| `build.yml` | Signed native builds (APK, IPA → TestFlight), encrypted artifacts | **Yes, every execution** |
| `e2e-android.yml` | Installs the APK of a `build.yml` run, warms the OTA, runs Maestro flows on an emulator (light + dark pass) | No (no compile) |
| `e2e-ios.yml` | **Legacy.** Maestro flows of the old chat app, replaced by Compasso on 2026-11-13; they fail on today's app (e.g. `00b-build-stamp`) | **Yes** (native build) |
| `e2e-compasso.yml` | Compiles an iOS **simulator** build of the current app (Compasso) and runs `maestro/compasso/flows` | **Yes** (native build) |
| `android-smoke.yml` | Tiny launch-and-create smoke test of the APK | No |
| `lab-simulator.yml` | Simulator build with the component lab on; opens one synthetic lab fixture and takes still screens (light, dark), no Maestro. The screens are uploaded unencrypted for 1 day (owner exception, see AGENTS.md); crash reports stay encrypted | **Yes** (simulator build, per run) |

Helper: `tools/ci.sh` (REST only; `gh workflow run` does not work in Claude Code cloud sessions).
Maestro flows: `maestro/flows/NN-*.yaml`, runner `maestro/run.sh`, Android harness `maestro/android-e2e.sh`.
Screenshots of the latest E2E are force-pushed to branches `screens-android` and `screens-ios` of this repo.

The private repo no longer keeps an agent runbook (`docs/agents/` was removed); this README and `tools/ci.sh` are the operating guide.

For tester OTA updates, choose `channel=testers` and the installed binary's `native_baseline`
(currently `16`, the workflow default). The `testers` channel uses the EAS `production`
environment; it does not publish to the `production` channel. Publishing an OTA never compiles a native binary.

## Flows 16–25 (the 2026-10-07 branch)

They run in order after 00–15 and share state through one conversation, "Novidades", created by 16 and deleted by 24 (so the older flows
and the dark pass keep their data). They need the **baseline 08** binary and an OTA published with `native_baseline=08`.

| Flow | What it covers |
| --- | --- |
| 16 | create "Novidades", three messages (one with a link), Favorite (More face) and Pin (chip) from the message menu |
| 17 | Favourites Focus (header "…" → "Favorites · N"), tap a message to land on it |
| 18 | conversation panel: Pinned / Favorites lists, Media tab with the real link, jump to the message, Activity |
| 19 | Wide search with the Favorites and Pinned chips |
| 20 | Merge two messages (one favourite): selection, reveal, combined message |
| 21 | Settings > Font: Lora, JetBrains Mono, Atkinson, Inter, Home and chat in Inter, back to the system font |
| 22 | Profile > Activity: display-only heatmap, calendar day selection |
| 23 | Spatial: "+", footer buttons, Delete balloon (dismiss, then confirm) |
| 24 | Home selection: the pill asks before deleting (back out, then confirm); deletes "Novidades" |
| 25 | composer "+" menu (Camera, Scan document), the app's camera (options, flash, flip, shutter, close), the system scanner |

Camera and scanner limits on CI: the iOS simulator and the AOSP Android emulator have no camera scene, and the Android emulator image
has no Google Play services, so the ML Kit scanner can only report a failure there; they are judged on a real device.

## `swift-check.yml` (added 2026-11-15)

Manual. Compiles the Swift packages under `native/` of the private source and runs their unit tests on the macOS runner
(`swift build` / `swift test`). It builds no app, signs nothing and uploads nothing; the only secret is the read token that
checks the private source out. Use it before asking for any signed native build.
