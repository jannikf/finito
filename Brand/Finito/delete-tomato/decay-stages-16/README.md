# Corrected tomato decay sequence

This is the active 16-frame sequence. Review labels remain 01–15, with **02a** inserted between 02 and 03 so earlier feedback still refers to the same drawings.

- 02a physically bridges the height, shoulder sag and bruising of 02 and 03.
- Review frame 05 is slightly smaller than before, with its base held in place.
- Review frame 06 is also smaller, continuing the reduction after frame 05.
- Other approved drawings remain unchanged.

The transparent 1254 × 1254 canvases share the same camera and placement. Preserve their padding. `manifest.json` separates sequential `stage` indices (1–16) from stable `reviewLabel` values (01, 02, 02a, 03 … 15) and gives normalized progress.

The app's `SwipeTomato` now consumes all sixteen drawings in both row styles. The first 10% of swipe progress reveals the intact fruit, then the remaining progress maps across the decay sequence. Cancelling reverses the sequence; deletion finishes on the final mush, holds briefly and fades.

Runtime copies are packaged at 384px in `Finito/Resources/TomatoDecay.xcassets`. Regenerate them with `swift scripts/package-tomato-decay.swift <repository-root>`. Full-resolution masters stay here.

`correction-prompts.json`, `original-prompts.json`, and `additional-prompts.json` record the exact built-in image-generation prompts. `tomato-corrections.png` compares the corrected early transitions using the stable review labels; `tomato-decay-overview.png` shows all sixteen drawings.
