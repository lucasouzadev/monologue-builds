# monologue-builds

## For reviewers

Monologue is a local-first iPhone app: what you write stays on the device, and there is no account. The source is private because the app is headed for a commercial launch; this repository shows how it is built, tested and shipped.

**What the private repository holds**
- **App:** Expo and React Native with TypeScript for the screens and logic.
- **Native:** about 80 Swift files in native modules of its own (custom screens, sheets and menus, on-device text recognition) bridged into React Native, plus home-screen widgets and a share extension.
- **Relay:** a small end-to-end encrypted relay on Cloudflare Workers and D1 that holds sealed messages it cannot read.
- **Updates:** over-the-air updates through EAS Update, kept apart from native builds.
- **Tests:** about 200 test files on the TypeScript side, plus Swift unit tests.

**What runs here**
- **Builds:** signed iOS builds for TestFlight, with encrypted artifacts.
- **E2E:** Maestro flows on the iOS simulator, in light and dark mode.
- **Swift check:** compiles and tests the Swift packages.
- **OTA:** publishes JS-only updates.

Happy to walk through the code on a call.


Public CI repository for the private `lucasouzadev/monologue` app: native builds, OTA updates and Maestro E2E on
GitHub-hosted runners. It contains **no app source** (the workflows check the private repo out with `SOURCE_REPO_TOKEN`).
Everything is `workflow_dispatch` (manual), except `quality.yml`, which also runs every 6 hours on `main`.

| Workflow | Purpose | Needs owner permission |
| --- | --- | --- |
| `ota.yml` | JS/asset-only EAS Update to channel `development` / `preview` / `production` / `testers`, platform `all/ios/android` | No (standing authorization) |
| `build.yml` | Signed native builds (APK, IPA → TestFlight), encrypted artifacts | **Yes, every execution** |
| `e2e-android.yml` | Installs the APK of a `build.yml` run, warms the OTA, runs Maestro flows on an emulator (light + dark pass) | No (no compile) |
| `e2e-ios.yml` | **Legacy.** Maestro flows of the old chat app, replaced by Compasso on 2026-11-13; they fail on today's app (e.g. `00b-build-stamp`) | **Yes** (native build) |
| `e2e-compasso.yml` | Compiles an iOS **simulator** build of the current app (Compasso) and runs `maestro/compasso/flows` | **Yes** (native build) |
| `android-smoke.yml` | Tiny launch-and-create smoke test of the APK | No |
| `quality.yml` | Typecheck, lint and tests of the private source (no native build); the log shows only counts and failing names | No |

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
