# Finito on the App Store

Everything to paste into App Store Connect for the iPhone app, and the steps to get it submitted.

## Before the first upload

1. **Deploy the CloudKit schema to Production.** In the [CloudKit Console](https://icloud.developer.apple.com), open `iCloud.app.finito.Finito`, then **Schema → Deploy Schema Changes…** to Production. The `Task`, `Filed` and `Trashed` record types only exist in Development until then (`Trashed` is new in 1.3.0, so deploy again before shipping it). The App Store build uses Production, so without this step sync fails for everyone.
   Run the app from Xcode once and finish, edit and reorder a few tasks first, so every field has been created in Development.
2. **Create the app** in [App Store Connect](https://appstoreconnect.apple.com) → Apps → **+** → New App:
   - Platform: iOS
   - Name: **Finito Daily** ("Finito" alone is taken on the App Store; the home-screen name is still Finito)
   - Primary language: English (U.K.) or English (U.S.)
   - Bundle ID: `app.finito.Finito`
   - SKU: `finito-ios`
3. **Upload a build.** In Xcode: Product → Archive with the **Finito** scheme and *Any iOS Device*, then **Distribute App → App Store Connect**. Or from the terminal:

   ```sh
   xcodegen generate
   xcodebuild -project Finito.xcodeproj -scheme Finito -configuration Release \
     -destination "generic/platform=iOS" -archivePath build/Finito.xcarchive \
     -allowProvisioningUpdates archive
   ```

   Raise `CURRENT_PROJECT_VERSION` in `project.yml` for every upload, and `MARKETING_VERSION` for every release.

The build already declares that it uses no non-exempt encryption (`ITSAppUsesNonExemptEncryption = NO`), so there are no export questions per upload. It also contains a privacy manifest (`Finito/PrivacyInfo.xcprivacy`).

## App information

| Field | Value |
| --- | --- |
| Name | Finito Daily |
| Subtitle (30) | One task at a time |
| Category | Productivity (secondary: Lifestyle) |
| Age rating | 4+ (answer "None" to every question) |
| Privacy policy URL | https://github.com/jannikf/finito/blob/main/docs/privacy.md |
| Support URL | https://github.com/jannikf/finito/issues |
| Marketing URL | https://github.com/jannikf/finito |
| Copyright | 2026 *your name* |
| Price | Free |
| Availability | Every country except China mainland, which needs separate security and AI-content filings before review |

## App privacy

Answer **"No, we do not collect data from this app."** That gives the label **Data Not Collected**. Tasks are stored on the device and in the user's own private iCloud database, which the developer can't read. Apple doesn't count that as collection.

## Version page

**Promotional text** (170, can change without a new build)

> Tick off a task and it flies up to Completed. Clear the list and Gazza the magpie takes a bow. A notebook to-do list that's a pleasure to finish.

**Description**

> Finito is a to-do list for getting through the day one task at a time.
>
> Your top task sits on the Up Next card, taped into a paper notebook, with Gazza the magpie keeping an eye on it. Everything else waits quietly below. Tick a task off and it's struck through and flies up to Completed with a satisfying click. Gazza has something to say about how the day is going, and when the list is clear, he celebrates with you.
>
> ONE THING AT A TIME
> • The first task is your Up Next; hold any task and drag it there when priorities change
> • Add tasks in a row: the keyboard stays up for the next one, and Done puts it away
> • Tap a task to edit it, swipe to remove it
> • Undo right after finishing, in case you were too quick
>
> SEE WHAT YOU'VE DONE
> • Swipe to Completed to see what you've finished today and what's still open
> • Every earlier day is kept, grouped by month
> • A new day starts fresh, and unfinished tasks carry over in order
>
> HAND-DRAWN
> • Pencil lines, notebook paper and a magpie with a red scarf
> • Light and dark appearance, and two app icons to choose from
> • Gentle sounds and haptics, which you can turn off
>
> PRIVATE
> • No account, no ads, no tracking
> • Your tasks sync between your devices through your own iCloud
>
> Finito is also on the Mac as a side panel that slides in from the edge of the screen. Download it from github.com/jannikf/finito.

**Keywords** (100)

```
to do,todo,tasks,checklist,focus,daily,planner,simple,list,productivity,habit,done,errands
```

**What's New** (first version): leave empty.

## Screenshots

Upload the five in [`screenshots/iphone-6.3`](screenshots/iphone-6.3), in order, under **App Previews and Screenshots → iPhone with Dynamic Island (medium display)**. They're 1206 × 2622, from a 6.3" iPhone Pro simulator, which is the size App Store Connect asks for.

| File | Shows |
| --- | --- |
| `01-today.png` | Today: Gazza on the Up Next card, the list below |
| `02-completed.png` | Completed: three finished, what's still open, previous days |
| `03-cleared.png` | All done: Gazza takes the credit |
| `04-crowded.png` | Eleven tasks: Gazza begs for mercy |
| `05-dark.png` | Today in dark mode |

To retake them, build Release for a 6.3" iPhone Pro simulator and launch with `-FinitoDemo` (add `-FinitoShowCompleted`, `-FinitoCleared` or `-FinitoCrowded`, and `-appearance light` or `dark`), after `xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100`.

## App Review notes

Paste this into **App Review Information → Notes**. It answers everything App Review asked for under Guideline 2.1 (Information Needed) on the first submission, so keep it there for later versions too.

> **1. Screen recording.** Attached: a recording on a physical iPhone running the latest iOS. It starts at the Home Screen, launches Finito and shows the whole flow: the welcome guide, adding tasks, finishing one, undo, editing, reordering, removing a task and restoring it from the Trash, the Completed page with previous days, and Settings. Finito has no account registration, login or account deletion, no user-generated content shared with other people, and no paid content or In-App Purchases.
>
> **2. Purpose and audience.** Finito is a simple daily to-do list for anyone who feels overwhelmed by long task lists. It shows one task at a time as "Up Next", with the rest of today's list below. Finishing a task is quick and satisfying (a pencilled tick, a soft click and a reaction from Gazza, the app's magpie), and a Completed page shows what has been done today and on earlier days. Unfinished tasks carry over to the next day. The value is focus and a small sense of progress, without accounts, ads or tracking.
>
> **3. Setup and main features.** No login, account, credentials or sample files are needed; every feature is available right after launch. On first launch a short welcome guide appears (it can be skipped, and shown again from Settings).
> • Add tasks: tap + at the bottom right, type a task and press Return; the row stays open for the next one. Tap Done to put the keyboard away.
> • Finish a task: touch and hold its circle until it fills (a tap alone doesn't finish it, so a stray touch can't). It's struck through and a little sun flies to the sunset icon at the top right. Tap Undo on the slip that appears to bring it back.
> • Edit a task: tap its text. Remove a task: swipe it left; it's crumpled into the bin at the bottom left. Tap the bin to open the Trash, where Restore puts a task back on today's list.
> • Reorder: touch and hold a task, then drag it. Dropping it on the top card makes it Up Next.
> • Completed: swipe left, or tap the sunset icon, to see today's finished tasks, what's still open, and previous days; "All days" opens the full history.
> • Settings (top right): sound, haptics, iCloud sync status, appearance (light, dark or system), the app icon (two choices), and the welcome guide.
>
> **4. External services.** The only external service is Apple's iCloud (CloudKit), used to sync the user's tasks between their own devices through their private iCloud database. It's optional: without an iCloud account the app works the same on that device. There are no third-party SDKs, no analytics, no advertising, no authentication service, no payment processor and no AI service. Gazza's lines are prewritten in the app and chosen on the device; he never reads task text.
>
> **5. Regional differences.** None. The app works the same in every region where it's offered. It's in English only, and it isn't offered in China mainland.
>
> **6. Regulated industries and third-party material.** Not applicable. Finito isn't in a regulated industry and contains no protected third-party material. All artwork, including Gazza and the app icons, is the developer's own.

Contact information and a phone number for App Review go in the same section in App Store Connect.

### The screen recording

App Review wants it from a **physical iPhone on the latest iOS**, starting from the Home Screen. Use Control Center's **Screen Recording**, then attach the video in App Review Information (or reply in the Resolution Center with it). The welcome guide is shown from Settings at the end, so there's no need to delete the app first (that would remove the tasks on the phone). Keep it to about two minutes, or let the phone play it (below):

1. From the Home Screen, open Finito.
2. Tap +, add three or four tasks (Return after each), then tap Done.
3. Tap a task's text to edit it, and change a word.
4. Touch and hold a lower task and drag it onto the Up Next card.
5. Finish two tasks by holding their circles; tap Undo once.
6. Swipe left on a task to remove it: it's crumpled into the bin. Tap the bin at the bottom left, then Restore on that task, and go Back to see it on Today again.
7. Swipe to Completed: today's finished tasks and what's still open. Tap "‹ Today" to go back.
8. Open Settings and show sound, haptics, appearance (switch to dark and back) and the app icon picker. Finish with **Show welcome guide** and step through it.

### Letting the phone play it

`FinitoUITests/AppReviewWalkthrough.swift` plays the whole flow on a connected iPhone, starting at the Home Screen, with pauses a reviewer can follow (about two minutes). Finito runs in demo mode with an empty list that's never saved or synced, so the phone's own tasks are left alone. Settings it touches are put back as they were. Turn on **Enable UI Automation** in the iPhone's Settings → Developer, start Screen Recording, then run:

```sh
TEST_RUNNER_FINITO_WALKTHROUGH=1 xcodebuild test -project Finito.xcodeproj -scheme Finito \
  -destination 'platform=iOS,id=<device UDID>' -allowProvisioningUpdates \
  -only-testing:FinitoUITests/AppReviewWalkthrough
```

This installs a test build of Finito in place of the release build; reinstall the release build afterwards.

### Resubmitting

The first submission (version 1.0) was held under Guideline 2.1 for this information. To resubmit with the redesigned app:

1. Upload the latest build from Xcode (currently **1.3.0 (3)**).
2. On the version page, change the version number from 1.0 to the build's version (**1.3.0**) (it can still be edited, since nothing has been approved yet), and select the new build.
3. Replace the screenshots with the ones in [`screenshots/iphone-6.3`](screenshots/iphone-6.3), and update the description and promotional text from this page.
4. Paste the notes above, attach the screen recording, and choose **Resubmit to App Review** (or reply in the Resolution Center).
