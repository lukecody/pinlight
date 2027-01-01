<div align="center">
  <img src="portfolio/media/icon.png" width="92" alt="">
  <h1>Pinlight</h1>
  <p><strong>Philips Hue controls for the Mac menu bar</strong></p>
  <p>Pin a light, room or zone. Click the bulb to switch it. Right-click to dim it.</p>
  <p><a href="https://github.com/lukecody/pinlight/releases/latest/download/Pinlight.dmg"><strong>Download for Mac ↓</strong></a> · <a href="https://lukecody.github.io/pinlight/#install">Installation guide</a> · <a href="https://lukecody.com/pinlight#part-2">Try the controls ↗</a></p>
  <p><sub>2.5.0 preview · macOS 13+ · Apple silicon and Intel · Local Hue Bridge</sub></p>
</div>

[![Pinlight with the desk lamp pinned at 72% and a warm white of 2700 K](portfolio/media/desk.jpg)](https://lukecody.com/pinlight)

## Install and pair

This free preview is ad hoc signed and hasn’t been notarised by Apple. macOS may block it on first launch. Read [Apple’s guidance](https://support.apple.com/en-us/102445) or [build from source](#try-it-locally). You can [try the interactive demo](https://lukecody.com/pinlight#part-2) without installing anything.

1. [Download Pinlight.dmg](https://github.com/lukecody/pinlight/releases/latest/download/Pinlight.dmg), open it and drag **Pinlight** to **Applications**. If you’re upgrading, quit the previous app first. Once Pinlight opens with your saved shortcut, you can remove the older app from Applications.
2. Open Pinlight from Applications. Look for the bulb in your Mac menu bar.
3. Connect to the same network as your Hue Bridge. Choose **Find bridge** and allow Local Network access when asked.
4. Press the round button on the bridge and click **Pair** within 30 seconds. Click the pin next to your favourite light.

Pinlight uses one local Philips Hue Bridge at a time. Bluetooth-only bulbs need to be added to a bridge first. [Release notes and SHA-256 checksum](https://github.com/lukecody/pinlight/releases/latest)

## Keep one light a click away

Leave the desk lamp pinned while you change the colour of the bookshelf or dim a whole room. The amber pin shows what the menu bar controls. Click the menu bar bulb even when the panel is open. A filled bulb means on, an outline means off and a slash means unavailable. Hover to check the name and level. Selecting a different row leaves that shortcut in place.

<p align="center">
  <img src="portfolio/captures/visual-light.png" width="43%" alt="Light appearance with the desk lamp selected">
  <img src="portfolio/captures/visual-dark.png" width="43%" alt="Dark appearance with warm controls">
</p>

Names come from the local Hue bridge. Rename a light, room or zone in Hue and refresh the panel. The pin follows its ID. Both tabs reserve the same height for up to four rows. If either tab has more, scroll or type part of a name to filter the current tab.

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

The app uses the local Hue HTTPS API and Bonjour. It checks the certificate chain against the bundled Hue roots and matches the certificate to the bridge ID. It stores addresses and the shortcut in preferences. It has no account service or analytics.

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

The panel uses native Liquid Glass on macOS 26 and a frosted material on earlier systems. It follows system appearance, contrast, transparency and motion settings.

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
