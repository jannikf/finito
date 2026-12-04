# Fifteen tomato deterioration frames

The active app now uses the corrected 16-frame sequence in `../decay-stages-16`: review frame 02a bridges 02–03, and review frames 05 and 06 are smaller. This earlier fifteen-frame set is retained for comparison.

This is the recommended sequence: the approved ten drawings plus five newly illustrated physical in-betweens. Each frame is a transparent 1254 × 1254 PNG on the same canvas. Preserve the padding; draw every frame at the same size and alignment.

Added transitions:

- New frames 04 and 05 sit between original stages 3 and 4: shallow wrinkles develop, deepen into inward folds, and begin a fine fissure before the original buckled state (now frame 06).
- New frame 07 bridges the first hairline crack and the visible one-seed split.
- New frame 09 opens the split gradually, exposing two seeds before the broad rupture.
- New frame 11 lowers the shell and slips the calyx down the left side before it detaches fully.

`manifest.json` maps the new 01–15 filenames to the original stages or their inserted neighbors, and gives normalized swipe progress. Use `position = clamp(progress, 0, 1) * 14` to select or interpolate between neighboring drawings. Reverse through the drawings on cancellation. Hold the final mush briefly when deletion commits, then clear the row; preserve the app's delete threshold and Undo.

Every added image is independently illustrated physical geometry, not an opacity blend or scaled endpoint. The original ten drawings are unchanged.

`original-prompts.json` and `additional-prompts.json` record the exact built-in image-generation prompts and reference paths. `tomato-decay-overview.png` is a comparison sheet, not a frame. The overview can be regenerated with `scripts/preview-tomato-decay.swift`.

The app now consumes all fifteen drawings in `Finito/Views/SwipeTomato.swift` for both Up Next and regular rows. The first 10% of swipe progress reveals the intact fruit, then the remaining progress maps across the full sequence. Adjacent drawings blend in a transparent canvas; cancelling reverses the sequence, and deletion finishes on frame 15 before the residue fades.

Runtime copies are packaged at 384 × 384 in `Finito/Resources/TomatoDecay.xcassets` to keep decoding memory small. Regenerate those copies from these masters with `swift scripts/package-tomato-decay.swift <repository-root>`.
