# Working on issues and releases

How a piece of work gets from a GitHub issue into a release, and the checks that keep it out of
a version that has already shipped.

## Who decides what

The agent working on Finito runs the whole code flow on its own, without asking: commits,
pushes, pull requests, merging them once `build` passes, `release/x.y.z → dev → main`, closing
issues and keeping milestones right.

Jannik decides two things, and only those:

- **A Mac release:** publishing a new version of the Mac app on GitHub.
- **An App Store submission:** sending a version to App Store review (or a build to TestFlight).
  Submitting locks that version; see below.

New UI still goes to Jannik to try on a device before it's merged.

## The one rule

**A version that has gone to App Store review is finished.** From then on nothing is added to its
branch, its milestone or its version number. New work, however small, goes into the next version.

A version is finished once either of these is true:

- a build of it has been submitted for App Store review (or released),
- its GitHub milestone is closed.

Two things that *don't* finish a version:

- **TestFlight betas.** A beta is an early look, and more can still go in.
- **Merging into `main`.** Work goes `dev → main` whenever it's ready, often several times while
  a version is still open (1.4.0 did, with #43, #46 and #48). `main` is the latest finished work,
  not the latest release.

## Before starting any work

1. **Find the open version.** It's the one with an open milestone:

   ```sh
   gh api repos/jannikf/finito/milestones --jq '.[] | "\(.title) \(.state)"'
   ```

   Work happens on that version's `release/x.y.z` branch. If the newest version has shipped and
   there's no next one yet, start it first (see *Starting a version*), then do the work.
2. **Check you're on its branch, up to date:** `git switch release/x.y.z && git pull`.
3. **Check nobody is already on it.** Look for an open pull request touching the same files or
   issue (`gh pr list`), and for another branch with the fix. Two fixes for one bug conflict later.
4. **Make sure the issue has the open version's milestone.** An issue without one, or with a
   shipped version's, gets moved to the open version.

## While working

- Commit on `release/x.y.z`, one commit per issue where possible, with the issue number in the
  subject: `A calendar for the plan button (#49)`.
- Anything that adds or changes what syncs (a record type, a field, a share) also updates
  `FinitoMacTests/CloudSchemaSeed.swift`. The seed must cover **every** type the app saves
  to CloudKit: the `SyncedRecord` types *and* `cloudkit.share` for shared lists, not just one
  file's worth. See *CloudKit schema* below.
- UI changes are handed over to try on a device before long test runs, and before committing.

## Finishing an issue

1. The commit is pushed to `release/x.y.z`.
2. The issue is closed with a comment naming the commit, as **completed**. Issues that won't be
   done are closed as **not planned**.
3. The issue keeps the milestone of the version it shipped in.

An issue is closed only when its work is pushed, never on a promise or on an unpushed commit.

## Starting a version

Do this as soon as the previous version is submitted, so there's never a moment with nowhere to
put new work.

1. Branch `release/x.y.z` from the latest shipped code (`origin/dev`, or the previous release
   branch if it has nothing `dev` lacks) and push it.
2. In `project.yml`, set `MARKETING_VERSION` to the new version and `CURRENT_PROJECT_VERSION`
   to `1`. Each upload of the version raises the build number by one; it starts again at 1 for
   the next version.
3. Create the milestone and close the old one:

   ```sh
   gh api repos/jannikf/finito/milestones -f title=x.y.z
   gh api -X PATCH repos/jannikf/finito/milestones/<old number> -f state=closed
   ```

4. Move the old milestone's still-open issues to the new one.

Version numbers: a new feature means the next minor version (1.5.0 after 1.4.0). A fix for the
version in the App Store, with nothing else in it, is a patch version (1.4.1), branched from the
commit the shipped build was made from (its "Raise the build number" commit), not from `main`,
which may already hold the next version's work.

## Releasing a version

1. Every issue in its milestone is closed, or moved to the next version.
2. **CloudKit schema:** run the seed against Development, then deploy the schema to Production in
   the CloudKit Console. Do this *before* the build goes to testers or review: a release build
   can't save a type or field that Production doesn't have.
3. Pull request `release/x.y.z → dev`, then `dev → main` (both are protected: pull request and a
   passing `build` check, no direct pushes).
4. **Mac release notes:** write `docs/release-notes/mac-x.y.z.md` for people using Finito, in the
   style of the earlier ones: one line per change they'll notice, no pull requests or CI and
   guide changes. The release workflow refuses to run without it and puts it on the release page.
5. Upload the build, submit it, then start the next version straight away. Jannik's own steps
   (CloudKit deploy, TestFlight check, App Store Connect) are in
   [app-store-guide.md](app-store-guide.md).

## CloudKit schema

Development learns a record type or field only when something saves it there, and only what's
in Development can be deployed to Production. The seed saves one of everything:

```sh
TEST_RUNNER_FINITO_SEED_SCHEMA=1 xcodebuild test -scheme FinitoMac \
  -destination 'platform=macOS' -only-testing:FinitoMacTests/CloudSchemaSeed
```

It runs in the Debug Mac app, signed in to this Mac's iCloud account, and cleans up after itself.
Don't seed by running the Debug Mac app and adding tasks by hand: it shares `finito.json` with
the released Mac app, so test data can end up in Production.

Things that need a seed and a schema deploy:

- a new `SyncedRecord` type, or a new field on one,
- anything new saved to CloudKit outside `SyncedRecord` (shares, subscriptions' record types).
