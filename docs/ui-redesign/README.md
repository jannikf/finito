# Notebook UI redesign

These five boards are the approved visual references, not screenshots of a running build:

- [Today and Mac entry](today.png)
- [Completed tasks and history](history.png)
- [Settings and app icon picker](settings.png)
- [Empty, completed and dark states](states.png)
- [Welcome guide](welcome.png)

The implementation keeps the existing native task interactions, the sunset/count control beside Settings, and the original Gazza artwork. The paper behind Up Next tilts slightly; the text and hit targets stay level. This avoids moving the task list or pointer targets during editing and dragging. The left red binding is intentionally absent. Wrapped task titles have vertical breathing room. On Mac, holding the small eraser gently rubs the title away while a thin ring measures the hold; early release restores it, and Reduce Motion keeps the title intact.

Gazza’s live text comes from local UI events in `Shared/Model/GazzaReactions.swift`. No task title is passed into that component. A new performance does not start on sync, launch, history navigation, day rollover or panel reveal. Ordinary reactions have a three-second cooldown, recent lines do not repeat, and the pose settles after eight seconds. Important final-task, cleared-list and undo events bypass the cooldown.

Both platforms use the same notebook components, completion feedback and reaction library. All copy remains live, dark-mode-aware text. History uses dated text rows with checkmarks and timestamps; the tray metaphor and tile graphics have been removed from the screens and welcome guide.

## Validation

The Build workflow runs Mac unit tests and compiles the iPhone app. Its `ui-review` job runs the iPhone UI suite, including `RedesignScreenshots`, and uploads real simulator screenshots plus the test log. Demo and test launches use a disposable in-memory store and do not sync with iCloud.

For local review in Xcode, use `-FinitoDemo` with `-FinitoCrowded`, `-FinitoEmpty`, `-FinitoCleared`, `-FinitoShowCompleted` or `-FinitoOnboarding`. Add `-appearance dark` for dark appearance; Mac previews also take `-FinitoShowPanel`.
