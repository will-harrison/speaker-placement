# Speaker Placement — spec

Finds the best spot in a room for **one portable speaker**, by playing a sound from it and
listening from the seat. It is about placement, not correction: the speaker moves, the
listener doesn't. The model is SonarWorks SoundID, turned around.

The first version is a native iPhone and iPad app (Swift, iOS 18+). Android and computers
follow, so everything that measures, scores and suggests lives in `PlacementCore`, a package
with no Apple-only code. It is tested on Linux.

Rules marked **(asked)** came from the owner. The rest are choices made to deliver them;
the [decision log](docs/decisions/README.md) says why.

## 1. Rooms, spots and the seat

- A room holds one seat and a list of spots to try. **(asked)** Rooms are saved.
- The microphone stays at the seat the whole time. Only the speaker moves. **(asked)**
- A new room starts with six spots, and spots can be added, removed and renamed at any
  time. **(asked)** **Quick** starts with three, for when good enough is good enough. **(asked)**
- Measuring can stop at any point. Two measured spots are enough for an answer.
- Names are the owner's words ("Bookshelf"), so results read like places.

## 2. Before any sound: the warning

- The first launch opens on a warning, before anything else can be reached. It says what
  will be heard, how loud, for how long, and that nothing plays until Start is pressed. **(asked)**
- It speaks directly to people with sensory, neurological or seizure conditions. **(asked)** It
  says plainly that no app can promise to be safe for every seizure condition, because
  triggers differ, and that their doctor is the one to ask.
- It says to take pets out of the room: they hear higher and quieter sounds than people. **(asked)**
- It says not to use headphones or earbuds. The app shows the name of whatever will play the
  sound before it plays, because iOS can't tell a speaker from earbuds.
- **What you'll hear** explains the whole sound in plain words, in the app and in
  [docs/SOUND_GUIDE.md](docs/SOUND_GUIDE.md). It is one text, used in both places. **(asked)**

## 3. Comfortable mode is the default

Sensory comfort is a first-class rule, not a setting to find. **(asked)** Everyone starts in
Comfortable mode; anyone can switch to Standard, on the warning screen or in Settings. **(asked)**

| | Comfortable | Standard |
|---|---|---|
| Test sound, below full scale | 30 dB | 20 dB |
| Fades in over | 3 s | 1 s |
| Wait before the sound (can be changed) | 30 s | 10 s |

In both modes:

- The sound is a soft, steady hiss, like rain. No beeps, chimes or rising tones, ever.
- Nothing plays without a press, and a countdown is on screen first.
- While sound plays, one tap anywhere stops it. There is always a large Stop button too.
- No flashing and no animation. The only thing that moves is the countdown, once a second,
  well under the accessibility limit of 3 flashes a second.
- Every measurement has the same steps in the same place on the screen.
- Results are text. Looking at them never plays sound.
- The app never turns the volume up. It can only ask.

## 4. The delay

- The wait before the sound can be 5, 10, 30 or 60 seconds, so there is time to walk
  away. **(asked)** The phone listens on its own, so nobody has to be in the room.
- A person in the seat changes the sound a little. The app says which is more accurate
  (sitting there) and that leaving is fine as long as it's the same for every spot.

## 5. Microphones

- The microphone can be picked: the device's own, or any connected one, such as a USB
  measurement microphone. **(asked)**
- A USB microphone's calibration file can be loaded (the text format miniDSP and Room EQ
  Wizard use: a frequency and a level per line). Its errors are then taken out.
- With the device's own microphone the bass score is marked as an estimate.
- Spots measured with different microphones aren't comparable, and the room says so.
- iOS's own processing is turned down as far as it goes (`measurement` mode).

## 6. One measurement

1. **Get ready:** which spot, which speaker, which microphone, how loud the phone is set.
2. **Wait:** the countdown.
3. **Listen:** two seconds of the quiet room, to know its background noise.
4. **Play:** the hiss, about 7 to 10 seconds including fades.
5. **Result,** or a plain reason why it didn't work and what to change.

A measurement is refused, with a reason, when: the speaker is too quiet for the room, the
microphone overloads, the recording ends early, the speaker disconnected,
or the phone's own speaker would play instead. It never falls back to the phone's speaker.

iOS can take as long as it likes to turn on the microphone and speaker, such as while a call is
using them. The app gives each step 5 seconds, then ends the test and says what to do. Stop works
all that time, and nothing plays after it.

The hiss repeats three times without a gap, and the repeats are compared. A change in overall
loudness is left out, because it never matters. If the bass, mids or highs changed by 0.5 dB or
more on average, the result is still given, marked "Less certain" with the reason, and the room
says to measure that spot again. A spot's page shows the changes in numbers.

A **sound check** plays the same hiss 10 dB quieter, before the first spot. It says whether the
volume is right, and it is also a gentle first taste of the sound. The volume stays the same
from then on.

Sound is analyzed on the device and thrown away. Only the resulting levels are saved. The
only network code is the connection to a second device (section 15).

## 7. What is measured

