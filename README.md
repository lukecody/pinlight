<div align="center">
  <img src="docs/icon.png" width="86" alt="">
  <h1>Pinlight — Philips Hue for Mac</h1>
  <p><strong>Your favourite light, one click away.</strong><br>Control Philips Hue from your Mac menu bar. Click to switch a light, room or zone. Right-click to dim it.</p>
  <p><a href="https://github.com/lukecody/pinlight/releases/latest/download/Pinlight.dmg"><img src="docs/download.svg" alt="Download Pinlight for Mac (.dmg)" width="238" height="48"></a></p>
  <p>Free preview · macOS 13+ · Apple silicon and Intel · Hue Bridge required</p>
  <p><a href="https://lukecody.com/pinlight#part-2">Try the interactive demo</a> · <a href="https://lukecody.github.io/pinlight/setup/">Setup guide</a> · <a href="#homebrew">Homebrew</a> · <a href="https://github.com/lukecody/pinlight/releases/latest">Release notes and checksum</a></p>
</div>

[![Pinlight showing a desk lamp pinned at 72% brightness and 2700 K beside the real lamp](docs/desk.jpg)](https://lukecody.github.io/pinlight/)

Pinlight is a native macOS menu bar app that talks directly to your Philips Hue Bridge over your local network. You can change the colour of a bookshelf light or dim the whole room while keeping your desk lamp one click away.

**Find Pinlight useful?** Use **☆ Star** at the top of this page to save it on GitHub. For new versions, [follow releases](https://github.com/lukecody/pinlight/releases.atom).

## How to control Philips Hue lights from a Mac

1. [Download Pinlight.dmg](https://github.com/lukecody/pinlight/releases/latest/download/Pinlight.dmg), open it and drag **Pinlight** to **Applications**. Quit any older copy before upgrading.
2. Open Pinlight and look for the bulb in the menu bar. Connect your Mac to the same network as your Hue Bridge.
3. Choose **Find bridge** and allow Local Network access if prompted. Press the button on the bridge and click **Pair** within 30 seconds.
4. Click the pin next to a light, room or zone. **Left-click** the menu bar bulb to switch it. **Right-click** or **Control-click** for brightness, white temperature and colour.

The free preview is ad hoc signed and hasn’t been notarised by Apple. macOS may block it on first launch. Read [Apple’s guidance](https://support.apple.com/en-us/102445) or [build from source](#try-it-locally).

[See setup screenshots](https://lukecody.github.io/pinlight/setup/) · [Troubleshoot a missing bridge](https://lukecody.github.io/pinlight/setup/#troubleshooting) · [Try without hardware](https://lukecody.com/pinlight#part-2)

### Homebrew

Prefer the terminal? Review the [Pinlight cask](Casks/pinlight.rb) first. The second command trusts just this cask on recent Homebrew versions. Skip that line if your version predates `brew trust`.

```sh
brew tap lukecody/pinlight https://github.com/lukecody/pinlight.git
brew trust --cask lukecody/pinlight/pinlight
brew install --cask lukecody/pinlight/pinlight
```

This installs the same preview as the disk image. Choose one installation method to avoid duplicate copies. See [upgrades and troubleshooting](https://lukecody.github.io/pinlight/setup/#homebrew).

## One click for your favourite light

The amber pin marks your shortcut. Selecting another row lets you adjust that light without moving the pin. The menu bar bulb fills in when the pinned light is on. An outline means off and a slash means unavailable. Hover over the bulb to check the name and level.

<p align="center">
  <img src="portfolio/captures/visual-light.png" width="43%" alt="Light mode with the desk lamp selected">
  <img src="portfolio/captures/visual-dark.png" width="43%" alt="Dark mode with warm white controls">
</p>

| Action | Result |
| --- | --- |
| Click the menu bar bulb | Switch the pinned light, room or zone, or open the controls if nothing is pinned |
| Select a row | Adjust that device while keeping the current shortcut |
| Click a pin | Assign or clear the shortcut |
| Click the linen lamp or the power button | Switch the selected light while keeping its last level |
| Drag across Brightness | Set the level. Drag to zero to switch off. Arrow keys fine-tune after a click |
| Drag across Temperature | Change the white temperature within the range reported by Hue |
| Choose a swatch | Apply a white temperature or colour supported by the selected light |
| Open Settings | Manage launch at login, start pairing or quit |

[Watch the 10-second demo](https://lukecody.github.io/pinlight/pinlight.mp4) · [Compare Philips Hue apps for Mac](https://lukecody.github.io/pinlight/mac-apps/)

## Compatibility and privacy

**Can I use Pinlight without a Hue Bridge?** Physical lights need a bridge. Pinlight supports one bridge at a time and cannot control Bluetooth-only bulbs directly. The [browser demo](https://lukecody.com/pinlight#part-2) and local demo mode work without hardware.

**Does it need a cloud account?** Pinlight needs no additional account or subscription. It uses Bonjour and the local Hue HTTPS API. It checks the certificate chain against the bundled Hue roots and matches the certificate to the bridge ID. The pairing key lives in macOS Keychain. Bridge addresses and the shortcut stay in local preferences. Pinlight has no analytics. You need to be on the bridge’s network to control your lights.

**Can I control a whole room?** Yes. Choose **Rooms & zones** and pin a group. Names come from the bridge. If either tab has more than four entries, scroll or search by name in the current tab. A rename keeps the pin because it follows the device ID. [Try searching 120 simulated lights](https://lukecody.com/pinlight#many-lights).

**Which Macs can run it?** One universal download supports Apple silicon and Intel Macs running macOS 13 Ventura or later. The panel uses Liquid Glass on macOS 26 and a frosted material on earlier releases.

### Troubleshooting

- **Offline bulb** — Check its wall switch. A disconnected bulb cannot be switched on from software.
- **Offline bridge** — Check the network and System Settings → Privacy & Security → Local Network, then retry. A changed address triggers Bonjour rediscovery of the saved bridge.
- **Access expired** — Pair again. If several bridges are present, initial discovery uses the first matching service. Only one bridge is active at a time.
- **Missing controls** — Dimming, whites and colour depend on the capabilities reported by Hue. Mixed rooms may apply changes only to compatible lights.

## Try it locally

With macOS 13 or later and a Swift 6 toolchain, run the native app against simulated lights. No package dependencies or Hue hardware are needed for the demo.

```sh
git clone https://github.com/lukecody/pinlight.git
cd pinlight
./build.sh
"build/Pinlight.app/Contents/MacOS/Pinlight" --demo
```

Demo mode leaves saved bridge settings, the login Keychain and login items alone. Quit from Settings. To install your local build, quit any running copy, run `./build.sh install` and open `~/Applications/Pinlight.app`. The previous copy in that folder is backed up under `build/`.

The panel follows system appearance, contrast, transparency and motion settings.

**Upgrading from 1.0** — The first normal launch moves the legacy Hue credential to the login Keychain and removes the old value from preferences after a successful save. An older app may need pairing again after a rollback. Ad-hoc builds can trigger Keychain approval prompts after recompilation. Use the demo to try the interface before upgrading.

## Development

```sh
./scripts/test.sh
./build.sh package
(cd build && shasum -a 256 -c Pinlight-*.zip.sha256)
```

Tests use an isolated URL protocol and a simulated bridge. An offscreen AppKit window receives mouse events directly. No Hue pairing, physical bulb, accessibility permission or Xcode test target is needed. A macOS GUI session is required for the panel tests. CI runs the full suite on Apple silicon with macOS 15 and 26. Intel runners build and verify the app and run `./scripts/test.sh --logic-only` because their virtual graphics device cannot render the SwiftUI snapshots.

The package command writes a native-architecture ZIP and SHA-256 checksum under `build/`. Signing is ad hoc by default. Set `SIGN_IDENTITY` to sign with an available identity. For the universal disk image, install [uv](https://docs.astral.sh/uv/) and run `./scripts/dmg.sh`. It builds both architectures, checks the mounted app and writes a checksum in `build/download/`. A notarised release needs an Apple Developer ID. See [release checks](RELEASE.md).

[Sources](Sources) contains the AppKit entry point, SwiftUI panel, bridge transport, discovery, controller, model and capture tool. [Tests](Tests) covers protocol responses, asynchronous state changes and native interactions. The [portfolio guide](portfolio/README.md) explains screenshots, motion and the optional Node toolchain. [Third-party notices](NOTICES.md) cover the presentation kit and trust anchors.

## Design and support

[Read the case study](https://lukecody.com/pinlight) · [Download the PDF](output/pdf/Pinlight.pdf) · [Explore the 120-light simulation](https://lukecody.com/pinlight#many-lights)

[Report an issue](https://github.com/lukecody/pinlight/issues/new) with your macOS version, app version and steps to reproduce. Remove device names, bridge addresses, IDs and credentials from screenshots and logs.

Designed and built by [Luke Carr](https://lukecody.com). Pinlight is an independent project unaffiliated with Philips Hue or Apple.
