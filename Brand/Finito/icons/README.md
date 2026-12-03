# Finito icons

The app icon follows the large Pomodoro proposal from the notebook redesign concepts: left-facing Gazza, half-closed eye, red scarf and three gold flourishes. The cream Mozzarella variant keeps the same composition. Masters were generated with the built-in image generation tool; prompts and provenance are in `generation.json`.

The masters are full-bleed square artwork. iPhone exports are opaque 1024 × 1024 PNGs; the system supplies the corner mask. Mac exports have the existing inset rounded silhouette, with all ten pixel sizes regenerated. Settings previews use the matching 256 × 256 artwork.

Regenerate asset exports from the repository root:

```sh
swift scripts/export-app-icons.swift Brand/Finito/icons/pomodoro-master.png Brand/Finito/icons/mozzarella-master.png Shared/Resources/Assets.xcassets
```

## Menu bar proposal

`menu-bar-proposal.png` shows a simplified left-facing head with swept crest, pointed beak and a single eye cutout on light/dark backgrounds. In each half, the large mark shows detail and the small mark is 18 points at Retina scale. The candidate uses genuine alpha cutouts for template rendering. It is a proposal; the installed `MenuBarIcon` asset remains unchanged pending selection.

The source is code drawn on an 18-point grid, rather than a reduced illustration. Regenerate the 1×/2× candidates and preview:

```sh
swift scripts/preview-menubar-icon.swift Brand/Finito/icons
```
