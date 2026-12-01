#!/usr/bin/env bash
#
# Move Version.xcconfig forward.
#   major|minor|revision  raise the target version (MARKETING_VERSION) to that segment's bump of the LATEST
#                         RELEASE TAG, never the current target: at 1.2.5 after 1.2.4, `minor` gives 1.3.0, a
#                         second `minor` changes nothing, and `major` then gives 2.0.0. The target only goes
#                         up, so `revision` after `minor` leaves 1.3.0 alone. The release procedure uses
#                         `revision` as its last stage to start the next version.
#   build                 count one build on the odometer (scripts/build-id --bump), write the reading to
#                         CURRENT_PROJECT_VERSION and print it alone on standard output (the message goes to
#                         standard error). `just release` does this once per release, so a release always
#                         gets a fresh number; the number never goes down and has no tie to the version.
#
# Usage: scripts/bump-version.sh <major|minor|revision|build> [--help]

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

# Messages go to standard error: `build` prints only the new number on standard output.
print_colored() {
    local color=$1
    local message=$2
    printf "%b%s%b\n" "$color" "$message" "$COLOR_RESET" >&2
}

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION_CONFIG="${PROJECT_ROOT}/Version.xcconfig"

die() {
    print_colored "$COLOR_RED" "bump-version: $1"
    exit 1
}

segment="${1:-}"
case "$segment" in
    major|minor|revision|build) ;;
    -h|--help) print_colored "$COLOR_YELLOW" "Usage: scripts/bump-version.sh <major|minor|revision|build>"; exit 0 ;;
    *) print_colored "$COLOR_RED" "bump-version: the segment must be major, minor, revision or build"; exit 2 ;;
esac

# The highest vMAJOR.MINOR.REVISION tag, without the v; 0.0.0 when there is none.
latest_release_version() {
    local latest
    latest="$(git -C "$PROJECT_ROOT" tag --list 'v[0-9]*' 2>/dev/null \
        | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sed 's/^v//' \
        | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)"
    printf '%s' "${latest:-0.0.0}"
}

# True when version $1 is higher than version $2.
version_is_higher() {
    [[ "$1" != "$2" ]] \
        && [[ "$(printf '%s\n%s\n' "$1" "$2" | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)" == "$1" ]]
}

# One bump at a time: two callers must not both read N and write N + 1. mkdir is atomic.
lock_directory="${PROJECT_ROOT}/build.noindex/version-bump.lock"
mkdir -p "${PROJECT_ROOT}/build.noindex"
lock_attempts=0
until mkdir "$lock_directory" 2>/dev/null; do
    lock_attempts=$((lock_attempts + 1))
    ((lock_attempts <= 100)) || die "${lock_directory} has been held for 10 seconds; remove it if nothing is running"
    sleep 0.1
done
trap 'rmdir "$lock_directory" 2>/dev/null || true' EXIT

current_version="$("${PROJECT_ROOT}/scripts/ver")"
current_build="$("${PROJECT_ROOT}/scripts/build-num")"
[[ "$current_build" =~ ^[0-9]+$ ]] || die "CURRENT_PROJECT_VERSION is not a number: ${current_build}"

if [[ "$segment" == "build" ]]; then
    # The odometer's next reading, counted like any other build: never lower than a past release or dev build.
    new_build="$("${PROJECT_ROOT}/scripts/build-id" --bump --number)"
    [[ "$new_build" =~ ^[0-9]+$ ]] || die "build-id gave no build number: ${new_build}"
    sed -i '' -E "s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = ${new_build}/" "$VERSION_CONFIG"
    print_colored "$COLOR_GREEN" "Build ${current_build} -> ${new_build} (${current_version})."
    printf '%s\n' "$new_build"
    exit 0
fi

latest_release="$(latest_release_version)"
IFS='.' read -r major minor revision <<<"$latest_release"
case "$segment" in
    major) major=$((major + 1)); minor=0; revision=0 ;;
    minor) minor=$((minor + 1)); revision=0 ;;
    revision) revision=$((revision + 1)) ;;
esac
candidate="${major}.${minor}.${revision}"

if version_is_higher "$candidate" "$current_version"; then
    sed -i '' -E "s/^MARKETING_VERSION = .*/MARKETING_VERSION = ${candidate}/" "$VERSION_CONFIG"
    print_colored "$COLOR_GREEN" "Target ${current_version} -> ${candidate} (latest release ${latest_release})."
else
    print_colored "$COLOR_YELLOW" "Target stays ${current_version}: it is already at least ${candidate} (latest release ${latest_release})."
fi
