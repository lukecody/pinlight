# Pinlight rehearsal

The starting point was Benji Taylor’s Stageshow 1.1.1 close-up example. I kept its measured target, large cursor, switch gesture and payoff hold. The native panel exports replace the settings window. The original LIANTRAL renders crossfade in sync with the power button. CSS gradients model the light on the wall and table.

- The wide stage is 1056 × 630. At 390 pixels the stage uses a separate 358 × 768 composition, with the lamp above the panel. Reduced motion shows the lamp lit.
- The cursor clicks the native power control, moves clear, holds the result, then switches back off. The pointer returns to its starting location. A 30 fps virtual clock captured the interval between consecutive switch-on marks, producing 227 frames per loop.
- For the original layout, the wide, phone and marked-state runs of `film.mjs --gate` ended with `rehearsal passed (necessary, not sufficient: references/verify.md and the fresh eye in review.md still stand)`. The live sampler also reported timing gaps, so live coverage was inconclusive. The final exports use the virtual clock and one screenshot per frame. The wide and portrait contact sheets and frames around both presses were inspected separately.
- The full panel stays visible because the pin, switch and resulting brightness all matter. The compact version moves the lamp above the controls to preserve the panel’s readable size.
- Type checking and the Stageshow CSS namespace check passed. The separate native walkthrough uses the SwiftUI renderer and a simulated bridge.
- No independent reviewer, physical phone playback, physical lighting write or external display colour calibration was used.

## Interactive edition, 2.4

The in-page scenes adapt the same Stageshow close-up. The first uses the 2.4 panel and the original lamp. The site column has a closer 640 × 552 crop, while the offline page retains the 1056 × 630 composition. Phones use the 358 × 768 stacked scene. Both loop while visible. Stop holds the current values, and Play starts a new run. There are no video elements.

The second stage is a working reduction of the panel. It selects Bookshelf, drags from 65% to 32%, pins Bookshelf and toggles it off and back on from the menu bar. The pointer pins Desk lamp again, restores Bookshelf to 65% and selects Desk lamp to finish the loop. A visitor can interrupt the script and keep adjusting the same scene. Studio represents all three lights, with the highest member level displayed for the room. These controls never reach a bridge.

The 390px and desktop contact sheets exposed a width change at Off, a cursor covering the pinned name, and an uneven inset. The final layout reserves the value column, aims at the bulb and aligns the inset. Both scenes passed the rehearsal gate. Sampling gaps limit the automatic motion verdict. I checked the contact sheets and ran separate headless tests for replay, interactive takeover, keyboard and touch. The public page and offline edition were checked separately.

## Loop checks

The cursor takes bowed paths with up to seven points of overshoot. Each press dips around the tip and rebounds. Slider drags stay on the track. Both scenes keep the pointer visible through the join.

The 1440px and 390px runs passed the Stageshow rehearsal gate. The live sampler left gaps, so I checked the contact sheets and used the Stageshow clock to step through two full cycles of each scene at 60 fps at both widths. The updated pin scene alone registered 32 presses and drag starts across both sizes, all inside their targets. The cursor moved zero pixels at all eight joins. Separate real-time checks compared screenshots before and after the join, stopped and restarted playback, and interrupted the walkthrough to pin another light. These are browser checks on simulated controls.


## Large household

The directory demo models 120 simulated lights and 20 groups of six. Search and tabs change only the visible rows. The shortcut, selection and remembered levels stay with their original targets. Tests exercise touch, keyboard, pin dragging, the final light, search with no matches and group power. White, Colour and Room remain native captures in the public gallery.

## Share card and silent loop

The dedicated 1280 × 640 frame reuses the close-up desk scene, with extra clearance on the right for the panel. The 30 fps virtual clock captured 246 source frames between switch-on marks. The export plays that complete cycle over 300 frames at 30 fps. The layout gate passed. Its real-time motion sampler had gaps, so the exported film was also checked as a contact sheet. The social poster shows the lit result with no cursor. On the product page playback is opt-in, with native controls, a static poster and looping enabled.
