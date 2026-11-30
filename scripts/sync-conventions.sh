#!/usr/bin/env bash
#
# Copy the shared release conventions out of this repository into each project, or report which copies
# have drifted. This repository is canonical: the flow is one way, so a fix noticed in a project is made
# here first and synced out.
#
# conventions/manifest lists the files (<source> <destination in the project>), conventions/projects lists
# the projects. Every copy ends with a "conventions-sha256" line over the content above it, so a copy that
# was edited by hand is detectable without this repository present. Nothing is committed: the sync leaves
# the change in each project's working tree for you to review and commit.
#
# Usage: scripts/sync-conventions.sh [--check] [--dry-run] [--force] [--quiet] [--project NAME]... [--help]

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

tap_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
projects_root="${CONVENTIONS_ROOT:-$(dirname "$tap_root")}"
manifest_file="${tap_root}/conventions/manifest"
projects_file="${tap_root}/conventions/projects"
marker_label="conventions-sha256"

mode="sync"
dry_run=false
force=false
quiet=false
selected_projects=""
project_directory=""
scratch_directory=""
drift_count=0
refused_count=0
changed_count=0

usage() {
    print_colored "$COLOR_YELLOW" "Usage: scripts/sync-conventions.sh [--check] [--dry-run] [--force] [--quiet] [--project NAME]... [--project-dir DIR] [--help]"
    print_colored "$COLOR_YELLOW" "  (no option)       copy each manifest file into each project, with its conventions-sha256 line"
    print_colored "$COLOR_YELLOW" "  --check           write nothing; report copies that are missing, behind or edited; exit 1 on drift"
    print_colored "$COLOR_YELLOW" "  -n, --dry-run     show what a sync would write, and write nothing"
    print_colored "$COLOR_YELLOW" "  --force           overwrite a copy that has uncommitted hand edits (by default it is left alone)"
    print_colored "$COLOR_YELLOW" "  --quiet           print only drift and problems"
    print_colored "$COLOR_YELLOW" "  --project NAME    limit to one project (repeatable)"
    print_colored "$COLOR_YELLOW" "  --project-dir DIR sync or check one project folder, wherever it is (a worktree, for example)"
    print_colored "$COLOR_YELLOW" "Projects are looked for in ${projects_root} (override with CONVENTIONS_ROOT)."
}

die() {
    print_colored "$COLOR_RED" "sync-conventions: $1" >&2
    exit "${2:-1}"
}

cleanup() {
    if [[ -n "$scratch_directory" && -d "$scratch_directory" ]]; then
        rm -rf "$scratch_directory"
    fi
}
trap cleanup EXIT

say() {
    if [[ "$quiet" == false ]]; then
        print_colored "$1" "$2"
    fi
}

# SHA-256 of a file, as bare hex.
hash_of() {
    shasum -a 256 "$1" | awk '{print $1}'
}

# The marker line for a destination file: an HTML comment in Markdown, a # comment elsewhere.
marker_line() {
    local destination=$1 digest=$2
    case "$destination" in
        *.md) printf '<!-- %s: %s -->\n' "$marker_label" "$digest" ;;
        *) printf '# %s: %s\n' "$marker_label" "$digest" ;;
    esac
}

# Write the full expected copy of a source file (its content, ending in a newline, then the marker) to a path.
render_expected() {
    local source_path=$1 destination=$2 output_path=$3 digest
    # Remove first: cp onto an existing file keeps that file's mode, and the copy must take the source's
    # (a script stays executable).
    rm -f "$output_path"
    cp "$source_path" "$output_path"
    if [[ -n "$(tail -c 1 "$output_path")" ]]; then
        printf '\n' >> "$output_path"
    fi
    digest="$(hash_of "$output_path")"
    marker_line "$destination" "$digest" >> "$output_path"
}

# Classify an existing copy against the expected one: current, behind (a valid older copy) or edited.
classify_copy() {
    local copy_path=$1 expected_path=$2 embedded body_path actual
    if cmp -s "$copy_path" "$expected_path"; then
        printf 'current'
        return
    fi
    embedded="$(tail -n 1 "$copy_path" | sed -n "s/.*${marker_label}: \([0-9a-f]\{64\}\).*/\1/p")"
    if [[ -n "$embedded" ]]; then
        body_path="${scratch_directory}/body"
        sed '$d' "$copy_path" > "$body_path"
        actual="$(hash_of "$body_path")"
        if [[ "$actual" == "$embedded" ]]; then
            printf 'behind'
            return
        fi
    fi
    printf 'edited'
}

# True when git reports uncommitted changes to the file, or the file is untracked.
has_uncommitted_changes() {
    local project_path=$1 relative_path=$2
    [[ -n "$(git -C "$project_path" status --porcelain -- "$relative_path" 2>/dev/null)" ]]
}

# Read a list file: drop comments and blank lines.
list_lines() {
    sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"
}

