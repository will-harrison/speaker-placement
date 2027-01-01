# Change log

Everything that changed in Speaker Placement, newest first, with the
[decision](decisions/README.md) behind it where there is one. The short version for users
is in [BUILD_NOTES.md](BUILD_NOTES.md).

A TestFlight build is named by its version and build number, like 1.0 (2). Dates are US Central.

## Unreleased

- One device or two is the first choice on the main screen, and each device says what to do next.
  The connection lasts from room to room. ([D14](decisions/README.md#d14))
- A test that can't get the microphone and speaker ends by itself and says what to do. Before, it
  could freeze on the last second of the countdown, and Stop could freeze with it. ([D13](decisions/README.md#d13))
- The countdown ends with "1 second left".

## 1.0 (30), December 29, 2026

- A second device can start and stop the test, while the first one stays at the seat. It joins by
  scanning a code, over the same Wi-Fi. ([#6](https://github.com/will-harrison/speaker-placement/pull/6), [D12](decisions/README.md#d12))
- The countdown and the score say what they count, and Start isn't shown until a speaker is connected.

## 1.0 (18), December 24, 2026

- A test is no longer stopped when the speaker or the room changes a little while the hiss
  plays. The result is given, and marked "Less certain" if the bass, mids or highs changed.
  ([D11](decisions/README.md#d11))
- A spot's page shows how much the sound changed while it was measured.

## 1.0 (12), December 24, 2026

- TestFlight builds are signed once, at the upload, so they don't use up Apple's certificates. ([#4](https://github.com/will-harrison/speaker-placement/pull/4), [D10](decisions/README.md#d10))
- Added a [privacy policy](PRIVACY.md), and a check that a change to what the app keeps or
  sends updates it. ([#3](https://github.com/will-harrison/speaker-placement/pull/3))
- The first version, for iPhone and iPad. ([#1](https://github.com/will-harrison/speaker-placement/pull/1), [spec](../SPEC.md))
- `PlacementCore` makes the test sound, reads the recording, scores spots and suggests places
  in between. It runs on Linux and is tested in simulated rooms. ([D2](decisions/README.md#d2), [D4](decisions/README.md#d4), [D6](decisions/README.md#d6), [D7](decisions/README.md#d7))
- A warning before any sound, Comfortable mode by default, and a sound guide. ([D3](decisions/README.md#d3))
- Saved rooms, renamable spots, three sounds to pick from, angles, and an EQ option. ([D8](decisions/README.md#d8))
- Any connected microphone, with calibration files. ([D5](decisions/README.md#d5))
- OpenDyslexic as an option from the first build.
- Checks: tests on Linux for every change, the app on a Mac once a pull request is ready,
  and an upload to TestFlight on every merge. ([D9](decisions/README.md#d9))
