<p align="center">
  <img src="Shared/Resources/Assets.xcassets/MacAppIcon.appiconset/icon_256x256@2x.png" width="96" alt="Finito app icon">
</p>

<h1 align="center">Finito</h1>

<p align="center">
  <b>Get through everyday tasks one at a time, on iPhone, iPad, Apple Watch and Mac.</b><br>
  Finish a task with a pencilled tick, a soft click, and a bow from Gazza once the list is clear. No account, no tracking: your tasks sync through your own iCloud.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-555" alt="iOS 17+">
  <img src="https://img.shields.io/badge/macOS-14%2B-555" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6-f05138" alt="Swift 6">
  <a href="https://github.com/jannikf/finito/releases/latest"><img src="https://img.shields.io/github/v/release/jannikf/finito?label=Mac%20download&color=293FB1" alt="Latest Mac release"></a>
  <a href="https://github.com/jannikf/finito/actions/workflows/build.yml"><img src="https://github.com/jannikf/finito/actions/workflows/build.yml/badge.svg" alt="Build"></a>
</p>

<p align="center">
  <img src="docs/images/iphone.png" height="560" alt="Finito on iPhone: the Up Next card, today's list below">
  &nbsp;&nbsp;
  <img src="docs/images/iphone-completed.png" height="560" alt="Completed on iPhone: today's finished tasks and the week as a chart">
  &nbsp;&nbsp;
  <img src="docs/images/mac-panel.png" height="560" alt="The Finito side panel on the Mac">
</p>

<p align="center">
  <img src="docs/images/iphone-plan.png" height="420" alt="Planning a task: repeat, a later day, an estimate">
  &nbsp;&nbsp;
  <img src="docs/images/iphone-focus.png" height="420" alt="The focus timer">
  &nbsp;&nbsp;
  <img src="docs/images/iphone-dark.png" height="420" alt="All done, in dark mode">
</p>

## Why Finito

- **One thing at a time.** The top task is your Up Next. Everything else waits below it.
- **Finishing feels good.** A task is ticked and struck through, and a small check travels to the completed-work icon with a soft click. Clear the list and Gazza, the operatic Italian magpie, takes a bow.
- **Always a step away on the Mac.** Rest the pointer on the right edge of the screen and a side panel slides in. Move away and it slides out again.
- **Every day starts fresh.** Unfinished tasks carry over in order. Completed shows today's finished tasks and the week as a chart, every earlier day is kept, and La Stagione looks back on your year.
- **Plan only as much as you want.** Type "pay rent every month" and Finito understands it. Repeat tasks, and in Settings → Advanced turn on later days, Someday, estimates and a focus timer.
- **Wherever you are.** Widgets, the Lock Screen and Apple Watch show Up Next, and a Live Activity counts down the focus timer. Siri, Shortcuts, the share sheet and the Action button add tasks. Apple Reminders show on Today, and a list can be shared with people you invite.
- **Private.** Tasks live on your devices and in your own private iCloud database. There's no server and no analytics.

## Install

