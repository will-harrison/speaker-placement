# Speaker Placement rules for agents

Follow `STANDARDS.md` in this folder first; it holds the rules shared by all of these repos.
This file adds what is specific to this one. Read `README.md` and `SPEC.md` before changing
code: `SPEC.md` holds every product rule, and the hypotheses a change must not break.

## Stack and idioms

- `ios/`: Swift and SwiftUI, iOS 18+. The Xcode project is generated from `ios/project.yml`
  by XcodeGen; never commit a `.xcodeproj`.
- **`ios/Packages/PlacementCore` holds everything that measures, scores, suggests or saves.**
  It must build on Linux, so no Apple-only imports there. The app target only plays, records
  and shows.
- **No Mac here.** The core is checked on Linux, the app on GitHub Actions. A change that
  can't be checked there isn't done.
- **Fonts and colors** come from `ios/SpeakerPlacement/Theme`, never from a view. A font set
  any other way won't switch to OpenDyslexic.
- **Tests:** Swift Testing in the core, XCTest only for driving the app.

## Sound and comfort come first

- Nothing plays without a press and a countdown. No beeps, haptics or app sounds.
- Any change to the sound, its level or its fades needs a decision, and updates
  `docs/SOUND_GUIDE.md`, which the app shows as it is.
- Nothing on screen flashes, and nothing moves on its own except the countdown.
- Never set the hands-free Bluetooth option, and never let the sound fall back to the phone's
  own speaker.
- Recordings stay in memory and are never written to a file or sent. The only network code is
  `ios/Packages/PlacementLink` (D12); adding more needs a decision and a threat model.

## Commands

- Core: `swift test -c release -Xswiftc -enable-testing` in `ios/Packages/PlacementCore`.
  Without a Swift install: `docker run --rm -v "$PWD:/p" -w /p swift:6.2` and the same command.
- Connection: `swift test` in `ios/Packages/PlacementLink`. It needs a Mac, so `ios.yml` runs it.
- Format: `swift format -i -r ios`, checked with `swift format lint --strict -r ios`.
- App: `xcodegen generate` and `xcodebuild test` in `ios/` (see `ios.yml`). The pictures from
  the UI tests are in the run's `screenshots` artifact.
- Keep pull requests as drafts until they're ready. The Mac job runs only then.

## Logs

The files in `docs/` are public: no names, contact details, device, team or key IDs, server
names, chat quotes or open security problems. In the pull request that makes the change:

- **`docs/CHANGELOG.md`:** a line under Unreleased for every change to `ios/`. CI checks this.
- **`docs/BUILD_NOTES.md`:** a line in the top section, in plain words for testers. The next
  TestFlight upload sends it. CI checks this too. If testers would notice nothing, put
  `Testers: no change` on its own line in a commit message instead.
- **`docs/TESTER_GUIDE.md`:** update it whenever the change makes any of it wrong. "What to
  try" goes to testers with every build. "About the app" is also the Beta App Description in
  App Store Connect, so say in the pull request when that needs copying.
- **`docs/PRIVACY.md`:** update it whenever the change alters what the app keeps, hears or
  sends (STANDARDS.md S12). CI checks this too; if the policy stays true as it is, put
  `Privacy: no change` on its own line in a commit message.
- **`docs/decisions/README.md`:** an entry when something was chosen over something else.

If the top section of the change log or build notes has already shipped, first rename it to
its version and build number, like `1.0 (2), December 24, 2026`, and start a new one. The
build number is the number of the iOS workflow run on `main`.

## Project checks

- [ ] A change to measuring or scoring keeps every hypothesis test passing, or changes the
      hypothesis in `SPEC.md` first and says what refuted the old one.
- [ ] A new field in `Saved.swift` is optional, and `SavedTests.swift` has a sample from the last
      released version. Never edit an old sample.
- [ ] The app was driven in both fonts, and its pictures were looked at.
- [ ] Every workflow the change touches passes.
