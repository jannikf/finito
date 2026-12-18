# Shipping a version: Jannik's steps

Everything the agents can't do for you, in order. Each step says where to click and how you
know it worked. Steps marked **(agent)** are done for you; they're listed so you know where
you are. The release script (#73) will take over more of them; this guide is updated when it does.

Facts checked against the project, so you don't have to think about them:

- App: **Finito Daily**, bundle `app.finito.Finito`, team `37GC6X887W`. One upload carries the
  iPhone and iPad app, the Apple Watch app and the widgets.
- **Export compliance** is answered in the app (`ITSAppUsesNonExemptEncryption = NO`), so App
  Store Connect won't ask, and TestFlight builds won't wait for "Missing Compliance".
- **App Privacy** needs no change: the privacy manifests declare no tracking and no collected
  data. Only revisit it if a version starts sending data anywhere other than the user's iCloud.
- The **Mac app** isn't in the App Store: it's a signed download published on GitHub.

---

## 1. Before the build: CloudKit (only when the agent says so)

Needed when a version saves something new to iCloud. The agent tells you in the release pull
request ("CloudKit: deploy needed" or "no CloudKit changes"). If there are none, skip to step 2.

1. Open [CloudKit Console](https://icloud.developer.apple.com) and sign in.
2. Pick **iCloud.app.finito.Finito**.
3. Make sure **Development** is selected at the top, then click **Deploy Schema Changes…**.
4. Check the list shows the new record types or fields the agent named, then click **Deploy**.

**Done when:** the agent confirms Production matches Development (it compares the two with
`cktool`). Don't upload a build to TestFlight before this: a release build can't save a type
Production doesn't know, and syncing breaks for testers.

## 2. Try the TestFlight build

1. **(agent)** Uploads the build and adds it to the internal TestFlight group.
2. On your iPhone, open **TestFlight** → Finito → **Update**. Do the same on the iPad and
   check the Watch app updated.
3. Try what's new in this version (the agent lists it in the release pull request) and one
   normal day: add, finish, plan, delete, restore.
4. Tell the agent "looks good" or what's wrong.

## 3. Submit the iPhone app for review

In [App Store Connect](https://appstoreconnect.apple.com) → **Apps** → **Finito Daily**:

1. In the sidebar under **iOS App**, click **+** (next to the app's versions) and type the version, e.g. `1.6.0`.
   Skip if the agent already created it.
2. **What's New in This Version:** paste the text the agent gave you (also in
   `docs/release-notes/`). Skip if it's already filled in.
3. **Build:** click **Add Build** and pick the one you tried in TestFlight (same version and
   build number).
4. **Screenshots:** only if the agent says screens changed noticeably. Drag in the files it
   gives you for each size. iPad screenshots are needed too, since the app runs on iPad.
5. **App Review Information → Notes:** only if a new feature needs explaining to a reviewer
   (e.g. "the shared list needs two iCloud accounts"). The agent drafts it when needed.
6. **Version Release:** pick **Manually release this version** so you choose the day, or
   **Automatically release** if you don't mind.
7. Click **Add for Review**, then **Submit to App Review**.

**Done when:** the version shows **Waiting for Review**. Tell the agent: it closes the
milestone, merges `release → dev → main` and starts the next version.

## 4. While in review

- If Apple writes in **App Review** (you get an email), forward or paste the message to the
  agent. It drafts the reply and any fix. Don't upload a new build without telling it: the
  build number has to go up.
- If rejected for metadata only (text, screenshots), fix it on the same page and resubmit; no
  new build.

## 5. Release

- **Manual release:** when it says **Pending Developer Release**, click **Release This Version**.
- Then tell the agent to publish the Mac version: it runs **Actions → Release Mac app** on
  GitHub with the same version. Installed Mac copies offer the update within a day.

**Done when:** the App Store page shows the new version, and the GitHub release
`v<version>` exists.

---

## Once only (setup for the release script)

Do these when the release script (#73) is ready; the agent will ask.

1. **App Store Connect API key for uploads.** App Store Connect → **Users and Access** →
   **Integrations** → **App Store Connect API** → **Team Keys**. If the key used for Mac
   notarisation has the **App Manager** role, nothing to do. Otherwise click **+**, name it
   "Finito release", role **App Manager**, download the `.p8` (only possible once) and keep it
   with the notarisation key. Give the agent the Key ID and Issuer ID, never the file in chat.
2. **CloudKit management token** (lets the script check that Production is up to date). On your
   Mac, run `xcrun cktool save-token --type management`; it opens CloudKit Console to create
   the token and stores it in your keychain.
3. **TestFlight group.** In App Store Connect → Finito Daily → **TestFlight**, make sure there's
   an internal group with you in it, set to get new builds automatically.
