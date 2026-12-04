# Tomato swipe frames

Ten 512 × 512 transparent PNGs with the same canvas and alignment. Keep their transparent padding: do not crop or trim frames individually.

- `tomato-01.png` through `tomato-06.png`: the intact tomato grows from 50% to 100% scale. Map swipe distance, normalized to the existing deletion threshold, across these six frames. Blend neighboring frames to avoid visible stepping.
- `tomato-07.png` through `tomato-10.png`: 25%, 50%, 75%, and 100% crossfade into the separate mush illustration. Play these once deletion commits, over about 160 ms. These are composited transition frames, not four separate drawings of physical deformation.
- Hold frame 10 for about 240 ms, then fade it away over 160 ms before removing the row.
- If a swipe is cancelled before committing, return through frames 6–1 as needed, then hide the tomato. Do not enter the mush sequence.
- Reuse the same artwork in light and dark mode. The canvases are transparent; do not add a background to the individual frames.

`manifest.json` records scale, crossfade fraction, and phase for each frame. `tomato-stages.png` is a labeled overview, not an animation frame.

The original illustrations live in `Shared/Resources/Assets.xcassets/TomatoWhole.imageset` and `TomatoMush.imageset`. They were made with the built-in image generation tool; exact prompts are saved in `Brand/Finito/poses/tomato-delete.json`. The numbered frames are native SwiftUI renders of the scale/crossfade states, exported by `scripts/render-tomato-stages.swift` to guarantee consistent placement.

The current app uses the two source illustrations directly with continuous scale and opacity interpolation. This frame pack supplies the equivalent numbered states for implementations that prefer image sequences.
