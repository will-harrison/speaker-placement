# Speaker Placement

Finds the best spot in a room for one portable speaker, by listening from your seat.

You leave the phone where you sit. The speaker plays a soft hiss from one spot, then
another. The app scores each spot for bass, mids and highs, says which is best, and suggests
places in between. See [SPEC.md](SPEC.md) for every rule, and [docs](docs/README.md) for the
tester guide, the sound guide, build notes, change log and decision log.

It plays sound out loud. [What you'll hear](docs/SOUND_GUIDE.md) explains it first.

| | |
|---|---|
| App | `ios/`: Swift, SwiftUI, iPhone and iPad, iOS 18+ |
| Measuring and scoring | `ios/Packages/PlacementCore`: plain Swift, tested on Linux in simulated rooms, ready for other platforms |
| Two devices | `ios/Packages/PlacementLink`: the encrypted connection between them, tested on a Mac |
| Build | GitHub Actions, no Mac needed |
| Install | TestFlight |

There are no environment variables, and the app stores no secrets. Its only network code connects two
devices over the local Wi-Fi.

## Getting it on your iPhone or iPad

Every merge to `main` that touches `ios/` uploads a build to TestFlight. Until the steps
below are done, the upload is skipped with a note.

1. **Register the bundle ID**: developer.apple.com → Account → Certificates, IDs & Profiles →
   Identifiers → + → App IDs → App, explicit bundle ID `com.willharrison.speakerplacement`,
   description "Speaker Placement". No extra capabilities.
2. **Create the app record**: appstoreconnect.apple.com → Apps → + → New App → iOS, name
   "Speaker Placement (personal)", that bundle ID, SKU `speakerplacement`, access Full. Apple's
   API can't do this one.
3. **Repo secrets**: this repo → Settings → Secrets and variables → Actions, one each:
   `ASC_KEY_ID`, `ASC_ISSUER_ID`, `APPLE_TEAM_ID` and `ASC_KEY_P8`, the whole text of the
   `.p8` file. An App Store Connect team key with the Admin role works for every app of the
   team, so one made for another app does too.
4. **Run it**: merge to `main`, or Actions → iOS → Run workflow.
5. **Add testers**: App Store Connect → the app → TestFlight → Internal Testing → + → new
   group, with automatic distribution on.

Automatic signing needs at least one registered device on the team.

## Known limits

- Whether the winner really sounds best, and whether the same spot scores the same twice, can
  only be tested with a real speaker in a real room. Those are H7 to H9 and H13 in the spec.
- The app can't know how loud the room gets.
- AirPlay speakers aren't supported.
