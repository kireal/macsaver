# MacSaver · Nocturne for macOS

[![macOS build](https://github.com/kireal/macsaver/actions/workflows/macos.yml/badge.svg?branch=main)](https://github.com/kireal/macsaver/actions/workflows/macos.yml)

Ten live, generative screensavers for **Apple silicon Macs running macOS 13 or later**. MacSaver brings [WinSaver](https://github.com/kireal/winsaver) to the Mac with the original Rust scenes, a Metal renderer and a SwiftUI gallery. The standalone app and the native screen saver run offline with no video loops, audio or background service.

**[Download MacSaver for Apple silicon](https://github.com/kireal/macsaver/releases/latest/download/MacSaver-apple-silicon.zip)** · [Watch all ten scenes in 40 seconds](https://github.com/kireal/macsaver/releases/latest/download/MacSaver-preview.mp4) · [Releases and checksums](https://github.com/kireal/macsaver/releases/latest)

## Install with Homebrew

```sh
brew install --cask kireal/tap/macsaver
open -a MacSaver
```

The [Homebrew cask](https://github.com/kireal/homebrew-tap/blob/main/Casks/macsaver.rb) verifies the ZIP and installs both the gallery in `/Applications` and the screen saver in `~/Library/Screen Savers` by default. For automatic playback, select **MacSaver** under **Other** in System Settings → Screen Saver.

<details>
<summary>Switch from a manual install, upgrade or uninstall</summary>

If you already have identical copies from this release, quit MacSaver and let Homebrew adopt them. For an app in `~/Applications`, run the following command. Omit `--appdir="$HOME/Applications"` if the app is in `/Applications`.

```sh
brew install --cask --adopt --appdir="$HOME/Applications" kireal/tap/macsaver
```

If your copies differ, move them aside first. To update both bundles, quit the gallery and run these commands.

```sh
brew update
brew upgrade --cask kireal/tap/macsaver
```

To remove both bundles, choose another screen saver, quit the app and run `brew uninstall --cask kireal/tap/macsaver`. Your playback preferences remain in place.

</details>

![Four live scenes from the Metal renderer showing Medusa, Silk, Umbra and Trefoil](docs/preview.gif)

## Play now

1. Open **MacSaver.app**. If you downloaded the ZIP, extract it first and move the app to Applications.
2. Pick a thumbnail and press **Return** to play on all connected displays. Move the pointer, click or press a key to return.
3. Choose **Selected only** to stay with one scene, or **Shuffle all** for a complete rotation without adjacent repeats. Click **Save settings** to keep changes.

Use **←** and **→** to browse, **Space** to pause the gallery, **⌘F** for full screen and **⌘S** to save. The gallery shows one scene continuously, so you can tune its look before starting a rotation.

![MacSaver gallery showing Medusa, the ten scene thumbnails, playback controls and brightness settings](docs/gallery.png)

## Use as the macOS screen saver

Homebrew installs the screen saver automatically. If you downloaded the ZIP instead, choose **Set up screen saver…** in the gallery or open **MacSaver.saver** from the ZIP and confirm installation for your account.

Select **MacSaver** under **Other** in System Settings → Screen Saver. Check **Options** there to confirm the preferences used by the system host. You can quit the gallery.

The standalone preview does not lock the Mac. Screen saver start time, sleep and password requirements remain under macOS control. To remove a manual installation, choose a different saver, quit the app and remove `~/Library/Screen Savers/MacSaver.saver` and the app.

The release is **ad hoc signed** and has no Apple notarization. If macOS blocks the download, you can [build it locally](#build-from-source). Check the ZIP against the SHA-256 value in the release before opening.

## Playback

| Control | Default | Range |
| --- | --- | --- |
| Scene duration in shuffle | 1 minute | 30 seconds, 1, 2 or 5 minutes |
| Brightness | 68% | 10–85% of SDR color values |
| Motion speed | 1× | 0.50–1.50× |
| Frame cap | 30 FPS | 15, 24, 30 or 60 FPS |
| Fade to black | 10 minutes | 5, 10, 20 minutes or never |

The full-screen timer starts once per session. Animation fades over the last four seconds, then rendering stops on black. The brightness slider only scales the rendered colors. Keep display sleep and your panel’s own OLED care enabled. A screen saver cannot guarantee protection against burn-in.

| Scene | Motion |
| --- | --- |
| Silk | Blue and violet threads form a rippling sheet. |
| Umbra | A luminous disk bends around a dark center. |
| Medusa | A jellyfish pulses through drifting motes of light. |
| Trefoil | Copper strands braid around a rotating knot. |
| Voyage | Stars stream out from a wandering vanishing point. |
| Bloom | A golden spiral folds into a flower. |
| Dunes | Turquoise contours rise and fall in waves. |
| Prism | Nested frames twist through space. |
| Fireflies | Three swarms leave trails of glowing particles. |
| Echo | Pendulum curves weave an evolving figure. |

## Build from source

Use a native Apple silicon shell, the Xcode Command Line Tools and stable Rust 1.88 or newer with rustfmt and Clippy. There are no third-party Cargo dependencies.

```sh
./build.sh --check
./scripts/smoke.sh
open dist/MacSaver.app
```

The build produces both `dist/MacSaver.app` and `dist/MacSaver.saver`. Run `./scripts/package.sh` to create and verify the ZIP. The smoke test needs a logged-in Mac with Metal. [Verification notes](docs/Verification.md) include measurements and the commands for reproducing them.

The [scene generator](src/scenes), [geometry](src/canvas.rs) and [playback scheduler](src/playback.rs) come from [WinSaver at 287c9f2](https://github.com/kireal/winsaver/tree/287c9f2213bcaf04b8a95e7f078ff588cf2f856f). A [small C interface](native/Shared/Engine.h) connects the Rust library to both Swift hosts. [Metal](native/Shared/Strokes.metal) draws round-ended strokes in a single instanced batch per surface, with per-channel maximum blending. Each full-screen window gets its own seed.

Released under the [MIT License](LICENSE).