- The level at the seat in 25 bands, a third of an octave each, from 50 Hz to 12.5 kHz.
- Bands are read as three groups: **bass** (50 to 250 Hz), **mids** (315 Hz to 3.15 kHz) and
  **highs** (4 to 12.5 kHz).
- A band counts only if the speaker is at least 10 dB louder than the room there. Spots are
  compared only on bands that count in all of them.
- Overall loudness never matters, only the balance.

## 8. The score

- The listener picks one of three sounds, because most people know theirs at once: **(asked)**
  - **Bass heavy:** hip hop, electronic.
  - **Balanced:** classical, jazz, acoustic.
  - **Voices:** podcasts, talk.
- Each group is scored 0 to 100 on two things: how far it is from the picked sound, and how
  uneven it is inside (peaks and holes).
- The spot's score is half the weighted average and half its weakest group. A spot that is
  decent at everything beats one that is great at one thing. **(asked)**
- Bass weighs most (50%), then mids (30%), then highs (20%). Moving a speaker mostly changes
  the bass; highs depend on where it points. **(asked)**
- Changing the picked sound re-scores the same measurements. Nothing is played again.

## 9. In-between spots

- After two or more spots, the app looks for a place between them that should do better on
  everything, when one is better at bass and another at highs. **(asked)**
- It is given as a share of the way, never a distance: "40% of the way from Bookshelf toward
  Desk". With three: "then 20% of the way from there toward Window". No measuring. **(asked)**
- It is a guess, and says so. "Test it" adds the spot to the list; only a measurement can
  make it the winner.
- It holds best between spots less than about 3 ft (1 m) apart, and the app says so. In
  simulated rooms about 3 suggestions in 10 beat every spot measured so far, against 1 in 4
  for a random place in between. So it's a small edge, and only worth it because testing is quick.
- The app stays silent when no in-between spot looks better.
- When the best two are too close to call, it says two more spots would help.

## 10. Angles

- Angles are tested only at the best spot: facing the seat, turned to the side, facing the
  wall. **(asked)**
- If the first turn barely changes the highs, the app says this speaker sounds the same in
  every direction and the rest can be skipped.

## 11. EQ, as an option

- Off by default. **(asked)** With it off, placement has to do all the work, so tone counts fully.
- "I can set an EQ" changes the score: an EQ can turn a boomy group down (up to 9 dB) but can
  barely fill a hole (3 dB), so placement looks for the spot with no holes. **(asked)**
- The result then says what to set: "Turn the bass down about 4 dB."
- An iPhone app can't EQ other apps' music. EQ inside the app needs the app to play the music
  itself, so it is for later, on platforms that allow it.

## 12. Results

- A plain sentence first: "Best so far: Bookshelf, facing your seat."
- Then the score of every spot, with bass, mids and highs in words ("Bass: 4 dB too strong").
- A chart of the sound at the seat against the picked sound is there to open, never in the way.

## 13. Look and reading

- The same fonts and colors as ZenAlarm: Montserrat titles, Gabarito text, Inconsolata numbers.
- **OpenDyslexic** is a switch in Settings and on the first screen. It replaces every font in
  the app. Settings also explains how to use it elsewhere and how to go back.
- Works with Dynamic Type up to the largest size, VoiceOver, light and dark.
- Distances are given in both imperial and metric.

## 14. Updates never cost you your rooms

- One saved file. If it can't be read, it is kept beside a new one, never saved over.

## 15. A second device

One device stays at the seat and the other starts the test. **(asked)**

- **One device or two is the first choice on the main screen. (asked)** It starts at one device.
  With two, each device says which one it is: "This one stays at my seat" shows a code, and "This
  one starts the test" says how to scan it.
- **The seat** plays and listens, exactly as it does alone, so the speaker stays connected to it.
- **The other device** scans the code with its Camera, or gets the link by AirDrop, and opens in
  this app. It shows what the seat shows. It can skip the sound check, start, stop, try again and
  pick a spot, and it lists every spot with its score. The seat can stay untouched until all are measured.
- The warning still comes first on the other device, and its own font setting counts there.
- The rules for sound don't change: a countdown first, and a tap anywhere on either device stops it.
- **The one who starts a sound can always stop it.** When the seat hasn't heard from the other
  device for 4 seconds, a test that one started stops too. Locking or leaving the app counts.
- Both need the same Wi-Fi. The connection is encrypted with a random key that only the code
  holds. It lasts from room to room, until one device is picked again or the app closes, and the
  next one gets a new key. A test can only be started while a spot's measuring screen is open.
- The other device keeps nothing. Rooms and scores are saved at the seat.
- Adding, naming and turning spots, the wait and the microphone are set at the seat.

## The hypotheses

Each claim below came before its code, with the test that would prove it wrong.
"Simulated" tests run in CI. "Real" ones need a phone, a speaker and a room.

