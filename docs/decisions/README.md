# Decision log

What was decided for Speaker Placement and why, newest first. The [change log](../CHANGELOG.md)
points here by number. A new decision takes the next number and goes at the top. When one
replaces another, the old entry stays and says so. A decision that needs more room gets its
own `NNNN-title.md` in this folder, linked from its entry.

This repo is public. Leave out names, contact details, device, team and key IDs, server
names, quotes from chats and open security problems.

### D14
**One device or two is the first choice on the main screen** · 2027-01-01

With two, each device says whether it stays at the seat or starts the test. The connection now
belongs to the app, not to the measuring screen, and ends when one device is picked again.
- **Why:** the button was at the bottom of the measuring screen, and nobody found it. The device that
  starts the test had nothing in the app that said how to join.
- **What it changes for safety:** a connected device stays connected between rooms. It still can't
  start a sound unless a spot's measuring screen is open at the seat, and the countdown still comes first.
- **Turned down:** a question on every launch, which is one more step for everyone with one device.
  Scanning the code inside the app, which needs permission to use the camera. The Camera app does it without.

### D13
**The app never waits for the phone's sound system without a limit** · 2027-01-01

A sound check froze on the last second of its countdown. Turning on the microphone and speaker ran
on the same thread as the screen, with no time limit. Now it runs on its own, each step has 5
seconds, and Stop doesn't wait for it.
- **Why:** which call got stuck, and why, isn't proven. A call in another app may have held the
  microphone. A limit on every step covers the causes nobody has thought of, and the message
  names the step, so the next report says which one it was.
- **What could go wrong, and what stops it:** a stuck start that gets through after Stop could
  play by surprise. So a stopped test can't start anything, and a start that was already under way
  is stopped the moment it gets through.
- **Turned down:** one limit around the whole test. Stop would still have been frozen.

### D12
**A second device is a remote control, joined by a code on the seat's screen** · 2026-12-25

The seat sends its screen as words and the other device sends button presses, over the local
Wi-Fi. This is the app's first network code.
- **Why:** everything that measures stays on one device, so results are the same with or without
  the other one, and the speaker stays connected while the other device is carried around.
- **What could go wrong, and what stops it:**
  - *A stranger on the Wi-Fi starts a sound or reads the screen:* both ends must hold a random
    256-bit key, which is only in the code. It's never typed, saved or used twice.
  - *The link is lost while a sound plays:* the seat stops a test the other device started after
    4 seconds without a word.
  - *Someone sends rubbish or floods it:* only six commands exist, each is checked against what is
    on screen, messages have a size limit, and few connections can wait at once.
  - *A made-up link opens the app:* it can only make this device show another one's words. It can't
    play or listen.
  - *The Wi-Fi shows who has the app:* the name it uses there is random and new each time.
- **Post-quantum:** AES-256 with a shared key and no key exchange, so there is nothing for a quantum
  computer to break. Apple supports shared keys only up to TLS 1.2, so there is no forward secrecy.
  The key is thrown away with the screen, and what it protects is names and scores.
- **Turned down:** the other device playing the sound, which splits the test over two devices.
  Multipeer Connectivity, which Apple has deprecated. A server. Apple's peer-to-peer Wi-Fi, which
  shares the radio with Bluetooth.

### D11
**A result that wobbled is given and marked, not refused** · 2026-12-24

The three repeats are compared after taking out the change in overall loudness, for the bass,
mids and highs apart. A half decibel or more marks the result "Less certain".
- **Why:** the first real test was refused every time, though the hiss played through and the
  speaker was loud enough. In simulated rooms ordinary noise never causes that, but a speaker
  getting 1 dB quieter per repeat always does, and that doesn't change the score. What that
  speaker did isn't known yet, so a spot's page now shows the changes in numbers.
- **Turned down:** a higher limit, which would still average a disturbance in one part of the
  sound away. Playing the hiss again by itself, which is more sound for someone who finds it hard.

### D10
**TestFlight builds are signed at the upload, not when they're built** · 2026-12-24

Signing is still automatic, and no certificate is stored. Same as ZenAlarm's D42.
- **Why:** a signed archive makes a new development certificate on every run, and the account
  has a limit that both apps share. ZenAlarm had already reached it.
- **Turned down:** revoking old certificates, which has to be repeated every few builds.

### D9
**Little Mac time: Linux checks everything it can** · 2026-12-23

A Mac runs once a pull request is ready, not on drafts, and once per upload. An upload
doesn't run the simulator again.
- **Why:** the repo is public for now, which makes Mac builds free. Once it's private, the
  monthly allowance is about three hours, shared with other repos.
- **Turned down:** running everything on a Mac for every push, as ZenAlarm does.

### D8
**EQ is advice, off by default** · 2026-12-23

With it on, the score forgives what an EQ can fix, and the result says what to set.
- **Why:** an EQ can cut a boomy peak but can't fill a hole, so the best spot differs. An
  iPhone app can't EQ another app's music.
- **Turned down:** playing music through the app just to EQ it.

### D7
**In-between spots are guesses, and are called that** · 2026-12-23

A place part of the way is taken to sound that part of the way between.
- **Why:** it was asked for, and it needs no measuring tape.
- **What testing showed:** the first rule, which assumed the worst neighbor's unevenness,
  made one suggestion in 150 simulated rooms. The rule in use beat every measured spot in
  about 3 of 10 tries when the spots were within about 3 ft (1 m), against 1 in 4 for a
  random place. Farther apart it was no better than chance, so the app says to keep to close ones.
- **Turned down:** always suggesting the midpoint. Asking for distances.

### D6
**A score is half average, half weakest group** · 2026-12-23

Bass counts for half of the average, mids 30%, highs 20%.
- **Why:** a spot that is decent at everything should beat one that is great at one thing,
  and moving a speaker mostly changes the bass.
- **Turned down:** a plain average, which hides one bad group.

### D5
**The device's own microphone is good enough to compare spots** · 2026-12-23

A calibration file can be added for a USB microphone. Without one, bass is called an estimate.
- **Why:** the same microphone hears every spot, so most of its errors cancel out.
- **Turned down:** requiring a measurement microphone. Built-in corrections per iPhone
  model, which would mean measuring every model.

### D4
**The core has its own small Fourier transform** · 2026-12-23

- **Why:** Apple's Accelerate isn't on Linux or Android, and the core has to run on both.
  It's 40 lines and fast enough.
- **Turned down:** a package, for one function.

### D3
**Comfortable mode is the default, and nobody can miss it** · 2026-12-23

Quieter, slower and with a longer wait. Standard is one tap away, on the first screen.
- **Why:** someone who needs it shouldn't have to find it after the first sound.
- **Turned down:** asking which one first, which makes people explain themselves. Showing a
  loudness limit in decibels, which the app couldn't keep without a calibrated microphone.

### D2
**The test sound is a repeating hiss, not a rising tone** · 2026-12-23

It repeats exactly every 1.4 seconds, so any stretch of that length holds all of it.
- **Why:** nothing has to be lined up, so Bluetooth delay can't spoil it, and it's gentler to
  hear. Playing it three times also shows when a noise got in.
- **Turned down:** the rising sweep most tools use. It copes better with noise, and may come
  back as an option.

### D1
**A native iPhone and iPad app first, on a core any platform can use** · 2026-12-23

Android and computers come later. Replaces an earlier idea of one web app.
- **Why:** it was asked to be set up like ZenAlarm. Native code also gets sound with iOS's
  processing turned down, which a web page can't promise.
- **Turned down:** the web app, which would have reached every platform at once.
