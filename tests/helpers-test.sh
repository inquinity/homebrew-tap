#!/usr/bin/env bash
#
# Tests for the synced helpers in conventions/scripts/ and for scripts/sync-conventions.sh, in throwaway git
# repositories (no real project is touched). Run it after changing any of them.
#
# Usage: tests/helpers-test.sh [--help]

# The full colour palette is declared in every script by convention; not every script uses every colour.
# shellcheck disable=SC2034
set -euo pipefail

# Define color codes for terminal output
COLOR_GREEN="\e[32m"         # Used for success messages and instructions
COLOR_RED="\e[31m"           # Used for error messages and warnings
COLOR_YELLOW="\e[33m"        # Used for help text, lists, and informational content
COLOR_MAGENTA="\e[35m"       # Available for general use
COLOR_CYAN="\e[36m"          # Available for general use
COLOR_BLUE="\e[34m"          # Available for general use; does not show on screen well
COLOR_BRIGHTYELLOW="\e[93m"  # Used for highlighting important actions and status
COLOR_RESET="\e[0m"          # Used to reset color formatting

# Function to print colored output
print_colored() {
    local color=$1
    local message=$2
    printf "%b%s%b\n" "$color" "$message" "$COLOR_RESET"
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    print_colored "$COLOR_YELLOW" "Usage: tests/helpers-test.sh"
    exit 0
fi

tap_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT
failures=0
checks=0

# Compare an actual value with the expected one.
expect() {
    local description=$1 expected=$2 actual=$3
    checks=$((checks + 1))
    if [[ "$actual" == "$expected" ]]; then
        print_colored "$COLOR_GREEN" "  ok    ${description}"
    else
        print_colored "$COLOR_RED" "  FAIL  ${description}: expected [${expected}], got [${actual}]"
        failures=$((failures + 1))
    fi
}

# Expect a command to succeed (0) or fail (non-zero).
expect_status() {
    local description=$1 wanted=$2 status=0
    shift 2
    "$@" >/dev/null 2>&1 || status=$?
    if [[ "$wanted" == "pass" && $status -eq 0 ]] || [[ "$wanted" == "fail" && $status -ne 0 ]]; then
        checks=$((checks + 1))
        print_colored "$COLOR_GREEN" "  ok    ${description}"
    else
        checks=$((checks + 1))
        print_colored "$COLOR_RED" "  FAIL  ${description}: wanted ${wanted}, exit status ${status}"
        failures=$((failures + 1))
    fi
}

# A project repository with the helpers synced in, a release tag and a clean tree.
make_project() {
    local project="${workspace}/$1"
    mkdir -p "$project"
    git -C "$project" init -q
    printf 'MARKETING_VERSION = 1.2.5\nCURRENT_PROJECT_VERSION = 69\n' >"${project}/Version.xcconfig"
    printf 'build.noindex/\n' >"${project}/.gitignore"
    "${tap_root}/scripts/sync-conventions.sh" --quiet --project-dir "$project" >/dev/null
    project_git "$project" add -A
    project_git "$project" commit -qm "base"
    project_git "$project" tag -a v1.2.4 -m "1.2.4"
    printf '%s' "$project"
}

project_git() {
    local project=$1
    shift
    git -C "$project" -c commit.gpgsign=false -c tag.gpgsign=false -c user.name=test -c user.email=test@example.invalid "$@"
}

print_colored "$COLOR_CYAN" "ver and build-num"
project="$(make_project alpha)"
expect "ver prints the target version" "1.2.5" "$("${project}/scripts/ver")"
expect "build-num prints the release build number" "69" "$("${project}/scripts/build-num")"

print_colored "$COLOR_CYAN" "bump-version.sh: target version"
"${project}/scripts/bump-version.sh" minor >/dev/null 2>&1
expect "minor from 1.2.4 gives 1.3.0, not 1.4.0" "1.3.0" "$("${project}/scripts/ver")"
"${project}/scripts/bump-version.sh" minor >/dev/null 2>&1
expect "a second minor changes nothing" "1.3.0" "$("${project}/scripts/ver")"
"${project}/scripts/bump-version.sh" revision >/dev/null 2>&1
expect "revision never lowers the target" "1.3.0" "$("${project}/scripts/ver")"
"${project}/scripts/bump-version.sh" major >/dev/null 2>&1
expect "major gives 2.0.0 from the latest release" "2.0.0" "$("${project}/scripts/ver")"
expect_status "an unknown segment is refused" fail "${project}/scripts/bump-version.sh" sideways

print_colored "$COLOR_CYAN" "bump-version.sh: build number"
expect "build adds one and prints it" "70" "$("${project}/scripts/bump-version.sh" build 2>/dev/null)"
expect "the number is stored" "70" "$("${project}/scripts/build-num")"
expect "the target is untouched by a build bump" "2.0.0" "$("${project}/scripts/ver")"

print_colored "$COLOR_CYAN" "bump-version.sh: after a release"
project_git "$project" commit -qam "Release 2.0.0 build 70"
project_git "$project" tag -a v2.0.0 -m "2.0.0"
expect "the release tag holds the release's build number" "CURRENT_PROJECT_VERSION = 70" \
    "$(git -C "$project" show v2.0.0:Version.xcconfig | grep CURRENT_PROJECT_VERSION)"
"${project}/scripts/bump-version.sh" revision >/dev/null 2>&1
expect "revision after releasing 2.0.0 starts 2.0.1" "2.0.1" "$("${project}/scripts/ver")"
project_git "$project" commit -qam "chore: start 2.0.1"

print_colored "$COLOR_CYAN" "build-id"
expect "a release build shows version and build" "2.0.1 build 70" "$("${project}/scripts/build-id" --release)"
expect "a release build number is the committed one" "70" "$("${project}/scripts/build-id" --release --number)"
commit="$(git -C "$project" rev-parse --short=7 HEAD)"
expect "a dev build reads the odometer and shows the commit" "2.0.1 build 70 · ${commit}" "$("${project}/scripts/build-id")"
expect "counting a build adds one" "71" "$("${project}/scripts/build-id" --bump --number)"
expect "the reading stays until the next build" "71" "$("${project}/scripts/build-id" --number)"
expect "the next build adds one more" "72" "$("${project}/scripts/build-id" --bump --number)"
expect "--commit prints the commit alone" "$commit" "$("${project}/scripts/build-id" --commit)"
printf '\n' >>"${project}/Version.xcconfig"
expect "uncommitted changes add +" "${commit}+" "$("${project}/scripts/build-id" --commit)"
project_git "$project" checkout -q -- Version.xcconfig
expect_status "--release with --bump is refused" fail "${project}/scripts/build-id" --release --bump
worktree="${workspace}/alpha-worktree"
project_git "$project" worktree add -q "$worktree" -b side
expect "a build in a worktree counts on the clone's odometer" "73" "$("${worktree}/scripts/build-id" --bump --number)"
expect "the clone sees the worktree's build" "73" "$("${project}/scripts/build-id" --number)"
reading_before_race="$("${project}/scripts/build-id" --number)"
for racer in 1 2 3 4 5 6; do
    "${project}/scripts/build-id" --bump --number >"${workspace}/race-${racer}" 2>/dev/null &
done
wait
expect "six simultaneous builds get six different numbers" "6" "$(cat "${workspace}"/race-? | sort -u | wc -l | tr -d ' ')"
expect "and the odometer moved by exactly six" "$((reading_before_race + 6))" "$("${project}/scripts/build-id" --number)"
expect "no lock is left behind" "no" "$([[ -d "$(git -C "$project" rev-parse --path-format=absolute --git-common-dir)/build-odometer.lock" ]] && echo yes || echo no)"
rm "$(git -C "$project" rev-parse --path-format=absolute --git-common-dir)/build-odometer"
expect "a lost count falls back to the committed number" "70" "$("${project}/scripts/build-id" --number)"
expect "and counting continues from it" "71" "$("${project}/scripts/build-id" --bump --number)"
expect "a release takes the next reading and commits it" "72" "$("${project}/scripts/bump-version.sh" build 2>/dev/null)"
expect "the committed number is that reading" "72" "$("${project}/scripts/build-num")"
expect "the version is untouched by it" "2.0.1" "$("${project}/scripts/ver")"
expect "the next dev build goes on from the release number" "73" "$("${project}/scripts/build-id" --bump --number)"

print_colored "$COLOR_CYAN" "compose-release-notes.sh"
mkdir -p "${project}/docs/release-notes"
compose="${project}/scripts/compose-release-notes.sh"
"$compose" --stub >"${project}/docs/release-notes/UNRELEASED.md" 2>/dev/null
expect_status "the empty stub is refused" fail "$compose" --check
expect "the stub starts with its heading" "# Unreleased" "$(head -n 1 "${project}/docs/release-notes/UNRELEASED.md")"
printf '\n- **Faster start.** Opens in half the time.\n' >>"${project}/docs/release-notes/UNRELEASED.md"
sed -i '' '/_(nothing yet)_/d' "${project}/docs/release-notes/UNRELEASED.md"
expect_status "notes with a bullet pass" pass "$compose" --check
expect "the heading uses the name given" "# Alpha App 2.0.1" "$("$compose" --version 2.0.1 --name "Alpha App" 2>/dev/null | head -n 1)"
expect "the comment is dropped from the notes" "0" "$("$compose" --version 2.0.1 --name "Alpha App" 2>/dev/null | grep -c '<!--' || true)"
expect_status "--name is required with --version" fail "$compose" --version 2.0.1
expect_status "a malformed version is refused" fail "$compose" --version 2.0 --name X
printf '\n## New in this release\n' >>"${project}/docs/release-notes/UNRELEASED.md"
expect_status "a second 'New in this release' heading is refused" fail "$compose" --check

print_colored "$COLOR_CYAN" "local-secret"
secret_tool="${project}/scripts/local-secret"
secrets_sample="${workspace}/Secrets.sample.xcconfig"
printf '// a comment\nNOTARY_PROFILE = work-profile // trailing comment\nQUOTED = "two words"\nEMPTY =\nTWICE = first\nTWICE = second\n' >"$secrets_sample"
expect "a value comes from the settings file, without its trailing comment" "work-profile" "$("$secret_tool" --file "$secrets_sample" NOTARY_PROFILE)"
expect "double quotes are removed" "two words" "$("$secret_tool" --file "$secrets_sample" QUOTED)"
expect "the last assignment wins, as in Xcode" "second" "$("$secret_tool" --file "$secrets_sample" TWICE)"
expect "the environment wins over the file" "from-env" "$(NOTARY_PROFILE=from-env "$secret_tool" --file "$secrets_sample" NOTARY_PROFILE)"
expect_status "an empty value counts as not set" fail "$secret_tool" --file "$secrets_sample" EMPTY
expect_status "a missing setting fails" fail "$secret_tool" --file "$secrets_sample" ABSENT
expect_status "a missing file is not an error for the environment" pass env ONLY_ENV=x "$secret_tool" --file "${workspace}/no-such-file" ONLY_ENV
expect "a missing setting is named in the error" "local-secret: ABSENT is not set: put it in the environment or in Secrets.xcconfig (see Secrets.xcconfig.example)" \
    "$("$secret_tool" --file "$secrets_sample" ABSENT 2>&1 || true)"
expect "an error never carries a value" "0" "$(SECRET_PROBE=hunter2 "$secret_tool" --file "$secrets_sample" ABSENT 2>&1 | grep -c hunter2 || true)"
expect_status "a lower-case name is refused" fail "$secret_tool" --file "$secrets_sample" not_a_name
expect_status "a name with a pattern character is refused" fail "$secret_tool" --file "$secrets_sample" 'A.*'
expect_status "two names are refused" fail "$secret_tool" --file "$secrets_sample" ONE TWO
expect_status "no name is refused" fail "$secret_tool" --file "$secrets_sample"
expect_status "tracing is refused" fail bash -x "$secret_tool" --file "$secrets_sample" QUOTED
expect "a traced run prints no value" "0" "$(bash -x "$secret_tool" --file "$secrets_sample" QUOTED 2>&1 | grep -c 'two words' || true)"
fake_keychain="${workspace}/fake-keychain"
mkdir -p "$fake_keychain"
write_fake_security() {
    printf '#!/bin/sh\nprintf "%%s\\n" "$@" >/dev/null\ncat <<LIST\n%s\nLIST\n' "$1" >"${fake_keychain}/security"
    chmod +x "${fake_keychain}/security"
}
write_fake_security '  1) AAAA "Developer ID Application: Example Co (TEAM123456)"'
expect "the only Developer ID identity is found in the keychain" "Developer ID Application: Example Co (TEAM123456)" \
    "$(PATH="${fake_keychain}:$PATH" "$secret_tool" --file "${workspace}/no-such-file" --signing-identity)"
expect "SIGNING_IDENTITY in the environment wins over the keychain" "Chosen" \
    "$(SIGNING_IDENTITY=Chosen PATH="${fake_keychain}:$PATH" "$secret_tool" --file "${workspace}/no-such-file" --signing-identity)"
write_fake_security '  1) AAAA "Developer ID Application: One (T1)"
  2) BBBB "Developer ID Application: Two (T2)"'