| | Claim | Proved wrong if | Alternative turned down |
|---|---|---|---|
| **H1** | A repeating hiss gives the same levels whatever the Bluetooth delay, from 0 to 1 s, with no need to line up what was played with what was heard. | Simulated: any band moves more than 0.5 dB between delays of 0, 0.15, 0.4 and 1 s, or with a speaker clock 0.02% off. | A rising sweep, lined up by matching. iOS reports Bluetooth delay, but others measured it 50 ms off and drifting, and a sweep is harsher to hear. |
| **H2** | The levels are the room's, to within 1 dB per band, with noise 15 dB below the sound. | Simulated: a known room response comes back more than 1 dB off in any counted band. | Counting every band and hoping. |
| **H3** | A disturbance is either ignored or reported, never silently scored. | Simulated: a burst in one of the three repeats, or a hum that starts partway, moves the score by more than 3 points without a warning. | Playing the whole test twice. |
| **H4** | How loud the speaker plays doesn't change the score. | Simulated: 10 dB louder moves any group score by more than 1 point. | Asking for an exact level, which needs a calibrated microphone. |
| **H5** | An uncalibrated microphone can shift the tone but not the unevenness, so it can't hide a boomy corner. | Simulated: a smooth 6 dB bass error changes which of two spots is judged more uneven. | Trusting only calibrated microphones. |
| **H6** | Between spots within about 3 ft (1 m), a suggested place beats the best spot so far more often than a random place between the best two does. | Simulated: over 1500 box-shaped rooms, it doesn't. | Always suggesting the midpoint. Two earlier rules failed this test: giving a place in between the unevenness of its worst neighbor (it almost never suggested anything), and claiming it for spots at any distance (no better than chance). |
| **H7** | iOS plays to a Bluetooth speaker in full quality while recording from its own or a USB microphone, if only `allowBluetoothA2DP` is set. | Real: the route shows a hands-free port, or the sound comes from the phone. | Setting the hands-free option too: Apple's documentation says that one then wins, in telephone quality. |
| **H8** | The app's winner sounds best to the person in the seat. | Real: in a blind comparison they prefer the worst-scored spot. | |
| **H9** | The same spot measured twice scores within 4 points. | Real: it doesn't. Then "too close to call" must widen. | |
| **H10** | A speaker that changes its own loudness or bass while the hiss plays can still be measured. | Simulated: a change of 0.8 to 1.5 dB per repeat stops the test or moves the score by 1 point, or a bass boost letting go isn't marked. Real: a test in an ordinary room is refused though the hiss played through. | Refusing when the repeats differ by 1.5 dB, as the first test build did. It refused loudness changes that don't matter, and let a hum through that moved the score by 30. |
| **H11** | A sound started from the other device never keeps playing when that device can no longer stop it. | On a Mac, over a real connection: a device that goes silent is still counted as there after 5 s. In the app: the test goes on after the other device leaves. | Letting the test finish, since it's short. Someone who finds the sound hard would then press Stop and hear it go on. |
| **H12** | Nobody else on the Wi-Fi can start a sound or see the screen. | On a Mac: a device that knows the seat's name, with another key or none, gets a screen or gets a command through, or a code still works after the seat closes. | A short code to type. It can be guessed by trying them all, unless more code guards against that. |
| **H13** | Messages over Wi-Fi don't disturb the sound over Bluetooth. | Real: the same spot, started from the seat and from the other device, scores more than 4 points apart or is marked "Less certain". | Apple's peer-to-peer Wi-Fi, which needs no network but makes the radio that Bluetooth shares switch channels. |
| **H14** | The app never waits long for the phone's own sound system: Stop always works, and a test that can't start says so by itself. | Simulated: a sound call that never returns holds up Stop, runs past its limit, or starts a sound after Stop. In the app: the countdown's last second stays on the screen. Real: a test started during a phone or voice call freezes. | Asking iOS first whether another app uses the microphone. It can't tell for every app, and the next cause would freeze the app again. |
| **H15** | Someone who has never connected two devices can do it from the main screen alone. | Real: they have to ask how, or give up. The first version failed this: its button was at the bottom of the measuring screen, and the first person to look for it didn't find it. | A question on every launch, before the main screen. It would be one more step for everyone with one device. |

## Later, not in the first version

- Rising sweep as an option, for a louder room.
- The speaker connected to the other device. Then the sound and the listening are on two devices.
- Adding and turning spots from the other device.
- EQ applied inside the app, and EQ presets for each streaming service.
- Photos of spots, haptic cues, sharing a result.
- A loudness limit in real dB. It needs a calibrated microphone; without one, any number
  the app showed would be invented.
- Report back, as in ZenAlarm, once its service takes a second app.
- Android and computer versions on the same core rules.

## Platform limits

- The app can't know how loud the room really gets. It keeps its own signal low, and the
  volume knob is the listener's.
- iOS can't say whether a Bluetooth output is a speaker or earbuds.
- A speaker's own bass boost or "outdoor" mode changes with volume. Keep it fixed.
- AirPlay is refused: its delay is about two seconds.
- Everything above about 1 kHz changes within inches (a few cm), so highs at the seat are a
  rough reading.
