# Backseat

Turn-by-turn navigation where the voice is a character: Harley Grandpa, Santa,
and more. Google's Navigation SDK does the routing with its own voice muted;
the app plays recorded character clips in its place.

## How the voice works

1. The Navigation SDK sends a turn-by-turn feed (`setNavInfoListener`).
2. `lib/voice/guidance_planner.dart` decides what to say and when:
   one far line ("In 1 mile, …"), one soon line ("In 500 feet, …"), and the
   turn itself. Distances are said only when they are true.
3. `lib/voice/voice_player.dart` plays the clips from the chosen pack and ducks
   the driver's music. A missing clip falls back to the phone's own voice.

Every pack has the same 196 clips (`lib/voice/clip_keys.dart`). Street names
are not spoken; they are shown on screen.

## Voice packs

A pack is a zip of `<clip_key>.wav` or `.mp3` files, for example the folder the
splitter scripts make (`split_santa_pack.py` → `santa/`). Packs are hosted at
`<PACKS_BASE_URL>/<pack_id>.zip` and download with one tap under **Voice packs**.
The Standard voice needs no pack.

Who can use what (`Persona.access`):

| Access | Voices | How |
|---|---|---|
| free | Standard, Harley Grandpa | everyone |
| pro | every other regular voice | Backseat Pro, US$2.99/month (RevenueCat entitlement `pro`) |
| limited | seasonal packs (Santa) | US$0.99 each, one-time, not included in Pro |

Build-time settings (`--dart-define`): `PACKS_BASE_URL`, `RC_IOS_KEY`,
`RC_ANDROID_KEY`. A build without a RevenueCat key unlocks every voice
(test builds). Prices on screen always come from the store.

## Build

GitHub Actions builds a debug APK on every push (**Actions → Android build →
Artifacts**). Install it on an Android phone to test.

The Maps key is never committed. Add it as a repository secret named
`MAPS_API_KEY` (Settings → Secrets and variables → Actions). The key needs the
**Navigation SDK** enabled in Google Cloud, and should be restricted to the
Android app `app.backseat.nav`.

Local build, if you have Flutter:

```
flutter pub get
flutter test
flutter build apk --debug --dart-define=MAPS_API_KEY=your_key
```

## Testing without driving

On the map, press and hold where you want to go, turn on
**Simulate the drive**, and tap **Go**. The phone drives the route by itself
and the voice plays as if you were moving.

## Known gaps

- **Vehicle icon.** The Flutter plugin has no API to replace the navigation
  arrow. The beta toggle draws the character's vehicle as a marker that follows
  the car; Google's arrow still shows underneath. A real replacement needs a
  small native Android/iOS extension.
- **iOS.** Not set up yet (needs Codemagic and an Apple developer account). The
  reroute event is Android-only in the plugin, so iOS will not say the reroute
  lines until that is handled another way.
- **Unused clips.** Traffic and faster-route lines (`faster_route_found`,
  `slowdown_still_fastest`, `crash_ahead`, …) are recorded but the SDK feed has
  no matching events yet.
- **Search.** Destinations are picked by long-pressing the map. Address search
  (Places API) comes next and has its own cost.
- **Fonts** load from Google Fonts at runtime; bundle them before release.
