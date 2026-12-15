# Release conventions

How inquinity's macOS apps are versioned, built, released and documented. This file is
canonical here, in `inquinity/homebrew-tap`. Each app carries a verbatim copy at
`docs/RELEASING.md` (see [Keeping the copies in step](#keeping-the-copies-in-step)); a project's
`CLAUDE.md` pulls that copy in with `@docs/RELEASING.md`. **Never edit the copy: change this file,
then sync.**

Applies to: desktop-name-manager (dnm), belvedere, sidebar-icons, yatu.

## Per-project values

The rules below are the same everywhere. Only these facts differ.

| | dnm | belvedere | sidebar-icons | yatu |
|---|---|---|---|---|
| Repository | `inquinity/desktop-name-manager` | `inquinity/belvedere` | `inquinity/sidebar-icons` | `inquinity/yatu` |
| Cask | `desktop-name-manager` | `belvedere` | `sidebar-icons` | `yatu` |
| Built with | SwiftPM + `scripts/make-app.sh` | Xcode project | Xcode project | SwiftPM + `scripts/build.sh` |
| Artifact | `dist/<Name>-<v>.zip` | `dist/<Name>-<v>.dmg` | `dist/<Name>-<v>.zip` | `dist/<Name>-<v>.dmg` |
| Dev cask ([Dev track](#dev-track)) | `desktop-name-manager@dev` | `belvedere@dev` | `sidebar-icons@dev` | `yatu@dev` |

## Versions and build numbers

- **Version** is `MAJOR.MINOR.REVISION` (semantic versioning), and `Version.xcconfig` always holds
  the **target**: the version the next release will have. Builds show it, so after 1.2.4 ships,
  development builds say 1.2.5.
  - The `record` stage, the last step of a release, commits the next revision
    (`chore: start 1.2.5`). The build number is unchanged.
  - When scope grows, `just bump minor` or `just bump major` raises the target. It is computed
    from the **latest release tag**, not from the current target, so at 1.2.5 `bump minor` gives
    1.3.0, repeating it changes nothing, and a later `bump major` gives 2.0.0.
  - The target only goes up. `major` is for a breaking change, `minor` for a new capability,
    `revision` for fixes only; the segment is settled by `bump` as scope becomes clear, and
    `just release` releases whatever the file holds.
- **Build number** is an odometer: one integer that **every build adds one to** (`just build` and
  `just release` alike) and that never goes down or resets. It has **no connection to the version**.
  A release is a build, so a release always takes a fresh number.
  - `CURRENT_PROJECT_VERSION` in `Version.xcconfig` is the number the **last release** was given,
    committed in its release commit. Each clone also keeps a count in the git common directory
    (`.git/`), shared by every worktree of the clone, never tracked, untouched by `just clean`.
    The reading is the higher of the two, so a fresh clone never reads below a release, and a build adds
    one to that reading.
  - Two clones count separately, so dev numbers can repeat across clones; the commit shown beside a dev
    build tells them apart. Release numbers are committed on the default branch, so they stay in order.
    Pull before releasing.
- **A release is its tag.** A version is released if and only if its signed tag `v<version>` exists.
  The release's build number is the one in the tagged commit (`git show v1.2.4:Version.xcconfig`), whose
  subject is `Release 1.2.4 build 84`. The highest build number seen for a version is not that: it may
  be a later dev build. A build that shows a commit is a dev build; a release build shows none.
  A `dev-<v>-<n>` tag marks a published dev build (see [Dev track](#dev-track)) and is never a
  release; release tags are found with `v[0-9]*` patterns, which it does not match.
- **Source of truth** is `Version.xcconfig` at the repository root:

  ```
  MARKETING_VERSION = 0.5.1
  CURRENT_PROJECT_VERSION = 70
  ```

  `scripts/ver` prints the version and `scripts/build-num` prints the build number. Nothing else
  stores either: no `VERSION` file, no value in a `.pbxproj`, no copy in docs.
- **Display** is `a.b.c build d`, always with the word `build`. A release shows `0.5.1 build 70`; a
  dev build shows `0.5.1 build 72 · 1a2b3c4+`, where `+` means uncommitted changes. Never
  `a.b.c (d)`. Dev builds must show the build number. Release builds may, and do: the CLI's
  `--version`, the About box, and `just version`.
- **Info.plist:** `CFBundleShortVersionString` is `a.b.c`; `CFBundleVersion` is the build number,
  always a whole number. The binary carries the commit it was built from.

## Layout and tasks

- **`scripts/`** holds every script the project authors. **`dist/`** holds finished artifacts and
  **`build.noindex/`** holds build output and scratch; both are git-ignored, and
  `.noindex` keeps Spotlight and Time Machine out. Nothing builds into `.build/` or `build/`.
- **`justfile`** is the one interface; every recipe also works by calling its script directly.
  Every project provides:

  | Recipe | Does |
  |---|---|
  | `just build` | dev build, stamped with the build id |
  | `just test` | unit and script tests |
  | `just lint` | shellcheck every script |
  | `just dead-code` | unused-code scan with outskirts (see [Dead code](#dead-code)) |
  | `just version` | print `a.b.c build d` |
  | `just clean` | remove build output; keeps `dist/` |
  | `just notes` | preview the composed release notes |
  | `just bump <minor\|major>` | raise the target version above the latest release (above) |
  | `just release` | prepare a release of the target version (below) |
  | `just publish [stage] [--go]` | run release stages (below) |

- **Scripts:** bash, `set -euo pipefail`, repository-relative, `--help`, shellcheck-clean (a
  `.shellcheckrc` may disable a check project-wide, with a comment saying why; the colour palette every
  script declares needs `SC2034` off). Anything
  that changes something outside the machine is a **dry run unless `--go`** is passed.

## Release notes

- Notes accumulate in `docs/release-notes/UNRELEASED.md`, **in the same commit as the change** a
  reader would notice. Reader value only: no internal housekeeping, no declined work.
- There is no `CHANGELOG.md`. The record is one file per version, `docs/release-notes/<v>.md`; it
  is also the GitHub Release body.
- `just release` refuses to start if the notes will not compose, moves `UNRELEASED.md` to `<v>.md`,
  and resets the stub.

## Releasing

1. **`just release`** requires a clean tree, composable notes, and a target version above the
   latest `v*` tag. It takes the next build number (the odometer plus one), composes the notes, makes the commit `Release <v> build <n>` (that exact
   subject), makes the signed annotated tag `v<v>`, then dry-runs the checks. It builds and
   pushes nothing.
2. **`just publish <stage>`** runs one stage, in order; each is safe to re-run:

   | Stage | Does | Needs `--go` |
   |---|---|---|
   | `check` | clean tree, signed tag on HEAD, version matches, tests, lint, dead-code scan, conventions current, notes exist | |
   | `build` | release build **from the tagged commit**; signature, entitlement and no-path-leak checks; artifact and SHA-256 | |
   | `notarize` | submit to Apple, wait, staple | |
   | `verify` | open a quarantined copy as another Mac would; Gatekeeper accepts it | |
   | `push` | push `main` and the tag; refuses a tag that fails `git tag -v` | yes |
   | `draft` | create the GitHub Release as a draft, artifact attached | yes |
   | `publish` | make the draft public | yes |
   | `cask` | bump the cask in the tap, test it, commit `<cask> <v>` | yes |
   | `record` | commit the next revision as the new target (`chore: start <next>`) | |

3. **Rules that stand behind the stages:**
   - The artifact must be built from the commit being tagged; the build id in the binary is
     compared to `HEAD`.
   - Every `gh` call pins `--repo` and `--verify-tag`. Nothing is inferred from remotes.
   - The cask's `sha256` comes from the asset **downloaded back from the release**, never from the
     local file: re-notarizing changes it.
   - Pushing the tap is a separate, explicit approval from publishing the release.
   - Run `cask` before `record`. Both read the target in `Version.xcconfig`, and `record` moves it to
     the next revision, after which `cask` would bump the cask to a version that does not exist.
   - Homebrew's strict audit flags a cask whose release is a GitHub pre-release. A project that marks
     its releases as pre-releases (before 1.0.0) is listed as `"all"` in the tap's
     `audit_exceptions/github_prerelease_allowlist.json`, and the `cask` stage's audit, which runs in a
     throwaway tap, is given a copy of that folder and of every cask in the tap: brew fails a tap whose
     allowlist names a cask it does not have. A stage that copies no allowlist must copy every
     cask before it starts copying the allowlist or its project gets a `@dev` cask (every project's stage
     copies both today). Brew fails an `"all"` entry whose release is **not** a
     pre-release, so list a cask that way only while its releases are pre-releases, and remove the entry
     at 1.0.0. A `@dev` cask, which points at a pre-release or a full release in turn, is listed as
     `"any"`, the value that accepts both (see [Dev track](#dev-track)).
   - The default `:github_releases` livecheck skips pre-releases, so a cask of a pre-release project
     uses a `livecheck` block that takes every published release.
   - Never build, notarize or publish without an explicit go-ahead.
   - `check` warns, and does not fail, when the notes mark a breaking change but the target is
     only a revision, or when a `minor` target holds only fixes.
4. **Credentials** are `SIGNING_IDENTITY` and `NOTARY_PROFILE`, read one way: `scripts/local-secret`.
   It takes the environment variable of that name, then the same name in the git-ignored
   `Secrets.xcconfig` at the repository root, and, for the signing identity alone, the keychain's only
   "Developer ID Application" identity (several or none is an error, never a guess).
   - **No default.** Neither value appears in a tracked file, so a script that cannot find one stops and
     names the setting. A default would publish the notary profile's name in a public repository.
   - Values are never printed or logged: an error names a setting and never its value, and
     `local-secret` refuses to run under `set -x`.
   - A project ships `Secrets.xcconfig.example` with the names and placeholders, and git-ignores
     `Secrets.xcconfig`. No secret is committed.

## Dev track

The tap has two tracks for each app. A Mac is on one or the other, never both.

- **Release track**, the `<cask>` cask: releases only. Nothing on the dev track changes it.
- **Dev track**, the `<cask>@dev` cask: whichever is newer, the latest release or the latest
  published dev build. A dev build updates only `@dev`; a release updates both casks, so dev-track
  Macs move on to the release when it is the newest thing published.

**Status (2026-12-13):** all four projects implement the dev track (each says so under
[Project differences](#project-differences)), and the tap has `belvedere@dev`, `desktop-name-manager@dev`,
`sidebar-icons@dev` and `yatu@dev`. `scripts/build-num` does not yet read `dev-` tags (see the last rule
below). Each project's `cask` stage audits in a throwaway tap that holds every cask and the allowlist (see
the allowlist rule above).

A **published dev build** is signed and notarized like a release and published as a public GitHub
**pre-release**. What differs from a release:

| | Release | Published dev build |
|---|---|---|
| Tag (signed, annotated) | `v2.4.0` | `dev-2.4.0-41`: target version, build number |
| GitHub Release | full release, marked Latest | pre-release, never Latest (`--prerelease --latest=false`) |
| Artifact | `<Name>-2.4.0.<ext>` | `<Name>-2.4.0-41.<ext>` |
| Shows | `2.4.0 build 44` | `2.4.0 build 41 · 1a2b3c4`, like any dev build |
| Commit | `Release 2.4.0 build 44` on the default branch | none; any pushed commit, so a fix branch can be tried before it merges |
| `Version.xcconfig` | records the build number | untouched |
| Notes | `UNRELEASED.md` moves to `<v>.md` | composed from `UNRELEASED.md`, which stays |
| Casks written | `<cask>` and `<cask>@dev` | `<cask>@dev` only |

1. **`just release --dev`** requires a clean tree and composable notes. It takes the next build
   number (the odometer plus one) and makes the signed annotated tag `dev-<v>-<n>` on `HEAD`. It
   makes no commit, builds nothing and pushes nothing.
2. **`just publish <stage> --dev`** runs the same stages, in the same order, with these differences:

   | Stage | With `--dev` |
   |---|---|
   | `check` | the signed `dev-<v>-<n>` tag on `HEAD` instead of `v<v>`; otherwise as for a release |
   | `build` | signed and notarized like a release, but stamped as a dev build (the commit); artifact named with the build number |
   | `notarize`, `verify` | as for a release |
   | `push` | pushes the tag only, never the default branch |
   | `draft` | creates the draft as a pre-release, not Latest |
   | `publish` | makes it public, still a pre-release |
   | `cask` | writes `<cask>@dev` only |
   | `record` | not used: the target version does not move |

3. **Rules that stand behind the dev track:**
   - The `@dev` cask's version is `<v>,<n>`, for a dev build and a release alike. Homebrew upgrades a
     cask when its version changes, so without the build number a dev build of 2.4.0 and the 2.4.0
     release would look the same, and dev-track Macs would never move to the release. The release
     cask's version stays `<v>`.
   - The release `cask` stage also writes `<cask>@dev` to the release, in the same tap commit. It
     never moves `@dev` to a lower build number: if `@dev` holds a higher one, it says so and leaves it.
   - Each cask has `conflicts_with` naming the other. Both install the same app with the same bundle
     identifier, so its settings carry across a switch of track. Switching is an uninstall without
     `zap`, then an install.
   - `@dev` is listed as `"any"` in `audit_exceptions/github_prerelease_allowlist.json`, because it
     points at a pre-release or a full release in turn. Its `livecheck` is `skip`: a release's tag carries
     no build number, so no livecheck can produce `<v>,<n>`; the release stages write the cask.
   - `@dev`'s `url` line has two forms, and the `cask` stage writes the one that fits:
     `.../download/v#{version.csv.first}/<Name>-#{version.csv.first}.<ext>` for a release and
     `.../download/dev-#{version.csv.first}-#{version.csv.second}/<Name>-#{version.csv.first}-#{version.csv.second}.<ext>`
     for a dev build. Both interpolate the version: brew's audit treats a literal URL as unversioned and
     then demands `sha256 :no_check`.
   - The release cask is written only by a release's `cask` stage; its `:github_latest` livecheck and
     the tap README's version badges skip pre-releases. A project whose releases are themselves
     pre-releases (before 1.0.0) has a release-cask `livecheck` that takes every published release, so
     its pattern must match `v` tags only, or it would report dev builds.
   - A published dev build is public: its artifact, its listing as a pre-release on the Releases page
     and in the releases feed, its tag and commit. People who watch the repository for releases may be
     notified.
   - The odometer reading is meant to include the highest `dev-*-<n>` tag, so a dev build published
     from one clone is never renumbered by another. Until `scripts/build-num` does that, publish dev
     builds and releases from one clone (its worktrees share the count).

On a Mac that should follow the dev track:

```bash
brew update
brew uninstall --cask <cask>
brew install --cask inquinity/tap/<cask>@dev
```

`brew update` comes first because Homebrew refreshes its copy of the tap only about once a day, and
`brew install` does not always refresh it: an install soon after a cask stage can read the previous
`@dev` cask and install the build before (this happened on 2026-12-14, when `belvedere@dev` installed
2.3.0 build 37 instead of 2.3.1 build 42). If it does, `brew update` then `brew upgrade --cask
<cask>@dev` brings the right one. After that, `brew upgrade` brings whichever is newest. Back to releases only:
`brew uninstall --cask <cask>@dev`, then `brew install --cask inquinity/tap/<cask>`.

## Dead code

- The tool is **[outskirts](https://github.com/tiny-earth-moon/outskirts)**, a fork of Periphery;
  Periphery is no longer used. It is a Homebrew-installed prerequisite, like `just`
  (`brew install tiny-earth-moon/tap/outskirts`). Every scan passes `--disable-update-check`, so it makes
  no network call.
- **Config** is `.outskirts.yml` at the repository root (outskirts also reads a `.periphery.yml`, but
  projects are migrated to the new name). Check it with `outskirts config check`. Project-specific
  choices, such as `retain_objc_accessible` or `retain_files`, stay there with a comment saying why.
- **Baseline** is `docs/dead-code-baseline.txt`, written and read by outskirts itself
  (`--write-baseline`, `--baseline`), not edited by hand. A finding in the baseline is known and
  reviewed; a **new** one fails `just dead-code` and is investigated like a failing test. When a
  finding goes away, prune it with `--prune-baseline`.
- **`just dead-code`** runs a scan with `--strict` and the baseline; build output stays in
  `build.noindex/`. It is a `publish check` gate and must stay clean. A SwiftPM project lets outskirts
  build (`--build-system native --scratch-path build.noindex`); an Xcode project is built by the script
  into `build.noindex/DerivedData-scan` and scanned with `--skip-build --index-store-path`.
- A finding that is a false positive and belongs to one declaration may instead carry an
  `// outskirts:ignore - <reason>` comment on that declaration; the reason sits next to the code. Use the
  baseline for everything else.
- **Notes** on why a finding is accepted live in `docs/dead-code-notes.md`, in prose and dated, not
  in the baseline file. Add a note when you baseline a finding that is not obviously a false
  positive, and keep it when the finding goes away if the reasoning is still useful.
- outskirts also reports unused imports, unused parameters and unused String Catalog keys, which
  Periphery did not; each project's first scan is triaged once, and what is accepted goes in the
  baseline.

## Cleanup before release

Clean up as much as is reasonable **before** a release, not after it. A known defect that ships is one
users now have, and a warning nobody reads today hides the one that matters next month. The rule is *fix
it, or write down why it stays*; it is never *leave it*.

- **Compiler warnings:** a release build has none. A warning that cannot reasonably be fixed (it comes
  from a vendored library, or the replacement API does not exist yet) is recorded with its reason and
  the date in `docs/dead-code-notes.md`, under a *Warnings* heading, and nothing else is let through.
  Tooling notices that the project cannot act on may be filtered by name; the filter is written down
  where it is applied.
- **Dead code:** `just dead-code` is clean, as the *Dead code* section requires.
- **Documentation:** what the docs name still exists and still does what they say: scripts, recipes,
  example files, settings, version numbers. Check the docs against the tree before a release and fix or
  remove what no longer holds. A stale claim is a defect (*Documentation is part of the change*).
- **Stray builds:** an app built into a temporary folder stays registered with macOS and can answer an
  Open With, a Spotlight search or a Quick Look request in place of the build under test. Unregister
  strays before hand-testing, and say which build is under test by its About string.
- **What "reasonable" means:** mechanical, behaviour-preserving cleanup is done now. A fix that changes
  behaviour is its own change, tested on its own, and does not ride along with a release; if it waits,
  it is listed in the roadmap with the reason. Cleanup never widens a release's scope to avoid a
  note.
- **Checking:** the `check` stage enforces the parts that a script can check. A part with no check yet
  is still the rule and is done by hand; when a project adds a check for it, that check joins `check`.

## Commits and tags

- Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`, `refactor:`, `release:`); imperative
  mood; subject 72 characters or fewer. The one fixed form is the release commit above.
- Every commit and every tag is **signed** (SSH, from the maintainer's git config). Anything that
  recreates commits drops signatures unless told not to: pass `-S`, then check that
  `git log --format=%G?` shows only `G`. History that predates this rule is never rewritten.
- Never rebase a published branch. Work on a branch and merge.
- Public repositories: refer to other projects' issues by full URL, never a bare `#123`.

## Documentation is part of the change

If a change makes a documented claim false, correcting it is part of that change, in the same
commit: README, samples, the manual-test checklist, release notes, and comments that tell a reader
what to expect.

## Keeping the copies in step

- This file and these helpers are copied unchanged into each project: `docs/RELEASING.md` (this
  file), `scripts/ver`, `scripts/build-num`, `scripts/build-id` (the display pattern above),
  `scripts/bump-version.sh` (`just bump`, the release's build number and the `record` stage),
  `scripts/compose-release-notes.sh` (the justfile passes the app's name with `--name`),
  `scripts/local-secret` (the credentials lookup above) and
  `scripts/conventions-check` (the hash check `just lint` and `publish check` run).
- The helpers are tested in this repository: run `tests/helpers-test.sh` after changing any of them
  or the sync script.
- `scripts/sync-conventions.sh` in this repository copies them out; with `--check` it reports
  drift and writes nothing.
- Each copy ends with a `conventions-sha256` line over its own content, so a local edit is
  detectable without this repository present.

## Project differences

The rules are the same everywhere; these are the places a project's stage list or layout differs.

- **dnm** has a `reinstall` stage after `cask` (it puts the cask back on this Mac) and a gate record per
  release in `specs/005-packaging-and-release/releases/`, which `record` appends to.
  It implements the [Dev track](#dev-track) (spec 005 `amendment-dev-track.md`): a dev build is stamped
  `scripts/build-stamp.sh --dev-build <n>` and keeps the release bundle ID, its zip is
  `desktop-name-manager-<v>-<n>-arm64.zip`, and it has no gate record. Its casks are rendered from templates in
  `packaging/`. `reinstall` puts back whichever cask the `cask` stage removed, so it never switches a Mac's track.
- **yatu** builds with `scripts/build.sh`, and its `notarize` stage runs `scripts/notarize.sh` and then
  `scripts/package.sh` (the DMG and `SHA256SUMS`), so one stage covers the app and the image.
  It implements the [Dev track](#dev-track): `scripts/build.sh --release --dev` stamps the bundle's
  `YatuBuildKind` as `dev`, and `scripts/package.sh --build <n>` names the image `Yatu-<v>-<n>.dmg`.
- **belvedere** keeps its scripts in `scripts/` beside upstream's tooling (`bench/`, `bundle-*.py`, `editor-bundle/`, ...)
  because it syncs from upstream by cherry-picking; our file names must not reuse upstream's, and a clash shows up
  as a conflict. Its `build` stage runs `scripts/build.sh --release`, which also notarizes and staples the app and the
  DMG, so `notarize` only checks the tickets. Its merge commits use the type of the change like any other commit, and work that comes from or is solely about upstream (a sync merge, an upstream pick) carries the scope `(upstream)`, as in `chore(upstream): sync through <commit>` (decided 2026-12-09; it replaced the `Fork:` / `Sync:` prefixes of 2026-11-30, which hid the type, and the merges made under them stay as they are). Its stray builds are cleared with `scripts/clean-app-registrations.sh` (a dry run unless `--apply`).
  It implements the [Dev track](#dev-track): `just release --dev`, `just publish <stage> --dev`, and a
  release `cask` stage that writes `belvedere@dev` too.
- **sidebar-icons** is an Xcode project: dev builds pass `CURRENT_PROJECT_VERSION` and `SI_BUILD_COMMIT` on the
  command line, so `Version.xcconfig` is never edited by a build.
  Its releases are GitHub pre-releases until 1.0.0, so it is on the tap's pre-release allowlist and its cask
  has the `livecheck` block described above. dnm, yatu and belvedere publish full releases and are not.
  It implements the [Dev track](#dev-track): a dev build's Release configuration is given the tag's build
  number and `SI_BUILD_COMMIT`, and its zip is `sidebar-icons-<v>-<n>.zip`. Until 1.0.0 a release is a
  pre-release too, so what tells the tracks apart is the `v` tag, which its release cask's `livecheck` matches.
