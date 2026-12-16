# Tactus

**Feel your time.** A haptic time-awareness app for presenters.

Tactus taps out the milestones of a talk as distinct vibration patterns, so the
phone can stay in a pocket or palm and the presenter's eyes stay on the room.

## The name

*Tactus* is Latin for **touch**. In Renaissance music it is also the word for the
**beat a conductor gives with the hand**: a steady, felt pulse that keeps
everyone in time without anyone reading a clock. That is the product: time
you feel, delivered as a beat.

## Design

One committed colour, used in large flat fields:

- **Cobalt** is the main colour. It fills the top of the setup screen behind
  the talk length, and the whole live screen while you are on time.
- **Red means time pressure.** The live screen turns red for the last minute
  and overtime, and urgent cues are drawn in red throughout. It goes dark
  grey when paused. You can read the state from across a stage.
- Figures are set in the wide cut of Archivo, like a departure board.
  Choices are solid tinted blocks, not outlines.
- The live screen is a clock face where one turn of the hand is the whole
  talk; every cue is a mark on the rim.
- Every setting explains itself in one short line under its name. Nothing is
  hidden behind an info icon.
- Whole pages scroll; there is no fixed header taking half the screen.

**Themes:** Settings → Colour and mode opens Appearance. Choose
System, Light or Dark, and a main colour. **Classic:** Cobalt, Forest, Teal,
Plum, Graphite. **Soft:** Rose, Mauve, Lavender, Sage, which are dusty tones on a
warm off-white paper.

**App icon:** the icon is an adaptive icon, so its shape follows your launcher
(circle, squircle, rounded square, teardrop). It includes a monochrome layer,
so with *Themed icons* on (Android 13+) it takes your wallpaper colours. In
Appearance, *App icon: Match colour* switches the home-screen icon to the
colour you chose (one launcher alias per colour). Red is never offered as a theme colour, because it always means
time pressure. The choice is saved.

## The tactile language

Every cue differs in **rhythm**, not only in strength, so they can be told apart
through fabric.

| Cue | Feels like | Means |
| --- | --- | --- |
| Go | one crisp tap | The clock started (or resumed) |
| Checkpoint | two quick taps | A checkpoint passed (halfway, or every N min) |
| Next section | short, short, long | Move on to your next section |
| Heads-up | three firm beats | A warning: N minutes left |
| Last call | one long, two short | One minute left |
| Time's up | three long buzzes | Time is over |
| Overtime | two long buzzes, repeating | While running over (every 30 s by default) |

These are the defaults. In the **Cues** tab every cue can be changed: pick one
of 13 rhythms or tap in your own, choose Light, Medium or Strong, and play it
once, twice or three times. Each change is felt as you make it, and the editor
warns when two cues would feel the same.

Cues are sent with *alarm* vibration attributes, so they come through in
silent mode and Do Not Disturb.

## Using it

The app has four tabs on a bottom bar: **Talk**, **Presets**, **Cues** and
**Settings**.

1. **First run:** a four-step guide. Feel each cue, allow what keeps the timer
   reliable (the system notification prompt, no battery limits, and optional
   Do Not Disturb access), then run a 30-second practice talk in your pocket.
2. **Set up, one step at a time:** Length and sections → During the talk
   (checkpoints, time-left warnings) → Start and finish (count-in, overtime,
   volume buttons, Do Not Disturb) → Review the cue sheet. Back and Next move
   between steps; every change is saved at once. The Talk tab shows a summary
   card per step, so one setting can be changed without walking the whole flow.
3. **Present:** press Start, pocket the phone during the count-in, lock the screen.
   A lock-screen notification shows a live countdown with a Pause/Resume button.
   Ending a session needs a press-and-hold, so a pocket brush can't stop it.
   If a permission is missing, Start says so first and offers to fix it.

