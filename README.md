# Headwind Bar

Headwind Bar is an unofficial macOS menu bar controller for the Wahoo KICKR HEADWIND fan. Set airflow from Off to 100%, adjust it with global shortcuts, and see the requested speed and feedback from the fan in a translucent overlay.

**Version 1.2 beta.** Requires an Apple Silicon Mac, Bluetooth, and a Wahoo KICKR HEADWIND. The build targets macOS 13 or later. Runtime testing has been on macOS 27.2.1. Headwind Bar is independent of Wahoo.

## Screenshots

| Connected fan | Searching for the fan | Speed overlay |
| :---: | :---: | :---: |
| [![Headwind Bar controls with the fan connected](docs/screenshots/headwind-connected.jpg)](https://github.com/martina3visiol/headwind-bar/releases/download/v1.2.0-beta/headwind-connected.png) | [![Headwind Bar searching for the fan on the first attempt](docs/screenshots/headwind-searching.jpg)](https://github.com/martina3visiol/headwind-bar/releases/download/v1.2.0-beta/headwind-searching.png) | [![Headwind Bar overlay showing the fan confirmed at 40 percent](docs/screenshots/headwind-speed-toast.jpg)](https://github.com/martina3visiol/headwind-bar/releases/download/v1.2.0-beta/headwind-speed-toast.png) |

## Install on your Mac

### Install from a DMG

Download **HeadwindBar-1.2-beta-arm64.dmg** under **Assets** on the [GitHub Releases page](https://github.com/martina3visiol/headwind-bar/releases). Open the disk image, drag **Headwind Bar.app** onto the **Applications** shortcut, and launch the app from Applications. You can eject the disk image after copying the app. The DMG contains the compiled app and requires no build tools.

### First launch and Gatekeeper

Beta builds use an ad hoc signature and have not been notarized by Apple. The signature does not identify a developer to macOS. Gatekeeper may block the first launch or show a warning that Apple cannot verify the developer or check the app for malicious software. If you trust the download and choose to proceed, follow [Apple’s instructions for opening an app you trust](https://support.apple.com/en-us/102445). The approval applies to the app. Leave your Mac’s general security settings enabled.

Downloading or building Headwind Bar does not require an Apple Developer Program membership. A future release signed with Developer ID and notarized by Apple would require the publisher to hold that membership.

### Build from source

Use this option if the release has no DMG or if you prefer to compile the app yourself.

Install Apple's Command Line Tools with `xcode-select --install` if needed. The build was tested with Swift 6.4.2 and uses only Apple frameworks.

```sh
git clone https://github.com/martina3visiol/headwind-bar.git
cd headwind-bar
bash test.sh
bash build.sh
```

Copy `build/Headwind Bar.app` to **Applications** and open it from there. Quit any existing copy before replacing it.

With either installation method, allow Bluetooth access when prompted. Click the fan icon in the menu bar to open the controls.

## Control the fan

1. Turn on the HEADWIND and click **Connect**. The app starts idle, including at login.
2. Use **Off**, the slider, or a preset. The slider applies its value when released.
3. Press **Option + comma** to decrease or **Option + period** to increase speed by 10 percentage points. The overlay appears for 1.5 seconds after the last press and keeps the current app focused.

The shortcuts use the physical comma and period key positions. Turn off **Global speed shortcuts** to release those combinations for other apps. When disconnected, the overlay reports that the fan is unavailable.

With **Reconnect during use** enabled, an active session retries up to three times. If the fan is absent, searching stops after about 52 seconds. Press **Connect** to try again. **Disconnect** leaves the fan running at its current setting. **Quit & stop fan** requests Off before closing if the fan is reachable.

Enable **Launch at login** in the panel if desired. If macOS requests approval, use **Open Login Items settings**. If the fan cannot be found, check its power and range, and close other apps that might be controlling it.

## Privacy and testing

The app stores preferences and the saved fan identifier locally. It communicates with the fan over Bluetooth and includes no analytics or network client. Global shortcuts are registered individually without a keyboard event monitor.

The test suite covers command encoding, fan feedback, shortcut increments, search limits, and window placement. Fan control and the overlay have been tried with a real HEADWIND. A full logout and login cycle, sleep and wake recovery, and the complete three-attempt timeout remain unverified on hardware.

Bluetooth protocol references include [tailwind](https://github.com/tuna-f1sh/tailwind) and [WahooHeadwindController](https://github.com/vvrnv/wahoo-headwind-controller).

See the [changelog](CHANGELOG.md) and [MIT License](LICENSE).
