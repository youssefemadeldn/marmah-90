# The launch screen

Both apps open on the same moment: the brand ink field with the `90` tile dead
centre, then a pitch draws on around it. The tile never moves, because the OS
launch screen and the first Flutter frame are the same composition at the same
size. This note says how that is built and how to prove it on a device.

## How the two layers line up

| Layer | What it shows | Where it lives |
| --- | --- | --- |
| Android 12+ | ink field, 104dp tile centred, no fade out | `values-v31/styles.xml`, `drawable-*/splash_icon.png` |
| Android 11 and below | ink field, 104dp tile centred | `drawable*/launch_background.xml` |
| iOS | ink field, 104pt tile centred | `Base.lproj/LaunchScreen.storyboard`, `LaunchTile.imageset`, `BrandInk.colorset` |
| Flutter | the same tile, then the pitch draws on over 1800ms | `lib/features/auth/presentation/widgets/pitch_splash.dart` |

`scripts/generate_launch_assets.py` is the single source of truth for the artwork.
It reads `assets/brand/icon.png` and writes the five Android densities and the
three iOS scales. Run it again if the mark changes:

```
python3 scripts/generate_launch_assets.py
```

The tile is 104dp on a 288dp Android canvas, so the 192dp circle Android 12 masks
cannot reach the artwork's corners: the corner sits 220.6px from the centre on a
864px canvas against a 288px mask radius, 22.5dp of headroom.

## Measuring it on a device

Record a cold start, then measure the recording frame by frame. The script needs
`ffmpeg` and `Pillow`:

```
brew install ffmpeg
python3 -m pip install --user pillow
```

### Android, connected device

Build and install a release build first. Debug builds spend much longer starting
the engine, so their timings are not the ones users see.

```
cd player_app
flutter build apk --release --split-per-abi
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Then record one cold start:

```
adb shell screenrecord --time-limit 6 --bit-rate 8000000 /sdcard/launch.mp4 &
sleep 1
adb shell am force-stop com.marmah90.player
adb shell am start -W -n com.marmah90.player/.MainActivity
sleep 6
adb pull /sdcard/launch.mp4 /tmp/launch-android.mp4
```

Measure it. The logical width is the device's dp width: `adb shell wm size` gives
the pixels and `adb shell wm density` the dpi, so a 1080px screen at 420dpi is
`1080 / (420 / 160) = 411`.

```
python3 scripts/measure_launch_frames.py /tmp/launch-android.mp4 --logical-width 411
```

For the admin app, swap the package and the activity name for `com.marmah90.admin`.

### iOS simulator

The simulator is not a timing reference, but it is the fastest way to check the
composition: same colour, same tile, same position, no seam at the handover.

```
cd player_app
flutter build ios --simulator
xcrun simctl boot "iPhone 15 Pro" 2>/dev/null || true
open -a Simulator
xcrun simctl install booted build/ios/iphonesimulator/Runner.app
xcrun simctl io booted recordVideo --codec h264 --force /tmp/launch-ios.mov &
sleep 2
xcrun simctl terminate booted com.marmah90.player 2>/dev/null || true
xcrun simctl launch booted com.marmah90.player
sleep 4
kill -INT %1
python3 scripts/measure_launch_frames.py /tmp/launch-ios.mov --logical-width 393
```

### iOS device

There is no command line capture for a physical iPhone's screen. Use QuickTime
Player: File > New Movie Recording, choose the iPhone from the dropdown next to
the record button, record, launch the app from the home screen, stop, and save as
`/tmp/launch-ios-device.mov`. Then measure it the same way, with the device's
point width (`393` for a 6.1" iPhone, `430` for a Pro Max).

### What a pass looks like

```
  mark does not jump at the handover: size changed by 0px, centre moved by 0px (tolerance 4px = 1.5dp)
  mark is centred horizontally: centre x 589 of 1178
  no flash between the layers: every frame stays on the ink field
  no doubled or dissolving mark: peak mark coverage 16931px against 16931px settled
  the sequence runs for about 1.8s: 1500ms of movement against 1640ms expected for a 1800ms sequence
  the mark is on screen before the pitch moves: mark at 0ms, pitch at 367ms
```

Any non-zero size change or centre shift at the handover means the two layers
disagree about the tile, which is the defect this work exists to remove. A frame
that leaves the ink field is a flash. More mark coverage than the settled frame is
the Android 12 cross-fade still running.

Watch the recording once as well. What the numbers cannot tell you: whether the
handover is invisible to the eye, and whether the wordmark's arrival feels late.

## Known limits

- **The mark is a bitmap.** `assets/brand/icon.png` is 512px and there is no vector
  master, so the tile is raster at five Android densities and three iOS scales.
  That is fine at 104dp; it is the ceiling for this asset, not for the design.
- **Android 12 draws the icon, not an adaptive icon.** The drawable is a plain
  bitmap on a 288dp canvas, so the system applies no mask to it. If the app later
  ships an adaptive icon, the canvas and the tile both need revisiting.
- **iOS uses a storyboard, not `UILaunchScreen`.** The project already pointed at
  `LaunchScreen.storyboard` through `UILaunchStoryboardName`, and a storyboard is
  the only way to pin the tile to an exact point size on every iOS version. An
  `UILaunchScreen` dictionary would have meant a second source of truth.
- **One frame of the pitch is drawn per Flutter frame.** On a slow device the
  sequence can drop frames; it will still finish, because the animation is driven
  by elapsed time rather than by frame count.
