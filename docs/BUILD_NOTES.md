# Build notes

What each TestFlight build changes, for testers. The next upload sends the top section to
TestFlight's "What to Test", with "What to try" from the [tester guide](TESTER_GUIDE.md).
Keep it to plain text and "- " lists. The full history is in the [change log](CHANGELOG.md).

## Next build

- The main screen now starts with one question: are you using one device or two?
- With two, tap "This one stays at my seat" on one device. It shows a code. Point the other device's Camera at it.
- The two stay connected while you go from room to room. Both need this build and the same Wi-Fi.
- Could you connect them without help? If not, please tell me where you got stuck.
- Fixed: a test could freeze at the end of its countdown. It now starts, or tells you within seconds why it can't.
- Stop works even while the phone is getting its microphone ready.
- Please try one test during a phone or voice call. It may refuse to start, but it shouldn't freeze. If you see a message, please send it to me.

## 1.0 (30), December 29, 2026

- New: run the test from a second iPhone or iPad, and leave the first one at your seat.
- On the device at your seat, open a spot to measure and tap "Start it from another device". Point the other device's Camera at the code.
- Both need this build and the same Wi-Fi. iOS asks once whether the app may use your local network: please allow it.
- If the two lose each other during a test, the sound stops by itself within about 5 seconds.

## 1.0 (18), December 24, 2026

- Fixed: the test could stop with "Something interrupted the test" though the hiss played through.
- If the sound changed while the hiss played, you now get a result marked "Less certain", with the reason.
- A spot's page shows how much the sound changed, in dB. If you see "Less certain", please send me that line.

## 1.0 (12), December 24, 2026

The first test build. It needs iOS or iPadOS 18 or later.
- Find the best spot in a room for one speaker: play a soft hiss from each spot and let the phone listen from your seat.
- Six spots to start with, or three for a quick answer. Add, remove and name them as you like.
- Pick the sound you like: bass heavy, balanced or voices.
- It suggests places between your spots, and other ways to turn the speaker.
- Comfortable mode is on from the start: quieter, with a slow fade and 30 seconds to leave the room.
- A USB microphone and its calibration file work too.
- The OpenDyslexic font is a switch on the first screen.
