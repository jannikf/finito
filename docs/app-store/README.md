# Finito on the App Store

Everything to paste into App Store Connect for the iPhone app, and the steps to get it submitted.

## Before the first upload

1. **Deploy the CloudKit schema to Production.** In the [CloudKit Console](https://icloud.developer.apple.com), open `iCloud.app.finito.Finito`, then **Schema → Deploy Schema Changes…** to Production. The `Task` and `Filed` record types only exist in Development until then. The App Store build uses Production, so without this step sync fails for everyone.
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

> Finito needs no account and no sign-in. Everything works offline.
>
> If the device is signed in to iCloud, tasks sync between devices through the user's private CloudKit database. Without iCloud the app works the same, on that device only.
>
> To try it: tap + to add a few tasks (Done puts the keyboard away), tap a circle to finish one (a check flies to the sunset icon at the top right), and swipe left or tap the sunset icon to see what's been completed today and on earlier days. Touch and hold a task, then drag it, to reorder; dropping it on the top card makes it Up Next. Settings (top right) has sound, haptics, appearance, the app icon and the welcome guide.

Contact information and a phone number for App Review go in the same section in App Store Connect.
