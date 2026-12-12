<img src="docs/icon.png" width="82" height="82" align="right" alt="Always 120Hz for MacBook">

# Always 120Hz for MacBook

A small menu bar app for MacBook Pro. It animates one faint pixel to request 120 Hz on the built-in ProMotion display. Compare framebuffer updates and power draw with the animation on and off, then decide when to keep it running.

[Русский](README.ru.md) · [Install](#install) · [Power test](#power-test) · [MIT license](LICENSE)

<p>
  <img src="docs/menu-en.png" width="340" alt="Always 120Hz for MacBook menu with the update rate, power test, language and login settings">
  <img src="docs/power-en.png" width="340" alt="Sample AC test with a warning about varying readings">
</p>

**macOS controls the actual refresh rate.** Power limits, heat and some full-screen apps can prevent 120 Hz. The app cannot increase another app's rendering speed. Keeping the display active at a high rate can reduce battery life.

## Install

Use a MacBook Pro with Apple silicon, a built-in ProMotion display and macOS 14 or later. Select [ProMotion in System Settings → Displays](https://support.apple.com/en-us/102297).

### Homebrew

```sh
brew install --cask arirgas/always-120hz-for-macbook/always-120hz
open -a "Always 120Hz for MacBook"
```

This [third-party tap](https://docs.brew.sh/Taps) contains the cask and the app archive. Homebrew checks the SHA-256 and installs the signed app without compiling it.

### Download the app

[Download Always 120Hz for MacBook (Apple silicon)](https://github.com/Arirgas/homebrew-always-120hz-for-macbook/releases/download/v1.1.1/Always-120Hz-for-MacBook-1.1.1-macOS.zip). Unzip the file, move **Always 120Hz for MacBook.app** to Applications and double-click to open it. This release is signed with Developer ID and notarized by Apple. The notarization ticket is attached to the app.

<details>
<summary>Install with Homebrew from a local copy of this project</summary>

Open Terminal in the project directory and run the commands below.

```sh
./scripts/install-local.sh
open "$HOME/Applications/Always 120Hz for MacBook.app"
```

The script verifies the archive checksum, creates a local Git repository under `~/Library/Application Support/Always 120Hz for MacBook/LocalTap` and registers it as `always-120hz-local/always-120hz`. If you already have another copy of the app, disable its login item, quit and remove it before switching installation methods.

</details>

### Build from source

Install Xcode Command Line Tools with `xcode-select --install` if needed. The following commands create a separate local build with an ad hoc signature.

```sh
./build.sh
open "build/Always 120Hz for MacBook.app"
```

For launch at login, put the app in Applications first and open it from there. Before replacing a build or switching installation methods, disable **Launch at login** and quit. macOS can associate login items with a specific build. After an update, check the setting again.

## Menu controls

Click **120** in the menu bar. The number in the bar is the target. Use the top switch to pause or resume the animation, or right-click the icon for quick controls. **Language** switches immediately between System, English and Русский. The app remembers your choice.

Choose **Measure** and leave the menu open for four seconds. The app lets animations settle for one second, then counts changes in the [framebuffer update timestamp](https://developer.apple.com/documentation/appkit/nsscreen/lastdisplayupdatetimestamp) for three seconds. Compare on a still desktop. This estimates compositor activity. It cannot directly measure physical panel refresh or another app's FPS. Sampling can miss frames under load.

## Power test

1. Turn off Low Power Mode. **Unplug the Mac before starting to measure battery discharge.** On AC, the app reads whole-system load excluding battery charging.
2. Select **120 → Compare power use → Start test**. You can close the menu. Keep the display awake, brightness constant and other work steady for about 4–6 minutes.
3. Reopen **Compare power use**. The report shows average watts in each mode and the difference relative to the off setting. Repeat if the readings varied. **Clear** deletes the last saved report.

The app waits for fresh counters, then takes four intervals of at least 45 seconds in the order A, B, B, A. A is your initial setting. The app restores it after completion or cancellation. A power-source change, sleep or stalled counters interrupt the test. The [power reader](Sources/Power.swift) uses optional, undocumented IOKit counters from AppleSmartBattery. If they are unavailable, you can still use the display feature.

The example above renders one 4 min 16 s development run on AC. The Mac averaged 14.45 W with the animation off and 16.97 W with it on. The two on intervals differed by about 2 W. Other work can affect the result, so the change cannot predict a drop in battery life.

## How it works

[PixelDriver](Sources/Display.swift) animates one backing pixel at 2.5% opacity in a transparent, click-through panel near the bottom of the built-in display. [Core Animation](https://developer.apple.com/documentation/quartzcore/caanimation/preferredframeraterange) handles the 120 Hz request. [RefreshModel](Sources/RefreshModel.swift) responds to sleep, wake, display and Space changes. The app leaves external displays and system power settings alone. The app reads timestamps and power counters locally, captures no screen contents and uses no network services.

## Check the build

Run `./scripts/verify.sh` to check the cask, compare the bundled sources with the working tree and run the automated tests. For live experiments, quit the app first. Run `./test.sh --display` for six frame samples or `./test.sh --power` for a live power comparison.

## Remove

Disable **Launch at login** and quit the app. For a Homebrew installation run `brew uninstall --cask always-120hz`. For the local tap also run `brew untap always-120hz-local/always-120hz`. You can then remove the LocalTap folder described above. For a manual build, move the app to the Trash.

## Related projects

The pixel approach was [discussed in BetterDisplay](https://github.com/waydabber/BetterDisplay/issues/1267#issuecomment-1356256785). [JustInFrames](https://github.com/naes993/JustInFrames) uses Metal and [force-120hz](https://github.com/ays-dev/force-120hz) uses Electron. Always 120Hz for MacBook was developed independently with the help of OpenAI Codex.

[MIT license](LICENSE) · [Release guide](PUBLISHING.md)