expect_status "two Developer ID identities are not guessed between" fail env PATH="${fake_keychain}:$PATH" "$secret_tool" --file "${workspace}/no-such-file" --signing-identity
expect "and the error says how many, not which" "local-secret: SIGNING_IDENTITY is not set, and the keychain holds 2 Developer ID Application identities: set the one to use in the environment or in Secrets.xcconfig" \
    "$(PATH="${fake_keychain}:$PATH" "$secret_tool" --file "${workspace}/no-such-file" --signing-identity 2>&1 || true)"
write_fake_security '  1) AAAA "Apple Development: Someone (T3)"'
expect_status "no Developer ID identity fails" fail env PATH="${fake_keychain}:$PATH" "$secret_tool" --file "${workspace}/no-such-file" --signing-identity

print_colored "$COLOR_CYAN" "sync-conventions.sh and conventions-check"
project_git "$project" checkout -q -- . 2>/dev/null || true
expect_status "a freshly synced project passes" pass "${project}/scripts/conventions-check" --tap "$tap_root"
expect "synced scripts keep their executable bit" "yes" "$([[ -x "${project}/scripts/build-id" ]] && echo yes || echo no)"
printf '# local tweak\n' >>"${project}/scripts/ver"
expect_status "a hand-edited helper fails the check" fail "${project}/scripts/conventions-check" --tap "$tap_root"
expect_status "the sync refuses to overwrite uncommitted hand edits" fail "${tap_root}/scripts/sync-conventions.sh" --quiet --project-dir "$project"
expect_status "--force overwrites them" pass "${tap_root}/scripts/sync-conventions.sh" --quiet --force --project-dir "$project"
expect_status "the project is intact again" pass "${project}/scripts/conventions-check" --tap "$tap_root"
chmod -x "${project}/scripts/ver"
expect_status "a lost executable bit is drift" fail "${tap_root}/scripts/sync-conventions.sh" --check --quiet --project-dir "$project"
"${tap_root}/scripts/sync-conventions.sh" --quiet --project-dir "$project" >/dev/null
expect "the sync restores the executable bit" "yes" "$([[ -x "${project}/scripts/ver" ]] && echo yes || echo no)"
rm "${project}/scripts/build-num"
expect_status "a missing synced file fails the check" fail "${project}/scripts/conventions-check" --tap "$tap_root"
printf '# restored below\n' >/dev/null
"${tap_root}/scripts/sync-conventions.sh" --quiet --project-dir "$project" >/dev/null
expect_status "with the tap unreachable, intact copies still pass on their own hashes" pass \
    "${project}/scripts/conventions-check" --tap "${workspace}/no-such-tap"

print_colored "$COLOR_CYAN" "the manifest and conventions-check agree"
manifest_destinations="$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "${tap_root}/conventions/manifest" | awk '{print $2}' | sort | tr '\n' ' ')"
listed_destinations="$(sed -n 's/^synced_files="\(.*\)"$/\1/p' "${tap_root}/conventions/scripts/conventions-check" | tr ' ' '\n' | sort | tr '\n' ' ')"
expect "synced_files equals the manifest's destinations" "$manifest_destinations" "$listed_destinations"

if ((failures > 0)); then
    print_colored "$COLOR_RED" "${failures} of ${checks} checks failed"
    exit 1
fi
print_colored "$COLOR_GREEN" "all ${checks} checks passed"