- **iPhone:** [**Finito Daily** on the App Store](https://apps.apple.com/app/finito-daily/id6842168048). From 1.4.0 it also runs on iPad and Apple Watch.
- **Mac:** download **Finito-x.y.z.dmg** from the [latest release](https://github.com/jannikf/finito/releases/latest), open it and drag **Finito** to **Applications**. It's signed with a Developer ID and notarized by Apple, so it opens without warnings. New versions install themselves: Finito checks once a day and asks first. You can also choose **Check for Updates…** in the menu bar menu or in Settings.

## Using it

**iPhone.** Tap **+** and type a task, then press Return: the row stays open for the next one, and the + turns into **Done** to put the keyboard away. Tap the circle to finish a task (Settings can make it a hold instead), tap the text to edit it, and swipe to remove. While editing, the icon at the end of the row plans the task: repeat it, give it an estimate, or move it to a later day. Touch and hold a task and drag it to reorder; drop it on the top card to make it Up Next, and the list scrolls if you hold it near the top or bottom. Undo appears after each finished task. Tap the sunset icon next to Settings, or swipe left, to see what you’ve completed today and on previous days; **All days** opens the full history.

**Mac.** A menu-bar app with no Dock icon. Rest the pointer on the right edge of any screen and the panel slides in. It closes when the pointer leaves, when you click elsewhere or when you press Esc. The pin button keeps it open. The panel doesn't take keyboard focus until you click into it, so it never steals your typing.

- Click a task to edit it. The caret starts at the end, and clicking outside saves.
- Drag a task to reorder it. A placeholder shows where it will land.
- Hold the small eraser to remove a task. A pencilled red ring fills as the title rubs away; let go early to restore it and cancel.

Settings has the reveal delay, how long to hold the trash button, pin, open at login, sound and updates.

## iCloud sync

Both apps sync through the user's private CloudKit database (`iCloud.app.finito.Finito`, zone `Finito`) using `CKSyncEngine`.

- Each open task is a `Task` record and each finished task is a `Filed` record, so edits on different devices merge rather than overwrite.
- Order is a fractional `sortKey` on each task. Moving a task re-keys only that task.
- Finishing a task deletes its `Task` record and creates a `Filed` record. Undo does the reverse.
- Conflicts resolve as last writer wins. An edit to a task that was finished on another device is dropped.
- Changes arrive by silent push, and are also fetched when the app comes forward or the panel opens.

Builds run from Xcode use CloudKit's Development environment; App Store, TestFlight and the released Mac app use Production. The two databases are separate, so each keeps its own sync bookkeeping (`sync-state.json` and `sync-state-production.json`), and the first launch against an environment uploads the local tasks to it.

Local data lives in `finito.json` in Application Support. The released Mac app isn't sandboxed (so it can update itself) and keeps its files in `~/Library/Application Support/app.finito.Finito.mac/`. Mac builds run from Xcode are sandboxed and use `~/Library/Containers/app.finito.Finito.mac/`.

Sync logs use subsystem `app.finito`, category `sync`:

```sh
log stream --level info --predicate 'subsystem == "app.finito"'
```

## Gazza's reactions

Gazza has a local, event-based repertoire in `Shared/Model/GazzaReactions.swift`. He never reads task titles. Recent lines are not repeated, ordinary reactions have a three-second cooldown, and a reaction settles after eight seconds. New tasks, finishing, undo, editing, removing and reordering feed the same director on both platforms. His lines show only once the list is done.

## Build from source

Requires Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The Xcode project is generated from `project.yml` and isn't checked in.

```sh
xcodegen generate
open Finito.xcodeproj
```

Run the `Finito` scheme on an iPhone, or `FinitoMac` on My Mac. `scripts/dev-mac.sh` builds and opens the Mac app without Xcode.

Debug builds of the Mac app are a separate app, **Finito Dev**, marked "Dev" in the menu bar. It has its own settings, tasks and widget and syncs with iCloud's Development environment, so it can run next to an installed Finito. While that one is running, Finito Dev leaves the screen edge and the quick-capture shortcut to it: open it from the menu bar. It doesn't start at login by itself.

To run it under your own Apple account, change `DEVELOPMENT_TEAM`, the bundle IDs and the iCloud container in `project.yml` and the entitlements files.

The launch argument `-FinitoDemo` loads sample content that is never saved or synced. Add `-FinitoCrowded`, `-FinitoLong`, `-FinitoEmpty`, `-FinitoCleared`, `-FinitoNothingToday`, `-FinitoShowCompleted` or `-FinitoOnboarding` for visual review, and `-gazzaCostume christmas` or `none` to dress Gazza whatever the date. `FinitoUITests/ReleaseScreenshots` takes the README and App Store screenshots. Add `-appearance dark` to inspect dark mode. On the Mac, `-FinitoShowPanel` opens the panel on launch.

The CloudKit schema is created in the Development environment by `FinitoMacTests/CloudSchemaSeed`. Before a TestFlight or App Store release, run it and deploy the schema to Production in the CloudKit Console. How issues, versions and releases are handled is in [docs/working-on-issues.md](docs/working-on-issues.md).

## Releasing the Mac app

The released Mac app is the `Release-Direct` configuration: outside the App Sandbox, Production iCloud, and with the updater (`FinitoMac/App/Updater.swift`). It's signed with the Developer ID provisioning profile in `signing/`, which carries the iCloud and push entitlements.

- **From GitHub:** Actions → **Release Mac app** → Run workflow, and enter a version such as `1.1.0`. It needs the same five repository secrets as Blink (listed in `.github/workflows/release.yml`).
- **From this Mac:** `scripts/release-mac.sh 1.0.0` builds, signs and notarizes into `dist/`, using the saved `blink-notary` credentials. Then publish with `gh release create v1.0.0 dist/Finito-1.0.0.dmg dist/Finito-1.0.0.zip dist/SHA256SUMS.txt --generate-notes`.

The updater reads the latest (non-pre-release) GitHub release, downloads its zip, and installs it only if it's signed by this team's Developer ID and notarized by Apple.

## Tests

```sh
xcodebuild test -scheme FinitoMac -destination 'platform=macOS' -only-testing:FinitoMacTests CODE_SIGNING_ALLOWED=NO
xcodebuild test -scheme Finito -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

Without signing, the Mac UI tests can't run, so the first command runs only the Mac unit tests. Use any iPhone simulator you have for the second.

- `FinitoTests` runs on both platforms. It covers store behavior, ordering and sort keys, local-change reporting, merging remote changes, the CloudKit record mapping, and migrating older files.
- `FinitoMacTests` covers the edge-dwell detector (the dwell timing, ignoring a pointer already parked at the edge, drags, hot corners, and seams between displays) and the drop slots when dragging a task, which the iPhone shares.
- `FinitoUITests` runs the iPhone flow end to end: adding with + and Done, finishing and undo, hold-and-drag to Up Next (also from far down a long list), the Completed page, Settings and the welcome guide. It runs locally; GitHub Actions builds the iPhone app but doesn't run the UI tests.
- `FinitoMacUITests` clicks through the Mac panel and moves the real pointer for about a minute. It checks single-click editing with the caret at the end, saving by clicking elsewhere, that editing or finishing a task doesn't shift the list, drag to reorder, and hold to remove. The drag and trash tests need Accessibility access for the test runner and are skipped without it. Close any other running Finito first, or its panel covers the test's.

Every push to `main` and every pull request builds both apps and runs the Mac unit tests on GitHub Actions.

## Layout

| Path | What |
| --- | --- |
| `Shared/` | Model, store, CloudKit sync, notebook design, completed-work views and the click sound. Used by both apps. |
| `Finito/` | iPhone app and views. |
| `FinitoMac/App/` | Menu-bar app, edge detection (`EdgeWatcher`), side panel window (`PanelController`). |
| `FinitoMac/Views/` | Panel contents: Today, rows, dragging to reorder, completed work, previous days, Settings. |
| `scripts/` | Mac release script. It expects the Developer ID provisioning profile at `signing/Finito_Mac_Developer_ID.provisionprofile`. |
| `Brand/` | Logo, mascot poses and pattern. |
| `docs/privacy.md` | The privacy policy. |
