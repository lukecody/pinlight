# Pinlight portfolio

Open [index.html](index.html) locally. Both Stageshow animations loop offline while visible. The first switches the lamp on and off. The second moves the pin and uses the menu bar shortcut. Click, drag or tap a pin to take over. A separate searchable panel lets you try 120 lights and 20 groups. Stop holds the displayed values. Play starts the walkthrough again. Reduced motion opens on the result and leaves the controls interactive. Print and JavaScript-free views use stills.

For a static site, keep the HTML, both case files and the media and captures folders together. The earlier MP4 exports are optional social assets. The page never loads them and the portfolio ZIP omits them.

| Asset | Use |
| --- | --- |
| [Four-page PDF](../output/pdf/Pinlight.pdf) | Send a compact case study |
| [Desk still](media/desk.jpg) · [portrait still](media/portrait.jpg) | Cover, project card or reduced-motion poster |
| [Desk film](media/desk.mp4) · [portrait film](media/portrait.mp4) | Earlier silent 7.57-second loop with a staged lighting change |
| [Control walkthrough](media/controls.mp4) | Earlier 15-second demo of power, dimming, colour and pinning |
| [Light window](captures/visual-light.png) · [Dark window](captures/visual-dark.png) | Native macOS glass with simulated devices |
| [Native screenshot](captures/native.png) · [2× live export](captures/live.png) | Actual Hue data with replacement device names |
| [Interaction screenshots](captures/interactions) | Native window captures from the mouse-event tests |
| [Other panel exports](captures) | SwiftUI states including pairing and offline recovery |

## What the images show

The earlier 2.2 live capture reads the paired bridge, replaces names in memory and displays the result in the native panel. It preserves brightness, colour and reachability. The captured content excludes the menu bar, other apps, addresses, credentials and device IDs. The 2× export uses SwiftUI’s image renderer. The installed app uses system glass on macOS 26. The two window screenshots capture the running test window, including the system material. Offscreen exports approximate the material with translucent gradients because they have no desktop behind them. For inventories longer than four rows, the export shows the first four rows.

The remaining captures use simulated devices. The control film dispatches AppKit events to a hidden window and renders the resulting SwiftUI states at presentation resolution. Its pointer follows the event coordinates. The two desk films use the real panel exports, Benji Taylor’s Stageshow cursor and the original linen lamp renders from the case study. They illustrate a lighting change and contain no physical lamp footage.

## Regenerate from the repository root

```sh
./build.sh
./scripts/test.sh
./scripts/capture-window.sh
"build/Pinlight.app/Contents/MacOS/Pinlight" --capture build/panels
./scripts/walkthrough.sh
```

The tests save offscreen screenshots under `build/interactions/`. The walkthrough requires FFmpeg. Review new files before updating the portfolio. For an optional read-only live export, use `--capture-live build/live` on a Mac with a paired bridge and a saved shortcut. This mode skips Keychain migration. The separate `--dump-menu` diagnostic prints actual names to the terminal and should stay out of public assets.

To regenerate the films and PDF, use Node 20.19 or newer, FFmpeg and a local headless Chromium executable. Playwright launches a separate browser process with a disposable profile. Run from the repository root after building the app.

```sh
cd portfolio/stage
npm ci
export CHROME_PATH="/absolute/path/to/chrome-headless-shell"
npm run check
npm run live
npm run build
node render.mjs --stills
node check-page.mjs
```

Run `npm run film` separately to export new MP4 loops. The PDF is created from the same HTML with print styles. The web checks cover widths from 320 to 1440 pixels, image decoding, matching frames across loop boundaries, playback controls, takeover mid-script, range drags, pinning, keyboard controls, touch, tab changes and reduced-motion startup. See the [rehearsal notes](stage/REHEARSAL.md).

### Product share assets

From `portfolio/stage`, run `npm run build && node share.mjs` with the same headless browser and FFmpeg setup as above. The [link preview](../docs/pinlight.png) and [10-second silent loop](../docs/pinlight.mp4) use the native panel captures and the desk scene. The dim and lit states are simulated. Use `node share.mjs --still` for just the artwork.
