# Ten physical stages of tomato deterioration

For smoother transitions, use the expanded 15-frame sequence in `../decay-stages-15`. It preserves these ten approved drawings and inserts five new illustrations.

Use this set for the swipe animation. It replaces the earlier `stages` set, which used uniform growth and crossfades.

Each numbered PNG is a separately illustrated, fully opaque physical state on a transparent 1254 × 1254 canvas:

1. Fresh: firm and intact.
2. Softening: dented shoulder, small wrinkles, drooping stem.
3. Bruised: sagging side and a sunken maroon bruise.
4. Buckling: deep folds and a hairline crack.
5. Splitting: torn skin, exposed flesh, first seed and escaping juice.
6. Burst open: broad rupture, curled skin flaps and exposed seeds.
7. Collapsing: shell gives way, stem detaches and pulp spills out.
8. Pulp heap: broken rind fragments in a chunky heap.
9. Breaking down: low coarse pulp with only small skin curls remaining.
10. Mush: a flat puddle of pulp, seeds and tiny skin fragments.

The camera and canvas stay fixed. Preserve the transparent padding and draw every frame into the same rectangle; do not trim frames or size each to its individual visible bounds. The shrinking height and spreading base are part of the actual deterioration.

Map normalized swipe progress across all ten states: `position = clamp(progress, 0, 1) * 9`. Choose the nearest frame, or blend the neighboring **distinct drawings** for smoother transitions. No stage is manufactured by scaling or fading the first drawing. Reverse the sequence if the swipe is cancelled; show the final mush briefly when deletion commits, then clear the row. Preserve existing delete thresholds and Undo.

`manifest.json` gives filenames, labels and normalized progress values. `prompts.json` contains the exact prompts and source paths from the built-in image generation tool. `tomato-decay-overview.png` is a comparison sheet, not a frame.

This delivery supplies artwork for Claude to integrate. The app's current two-source-image implementation has not been changed to consume this sequence in this artwork revision.
