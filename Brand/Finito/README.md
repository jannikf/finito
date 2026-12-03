# Finito brand guide

## Voice and composition

**Finito** is the product name. **Gazza** is an Italian magpie with a sharp eye, an extravagant red neckerchief and very little patience for unfinished laundry. “Tasks, finished.” can sit under the mark in marketing. It is optional and appears as live text. The writing is short and dry. Task controls and accessibility announcements stay direct and literal.

The close-up the user singled out is Gazza’s visual anchor. The prominent half-lidded cream eye, upward pointed beak, swept head feathers, wide cream chest and generous red scarf knot have priority. Use a compact Gazza vignette alongside Today. The opaque Up Next paper note has a small red tape sticker and a slight tilt; its text and interactive controls remain level. Red pencilled underlines mark page headings. There is no red left binding strip. Keep complete silhouettes and comfortable margins for small in-app illustrations. Use colored-pencil pressure, visible hatching and uneven edges deliberately. Keep most of the paper field quiet and let the scarf and eyes carry the expression.

## Color

The sketch board’s labeled colors are the light appearance palette. The app uses a matching warm dark appearance for comfortable contrast. Both mode palettes and control colors live in `Shared/Views/Theme.swift`. The paper scan is applied to Today and the welcome guide. SwiftUI draws opaque paper notes, pencil contours, red tape and underlines around live controls.

| Color | sRGB | Use |
| --- | --- | --- |
| Pomodoro | `#D7362B` | Gazza’s scarf, add button, tape and underlines |
| Mozzarella | `#FFF8EC` | Paper, cream feather patches and alternate icon |
| Espresso | `#2A1D17` | Text, pencil contours and rules |
| Limone | `#F6C945` | Motion rays, completed checkmarks and count badges |

## Wordmark, typography and icons

Use the hand-lettered **Finito** mark above the Today portrait and on onboarding or marketing. Set navigation, task text and labels in the existing system typography from `Theme.swift`. Keep letterforms and flourishes out of tiny controls. As a starting point, reserve one lowercase “o” width around the standalone wordmark and proof it at 90 pt wide. Keep a plain-text Finito label available for assistive technology and layouts that cannot accommodate the mark. On a dark field use a cream rendition of the same silhouette.

The primary icon is Gazza on Pomodoro. The alternate is Gazza on Mozzarella. iPhone masters use opaque square canvases. Use the existing Mac application icon delivery structure and verify the Mac’s silhouette at menu and Finder sizes. The menu bar status item is a separate monochrome control.

## Gazza’s expressions

| Pose | Meaning | Placement |
| --- | --- | --- |
| Confident | The signature half-lidded look | Welcome, optional marketing spot |
| Excited | A little too invested | Optional positive feedback and campaign art |
| Sceptical | A glance full of judgment | Editorial copy or a lightweight contextual spot |
| Proud | Chest out after a win | Optional post-completion state |
| Dramatic | Full opera mode | List completion family |
| Satisfied | Victory at a conversational volume | Quiet completed state |
| Overwhelmed | Comic faint at a very long list | Optional time-limited visual or marketing spot |

Use a single expression per moment. “One down. I’ll allow it.” is Gazza’s task-completion line. “Magnifico. I’ll take the credit.” is reserved for clearing the list. “Ten tasks?! Have mercy!” appears in the portrait area while at least ten tasks are open. Never repeat a gag on each launch, sync, rollover, undo or panel reveal. Avoid idle interruptions and extra notifications. Speech is live, accessible handwriting rather than text baked into a bitmap. Reactions come from local UI events only, rotate without recent repeats, and settle into a quiet pose. The repertoire is in `Shared/Model/GazzaReactions.swift`. No line may quote, interpret or classify task titles. Completed work is a dated list, never a tray or tiles. The original sunset glyph and small yellow count badge open completed work beside Settings.

## Pattern and store artwork

Tile the transparent pattern on a Mozzarella field for brand and onboarding surfaces. Keep it away from task text and primary controls. Place App Store headlines and real captures over the quiet center of each background. Use the hero portrait at a larger scale in a launch composition where its eye, beak and scarf can be read together.
