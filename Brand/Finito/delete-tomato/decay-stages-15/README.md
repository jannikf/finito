# Fifteen tomato deterioration frames

This is the recommended sequence: the approved ten drawings plus five newly illustrated physical in-betweens. Each frame is a transparent 1254 × 1254 PNG on the same canvas. Preserve the padding; draw every frame at the same size and alignment.

Added transitions:

- New frames 04 and 05 sit between original stages 3 and 4: shallow wrinkles develop, deepen into inward folds, and begin a fine fissure before the original buckled state (now frame 06).
- New frame 07 bridges the first hairline crack and the visible one-seed split.
- New frame 09 opens the split gradually, exposing two seeds before the broad rupture.
- New frame 11 lowers the shell and slips the calyx down the left side before it detaches fully.

`manifest.json` maps the new 01–15 filenames to the original stages or their inserted neighbors, and gives normalized swipe progress. Use `position = clamp(progress, 0, 1) * 14` to select or interpolate between neighboring drawings. Reverse through the drawings on cancellation. Hold the final mush briefly when deletion commits, then clear the row; preserve the app's delete threshold and Undo.

Every added image is independently illustrated physical geometry, not an opacity blend or scaled endpoint. The original ten drawings are unchanged.

`original-prompts.json` and `additional-prompts.json` record the exact built-in image-generation prompts and reference paths. `tomato-decay-overview.png` is a comparison sheet, not a frame. The overview can be regenerated with `scripts/preview-tomato-decay.swift`.

This is artwork for Claude to integrate; it does not change the app's current animation code.
