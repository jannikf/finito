# Finito

Read `docs/working-on-issues.md` before starting work on an issue, committing, or touching
versions, milestones or CloudKit. In short:

- Run the whole code flow yourself: commit, push, open pull requests, merge them once `build`
  passes, and carry work `release/x.y.z → dev → main`. Only ask before publishing a Mac release
  or submitting to the App Store / TestFlight. New UI goes to Jannik to try before it's merged.

- A version that has gone to App Store review is finished: never add to its branch, milestone or
  version number. Work goes on the open version's `release/x.y.z` branch (the one with an open
  GitHub milestone); if there's none, start the next version first.
- Before starting, check open pull requests and branches for the same work.
- Commit with the issue number in the subject; close the issue only once the commit is pushed,
  with a comment naming it.
- Anything new saved to CloudKit (record type, field, share) goes into
  `FinitoMacTests/CloudSchemaSeed.swift`, and the schema is seeded and deployed to Production
  before the build goes out.
- `main` and `dev` take pull requests only: `release/x.y.z → dev → main`. Merging into `main`
  doesn't finish a version; only an App Store submission or a closed milestone does.
- The Xcode project is generated: run `xcodegen generate` after adding or removing files.
