# MacSaver verification

The reference system was an Apple M4 with macOS 15.8.3, Swift 6.1 and Rust 1.101.0. The display was 3840×2160 with a 1920×1080 point desktop.

## Metal output

For each resolution, the inspector rendered 150 frames of each scene at 0.731-second intervals with seed 0 and 68% brightness. It read every BGRA pixel from the Metal render target. The table gives the **lowest fraction of fully black pixels** in any sampled frame of each scene. The first sample is a live scene without an opening fade.

| Scene | 3840×2160 | 3440×1440 |
| --- | ---: | ---: |
| Silk | 82.86% | 84.01% |
| Umbra | 85.80% | 89.40% |
| Medusa | 88.54% | 91.47% |
| Trefoil | 88.75% | 91.63% |
| Voyage | 87.45% | 91.21% |
| Bloom | 87.81% | 90.93% |
| Dunes | 86.81% | 87.20% |
| Prism | 89.57% | 92.24% |
| Fireflies | 85.05% | 86.67% |
| Echo | 88.48% | 91.43% |

Across 3,000 frames, the highest RGB channel value was 173/255. No pixel was lit in all 150 samples of any scene at either resolution. Separate checks confirmed opaque black at the start of a session, at the 600-second timeout and at 7,200 seconds. These checks sample the playback clock directly. They measure digital color values and do not predict panel wear or electrical power.

## Native hosts

- Launched the gallery, selected Medusa and played it full screen at 4K. Escape returned to the same selection.
- Loaded the signed bundle in a separate AppKit process. Checked playback, preview, options, resizing and restart. Hiding the playback window without a stop callback must release the timer and Metal surface. The preview can return when shown again. Detaching either view must stop it.
- Saved and reloaded preferences under an isolated test module. Checked malformed preference recovery, portrait and landscape pixel output, shuffle cycles, timing and scene geometry.
- Extracted the distribution ZIP, compared its contents with the build, and checked the architectures and signatures of the app and both copies of the saver.

These tests used one physical display. The ultrawide and portrait tests used Metal textures. The default bundle host test does not exercise the macOS lock screen, a physical monitor disconnect or the system idle timer.

### Check dismissal on a running Mac

After the smoke test, run `target/check-saver "$PWD/dist/MacSaver.saver" --watch-dismissal`. Start and dismiss your usual system screen saver within 90 seconds. The test host listens for the real dismissal without installing MacSaver or changing settings. It holds two windowless views so only the session signals can stop playback. The System Settings preview should keep its timer.

For an installed copy, repeat several start and dismiss cycles. Check GPU activity for `legacyScreenSaver` in Activity Monitor after each return to the desktop. The host can remain open with no work to do. Close any screen saver previews before measuring.

## Reproduce

From the project root on a logged-in Mac, run the following commands.

```sh
./build.sh --check
./scripts/smoke.sh
target/inspect audit 3840 2160 150
target/inspect audit 3440 1440 150
./scripts/package.sh
```

The smoke test builds the frame inspector. Run `target/inspect thumbnails` to regenerate the system thumbnails before rebuilding, or `./scripts/snapshot.sh` to render the gallery for the README. The gallery snapshot composites its Metal frame over the SwiftUI content without capturing the desktop.

With FFmpeg and ffprobe installed, `./scripts/preview.sh` renders four seconds per scene at 1920×1080 and 30 FPS. The silent preview uses the 85% setting and short fades. The app generates its scenes live and contains no movie.