**Nothing is a fixed list.** Talks run up to 10 hours (quick picks up to 2 h,
or *Other* for any hours, minutes and seconds; tap the big time to type it;
holding + or − speeds up to 5-minute steps). Every time can be set to the
second: talk and section lengths, checkpoints, warnings (e.g. 30 and 15 min
for a long session, or 30 s for a lightning talk), count-in and overtime
nudges. A warning as long as the talk or longer is shown struck through,
because it can never play.

## Features

- **Sections:** split a talk into named parts (Opening 3 min, Main points
  17 min, Close 5 min). You feel *short, short, long* when it is time to move
  on. The live screen shows the current part, and the dial has a ring of
  section arcs. With sections on, the talk length is the sum of the parts.
  Each section can have its own start vibration: Next section, Heartbeat,
  Ladder, Long hold or Silent. Tap the rhythm under a section's name to
  feel each option and pick one.
- **Presets:** save the current setup under a name and load it with one tap
  from the bookmark button. Three starters are included (Lightning talk,
  Class presentation, Conference talk) and can be deleted.
- **Volume-button control:** press either volume button twice quickly to
  pause or resume without taking the phone out. It uses a media session with a
  remote volume provider, so on most phones it also works with the screen
  locked. While a talk runs, the volume buttons control Tactus instead of the
  volume. It can be turned off in setup.
- **Do Not Disturb during talks:** optional. Tactus switches the phone to
  *Alarms only* when the talk starts (cues still come through) and puts back
  whatever was on before when it ends.
- **Reliability checks:** Settings lists notifications, battery optimisation
  and Do Not Disturb access with an Allow button for each, and re-checks when
  you come back from the system screen.

## Architecture

```
lib/
  settings.dart          Saved appearance choices (colour, light/dark)
  main.dart              App entry, routes to onboarding or setup, re-attaches to a running session
  theme.dart             Day and night palettes (paper, ink, grey, signal red) and the type scale
  cues.dart              The cue vocabulary, rhythm shapes, and the user's saved cue styles
  engine.dart            SessionConfig + cue planner, the shared talk setup, and the MethodChannel
  screens/home.dart      Bottom-bar shell, Talk overview tab, Settings tab
  screens/setup.dart     The four-step guided setup
  screens/library.dart   Cues tab, cue editor and tap-your-own recorder
  screens/presets.dart   Presets tab
  screens/               onboarding, session (live screen), appearance
  widgets/common.dart    Clock dial, cue sheet, chips, permission list, rhythm bars, hold-to-confirm
assets/fonts/            Archivo (SIL Open Font License)
android/app/src/main/kotlin/app/tactus/tactus/
  CueService.kt          Foreground service: owns the clock, fires cues, wake lock, volume keys, DND
  Patterns.kt            Default vibration waveforms (alarm usage); plays the user's own versions
  MainActivity.kt        MethodChannel "tactus/engine", permission checks and prompts
```

The timer lives in a native **foreground service**, not in Dart. Android
suspends Flutter's isolate when the screen is off, so a Dart timer would drift
or stop in a pocket. The service uses `SystemClock.elapsedRealtime`, a partial
wake lock and a chronometer notification. The Flutter UI polls it 5 times a
second and can re-attach if the app is closed mid-talk.

No third-party plugins apart from `shared_preferences`.

## Build

```bash
flutter pub get
flutter test
flutter build apk --release
# -> build/app/outputs/flutter-apk/app-release.apk
```

Download the APK from [`release/`](release/) (`Tactus-1.10.0.apk`).

**Signing:** every build is signed with one fixed key committed in the repo,
`android/app/tactus-dev.jks` (alias `tactus`, password `tactus-dev`), so a new APK
installs over the previous one whichever machine built it. It is a sideload
key: anyone with the repo can sign with it. For the Play Store, use a private
key kept outside the repo.

Builds up to 1.8.0 were signed with each build machine's own debug key. To move
from one of those to 1.9.0 or later, uninstall the old app once (settings and presets
are lost that one time); later updates install over the top.

Requires Android 7.0+ (API 24). Built with Flutter 3.50.
