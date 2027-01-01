# Pinlight 2.5.0

The app is now called Pinlight. Existing installations keep their Hue Bridge pairing and pinned shortcut. An amber pin marks the active shortcut. The download is ad hoc signed and has not been notarised.

The original one-click switch remains the primary action. The new panel puts colour and brightness alongside device selection. The pin is independent of the selected row.

## Changes

- Left-click the menu bar bulb to switch the pinned light, room or zone, even when the panel is open. Right-click or Control-click to show or hide the controls.
- A filled bulb means on. An outline means off. A slash means unavailable. The app checks for external changes every three seconds while awake and idle.

- Fixed a window sizing issue on the frosted material used before macOS 26. Opening Settings now shrinks the panel and returning to Lights restores its full height. Both window styles have regression tests.

- Switching between Lights and Rooms & zones keeps the window fixed. A single tilted pin replaces the instruction line. Search appears when either section exceeds four rows.
- The native tests scroll through 120 simulated lights, toggle and pin the last one, and filter 20 groups by name. Physical bridge capacity was not tested.
- The case study now runs two in-page Stageshow animations. The second accepts keyboard, pointer and touch input.

- The linen shade, stem and switch come from the LIANTRAL lamp in the original case study. Click the lamp to switch it. The three glass controls share one width and follow the Mac’s light or dark appearance. Drag anywhere on Brightness or Temperature to adjust it.
- A Liquid Glass panel anchored to the menu bar, with a glow drawn from the selected light. Reopening the app brings up the controls. Escape dismisses them.
- Native light and dark layouts, a shared lamp illustration and app icon, live brightness feedback, named swatches and a custom colour panel.
- Light, room and zone identity uses resource type and ID. A rename preserves the pin. A missing resource clears it after a confirmed inventory read.
- Writes run in order. A drag retains the newest pending level, and a poll that began before a change cannot replace the new state.
- The client checks HTTP status, Hue errors anywhere in a reply, certificate chain and bridge identity. Redirects are refused. A working local hostname replaces a stale IP.
- Pairing supports cancellation and limits link-button retries. Settings and app installation are separate from the build.

## Reproducible local checks

Run `./scripts/test.sh` for the isolated checks, then `./build.sh package`. Verify the checksum from the build directory, extract with `ditto -x -k`, and run `codesign --verify --deep --strict` against the extracted bundle. Exercise the extracted app with `--demo` or `--capture` before a live upgrade.

The reference build was tested on Apple silicon with macOS 26 and Swift 6.0.3 in Swift 5 language mode. Live checks were limited to Bonjour discovery, TLS verification, inventory reads, and reading the pinned lamp. Test writes and pairing responses used fixtures. No account identifiers, bridge addresses or actual room names belong in Git.

## Before a stable release

- Verify physical pairing, cancellation at the bridge, a real dimmer drag, group power and colour restoration on a test household. Check wake, Wi-Fi changes, access revocation, and bridge replacement.
- Test the installed menu bar item, login approval and Keychain migration with a disposable user account. Confirm a second launch can read the migrated item. Verify on macOS 13 and any Intel hardware you plan to support.
- Set a stable signing identity. Sign the final build for distribution, notarise, staple, repackage, regenerate the checksum and test the downloaded result on a clean Mac.
- Review licensing before accepting third-party contributions. Third-party material retains its own notices.

## Build a handoff from Git

Stage the intended files and run `./scripts/bundle.sh`. It archives the Git index, runs tests and packaging from the extracted source, verifies the extracted app signature and offline capture, and creates three ZIPs with `SHA256SUMS` under `build/release/`. The portfolio ZIP opens offline from `index.html`. The source archive retains the full editable project.

## Distribution checklist

- For the Developer ID release, install the Developer ID Application identity and its private key, then use `xcrun notarytool store-credentials Pinlight` to save a profile in Keychain. From the repo root, run `./scripts/notarize.sh 'Developer ID Application: Name (TEAMID)' Pinlight` with the actual identity. It creates a fresh universal build, signs and submits the disk image, staples the ticket, checks Gatekeeper and writes the final SHA-256 alongside the verified DMG. The existing preview download stays in place.
- Test the actual download on a clean Mac before changing the preview notes. Upload only the final DMG and SHA256SUMS under a new version. Keep each tagged asset immutable for Homebrew. Update the version and SHA-256 in [the cask](Casks/pinlight.rb) and review the signing caveat. Match the version, size and signing information across README, the site, structured data and release notes.
- The [download report](https://github.com/lukecody/pinlight/actions/workflows/downloads.yml) records cumulative public counts in each daily run summary. Run `./scripts/downloads.sh` locally with GitHub CLI and jq for the latest totals. Historical releases include the former app name. Counts include repeated and automated downloads.
- The product sitemap lives at [sitemap.xml](https://lukecody.github.io/pinlight/sitemap.xml). Keep its canonical URLs current. The hexadecimal text file under docs is a public IndexNow ownership file for the project path.