project_is_selected() {
    local name=$1 chosen
    [[ -z "$selected_projects" ]] && return 0
    for chosen in $selected_projects; do
        [[ "$chosen" == "$name" ]] && return 0
    done
    return 1
}

sync_one_file() {
    local project_name=$1 project_path=$2 source_relative=$3 destination_relative=$4
    local source_path="${tap_root}/${source_relative}"
    local destination_path="${project_path}/${destination_relative}"
    local expected_path="${scratch_directory}/expected" state label="${project_name}: ${destination_relative}"

    [[ -f "$source_path" ]] || die "manifest names ${source_relative}, which is not in ${tap_root}"
    render_expected "$source_path" "$destination_relative" "$expected_path"

    if [[ ! -f "$destination_path" ]]; then
        state="missing"
    else
        state="$(classify_copy "$destination_path" "$expected_path")"
    fi

    # Content can match while a script lost its executable bit.
    if [[ "$state" == "current" && -f "$destination_path" ]] \
        && [[ -x "$source_path" && ! -x "$destination_path" ]]; then
        state="mode"
    fi

    if [[ "$state" == "current" ]]; then
        say "$COLOR_GREEN" "  ok       ${label}"
        return
    fi

    if [[ "$mode" == "check" ]]; then
        print_colored "$COLOR_RED" "  ${state}   ${label}"
        drift_count=$((drift_count + 1))
        return
    fi

    # An edited copy with uncommitted changes may hold work worth keeping: leave it unless forced.
    if [[ "$state" == "edited" && "$force" == false ]] \
        && has_uncommitted_changes "$project_path" "$destination_relative"; then
        print_colored "$COLOR_RED" "  refused  ${label} has uncommitted hand edits; move them into this repository, or use --force"
        refused_count=$((refused_count + 1))
        return
    fi

    if [[ "$dry_run" == true ]]; then
        print_colored "$COLOR_BRIGHTYELLOW" "  would write (${state})  ${label}"
    else
        mkdir -p "$(dirname "$destination_path")"
        # Copy beside the destination (the copy keeps the source's executable bit), then rename, so a failure never leaves a half-written file.
        cp "$expected_path" "${destination_path}.sync-tmp"
        mv "${destination_path}.sync-tmp" "$destination_path"
        print_colored "$COLOR_BRIGHTYELLOW" "  wrote (${state})  ${label}"
    fi
    changed_count=$((changed_count + 1))
}

# --- Arguments -------------------------------------------------------------------------------------

while (($# > 0)); do
    case "$1" in
        --check) mode="check"; shift ;;
        -n|--dry-run) dry_run=true; shift ;;
        --force) force=true; shift ;;
        --quiet) quiet=true; shift ;;
        --project-dir) project_directory="${2:?--project-dir needs a folder}"; shift 2 ;;
        --project) selected_projects="${selected_projects} ${2:?--project needs a name}"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown option: $1" 2 ;;
    esac
done

[[ -f "$manifest_file" ]] || die "no manifest at ${manifest_file}"
[[ -f "$projects_file" ]] || die "no project list at ${projects_file}"
command -v shasum >/dev/null 2>&1 || die "shasum is required"
scratch_directory="$(mktemp -d)"

# --- Main ------------------------------------------------------------------------------------------

projects_seen=0

# Sync or check every manifest file for one project.
process_project() {
    local project_name=$1 project_path=$2 source_relative destination_relative
    projects_seen=$((projects_seen + 1))
    say "$COLOR_CYAN" "${project_name}"
    while read -r source_relative destination_relative; do
        sync_one_file "$project_name" "$project_path" "$source_relative" "$destination_relative"
    done < <(list_lines "$manifest_file")
}

if [[ -n "$project_directory" ]]; then
    [[ -d "$project_directory" ]] || die "no folder at ${project_directory}"
    project_directory="$(cd "$project_directory" && pwd)"
    process_project "$(basename "$project_directory")" "$project_directory"
else
    while IFS= read -r project_name; do
        project_is_selected "$project_name" || continue
        project_path="${projects_root}/${project_name}"
        if [[ ! -d "$project_path" ]]; then
            print_colored "$COLOR_YELLOW" "skipped ${project_name}: no folder at ${project_path}"
            continue
        fi
        process_project "$project_name" "$project_path"
    done < <(list_lines "$projects_file")
fi

((projects_seen > 0)) || die "no project folder was found under ${projects_root}"

if [[ "$mode" == "check" ]]; then
    if ((drift_count > 0)); then
        print_colored "$COLOR_RED" "${drift_count} copies differ from this repository: run scripts/sync-conventions.sh"
        exit 1
    fi
    say "$COLOR_GREEN" "all copies match this repository"
    exit 0
fi

if ((refused_count > 0)); then
    exit 1
fi
if ((changed_count > 0)) && [[ "$dry_run" == false ]]; then
    print_colored "$COLOR_GREEN" "Review and commit in each project: docs: sync release conventions"
fi
