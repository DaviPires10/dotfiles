#!/bin/bash

set -euo pipefail

# -------------------------------------------------------------------
# Defaults
# -------------------------------------------------------------------

DEFAULT_TARGET_DIR="${HOME}/.local/share/mcpelauncher"
DEFAULT_LIST_COUNT=5
VERSION_DB_BASE="https://raw.githubusercontent.com/minecraft-linux/mcpelauncher-versiondb/refs/heads/master"
TEMP_APK=""
DB_CACHE=""
RELEASE_TYPE="stable"                     # default: stable (0)

cleanup() {
    [[ -n "$TEMP_APK" ]] && rm -f "$TEMP_APK"
    [[ -n "$DB_CACHE" ]] && rm -f "$DB_CACHE"
}
trap cleanup EXIT

# -------------------------------------------------------------------
# Architecture detection
# -------------------------------------------------------------------

detect_arch() {
    local machine
    machine=$(uname -m)
    case "$machine" in
        x86_64)
            DB_SUFFIX="x86_64"
            APK_ARCH="x86_64"
            ;;
        i386|i486|i586|i686)
            DB_SUFFIX="x86"
            APK_ARCH="x86"
            ;;
        aarch64|arm64)
            DB_SUFFIX="arm64-v8a"
            APK_ARCH="arm64-v8a"
            ;;
        armv7l|armv8l|armhf)
            DB_SUFFIX="armeabi-v7a"
            APK_ARCH="armeabi-v7a"
            ;;
        *)
            echo "ERROR: Unsupported architecture '$machine'." >&2
            echo "Please specify --arch manually." >&2
            exit 1
            ;;
    esac
}

# -------------------------------------------------------------------
# Helper: Build database URL
# -------------------------------------------------------------------

get_db_url() {
    if [[ -n "${DB_SUFFIX:-}" ]]; then
        echo "${VERSION_DB_BASE}/versions.${DB_SUFFIX}.json.min"
    else
        echo "${VERSION_DB_BASE}/versions.json.min"
    fi
}

# -------------------------------------------------------------------
# Helper: Build jq filter based on RELEASE_TYPE
# -------------------------------------------------------------------

get_jq_filter() {
    local db_url
    db_url=$(get_db_url)
    case "$RELEASE_TYPE" in
        stable)
            echo "map(select(.[2] == 0))"
            ;;
        beta)
            echo "map(select(.[2] == 1))"
            ;;
        all)
            echo ""
            ;;
    esac
}

# -------------------------------------------------------------------
# Fetch and cache the version database once
# -------------------------------------------------------------------

fetch_db() {
    if [[ -z "$DB_CACHE" ]]; then
        DB_CACHE=$(mktemp) || exit 1
        curl -fsSL "$(get_db_url)" -o "$DB_CACHE"
    fi
}

# -------------------------------------------------------------------
# Fetch all versions (filtered, oldest first)
# -------------------------------------------------------------------

fetch_all_versions() {
    local db filter
    fetch_db
    db="$DB_CACHE"
    filter=$(get_jq_filter)
    if [[ -n "$filter" ]]; then
        jq -r "$filter | .[][1]" "$db"
    else
        jq -r '.[][1]' "$db"
    fi
}

# -------------------------------------------------------------------
# Fetch latest version (filtered)
# -------------------------------------------------------------------

fetch_latest_version() {
    local db filter
    fetch_db
    db="$DB_CACHE"
    filter=$(get_jq_filter)
    if [[ -n "$filter" ]]; then
        jq -r "$filter | .[-1][1]" "$db"
    else
        jq -r '.[-1][1]' "$db"
    fi
}

# -------------------------------------------------------------------
# Fetch last N versions (filtered, **newest first**)
# -------------------------------------------------------------------

fetch_last_n_versions() {
    local n="$1" db filter
    fetch_db
    db="$DB_CACHE"
    filter=$(get_jq_filter)
    if [[ -n "$filter" ]]; then
        jq -r "$filter | .[-${n}:] | reverse | .[][1]" "$db"
    else
        jq -r ".[-${n}:] | reverse | .[][1]" "$db"
    fi
}

# -------------------------------------------------------------------
# Helper: Download and extract
# -------------------------------------------------------------------

process_version() {
    local ver="$1"
    local target_dir="$2"
    local keep_apk="$3"
    local dry_run="$4"
    local assets_only="$5"
    local lib_only="$6"
    local force="$7"
    local quiet="$8"

    local verdash="${ver//./-}"
    local download_url="https://dl.mcpelife.com/minecraft-pe/${verdash}/minecraft-${ver}-${APK_ARCH}.apk"

    if [[ "$quiet" != "yes" ]]; then
        echo "Selected version: $ver"
        echo "Release type: $RELEASE_TYPE"
        echo "Architecture: ${APK_ARCH} (DB suffix: ${DB_SUFFIX:-generic})"
        echo "Download URL: $download_url"
        echo "Target directory: $target_dir"
    fi

    if [[ "$dry_run" == "yes" ]]; then
        echo "[DRY RUN] Would download and extract to $target_dir"
        return 0
    fi

    # Download
    local apk_file
    if [[ "$keep_apk" == "yes" ]]; then
        apk_file="minecraft-${ver}-${APK_ARCH}.apk"
        curl -fL -o "$apk_file" "$download_url"
        echo "APK saved as: $apk_file"
    else
        TEMP_APK=$(mktemp --suffix .apk)
        apk_file="$TEMP_APK"
        curl -fL -o "$apk_file" "$download_url"
    fi

    if [[ "$quiet" != "yes" ]]; then
        echo "Download completed: $apk_file"
    fi

    # Prepare target directory
    if [[ -d "$target_dir" ]]; then
        if [[ "$force" == "yes" || "$quiet" != "yes" ]]; then
            echo "Cleaning existing assets and lib folders..."
        fi
        rm -rf "${target_dir}/assets" "${target_dir}/lib"
    else
        mkdir -p "$target_dir"
    fi

    # Determine extraction patterns
    local extract_patterns=()
    if [[ "$assets_only" == "yes" ]]; then
        extract_patterns+=("assets/*")
    elif [[ "$lib_only" == "yes" ]]; then
        extract_patterns+=("lib/*")
    else
        extract_patterns+=("assets/*" "lib/*")
    fi

    # Extract
    if [[ "$quiet" != "yes" ]]; then
        echo "Extracting APK to $target_dir ..."
    fi
    local unzip_opts="-q"
    if [[ "$quiet" != "yes" ]]; then
        unzip_opts=""
    fi

    if ! unzip $unzip_opts "$apk_file" "${extract_patterns[@]}" -d "$target_dir" 2>/dev/null; then
        # Fallback: try extracting from architecture-specific lib subdirectory
        if [[ "$lib_only" != "yes" && "$assets_only" != "yes" ]] || [[ "$lib_only" == "yes" ]]; then
            if [[ "$quiet" != "yes" ]]; then
                echo "WARNING: 'lib/*' extraction failed. Trying 'lib/${APK_ARCH}/*'..."
            fi
            unzip $unzip_opts "$apk_file" "lib/${APK_ARCH}/*" -d "$target_dir" 2>/dev/null
            if [[ -d "$target_dir/lib/${APK_ARCH}" ]]; then
                mv "$target_dir/lib/${APK_ARCH}"/* "$target_dir/lib/"
                rmdir "$target_dir/lib/${APK_ARCH}"
            fi
        fi
        # Ensure assets are extracted if needed
        if [[ "$assets_only" == "yes" ]] || [[ "$assets_only" != "yes" && "$lib_only" != "yes" ]]; then
            unzip $unzip_opts "$apk_file" "assets/*" -d "$target_dir" 2>/dev/null
        fi
    fi

    # Clean up temporary APK
    if [[ "$keep_apk" != "yes" ]] && [[ -n "$TEMP_APK" && -f "$TEMP_APK" ]]; then
        rm -f "$TEMP_APK"
        TEMP_APK=""
    fi

    if [[ "$quiet" != "yes" ]]; then
        echo "--------------------------------------------------"
        echo "SUCCESS: Minecraft PE ($ver) assets installed."
        echo "Target directory: $target_dir"
        echo "--------------------------------------------------"
    fi
}

# -------------------------------------------------------------------
# Usage
# -------------------------------------------------------------------

usage() {
    cat <<EOF
Usage: $0 [OPTIONS] ACTION

Manage Minecraft PE native assets (x86_64, x86, arm64-v8a, armeabi-v7a).

Release type filter (apply to -l, -s, --list):
  --stable                   Consider only stable releases (0) [DEFAULT]
  --beta                     Consider only beta releases (1)
  --all                      Consider both stable and beta

Actions (choose one):
  -l, --latest               Download the latest version (respects filter)
  -s, --select               Interactively select from N latest versions (requires fzf)
  -v, --version VERSION      Download a specific version (no filter applied)
  --list                     List the N latest versions (respects filter, newest first)

Other options:
  -n N                       Number of latest versions for -s or --list (default: $DEFAULT_LIST_COUNT)
  --arch ARCH                Override auto-detected architecture
  --dir DIR                  Installation directory (default: $DEFAULT_TARGET_DIR)
  --dry-run                  Show what would be done, without downloading/extracting
  --keep-apk                 Save the APK in current directory
  --assets-only              Extract only assets/
  --lib-only                 Extract only lib/
  --force                    Overwrite without prompting
  --quiet                    Suppress non-error messages (curl still shows output)
  --help                     Show this help message

Examples:
  $0 --latest                     # Latest stable (default filter)
  $0 --beta -l                    # Latest beta
  $0 --all -s -n 10               # Pick from last 10 (both stable & beta) newest first
  $0 --stable --list -n 10        # Show last 10 stable versions, newest first
  $0 -v 1.20.30.5                 # Download specific version
EOF
    exit 0
}

# -------------------------------------------------------------------
# Parse arguments
# -------------------------------------------------------------------

# Default values
ACTION=""                     # must be set by user
SPECIFIC_VERSION=""
LIST_COUNT=$DEFAULT_LIST_COUNT
TARGET_DIR="$DEFAULT_TARGET_DIR"
DRY_RUN="no"
KEEP_APK="no"
ASSETS_ONLY="no"
LIB_ONLY="no"
FORCE="no"
QUIET="no"
ARCH_OVERRIDE=""

# If no arguments at all, show usage and exit
if [[ $# -eq 0 ]]; then
    usage
fi

# Parse with getopt if available
if command -v getopt >/dev/null 2>&1 && getopt --test >/dev/null 2>&1; then
    PARSED=$(getopt -o lsv:n: --long latest,select,version:,list,stable,beta,all,arch:,dir:,dry-run,keep-apk,assets-only,lib-only,force,quiet,help -n "$0" -- "$@")
    if [[ $? -ne 0 ]]; then usage; fi
    eval set -- "$PARSED"
else
    # fallback manual loop
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -l|--latest) ACTION="latest"; shift ;;
            -s|--select) ACTION="select"; shift ;;
            -v|--version) ACTION="version"; SPECIFIC_VERSION="$2"; shift 2 ;;
            -n) LIST_COUNT="$2"; shift 2 ;;
            --list) ACTION="list"; shift ;;
            --stable) RELEASE_TYPE="stable"; shift ;;
            --beta) RELEASE_TYPE="beta"; shift ;;
            --all) RELEASE_TYPE="all"; shift ;;
            --arch) ARCH_OVERRIDE="$2"; shift 2 ;;
            --dir) TARGET_DIR="$2"; shift 2 ;;
            --dry-run) DRY_RUN="yes"; shift ;;
            --keep-apk) KEEP_APK="yes"; shift ;;
            --assets-only) ASSETS_ONLY="yes"; shift ;;
            --lib-only) LIB_ONLY="yes"; shift ;;
            --force) FORCE="yes"; shift ;;
            --quiet) QUIET="yes"; shift ;;
            --help) usage ;;
            *) echo "Unknown option: $1"; usage ;;
        esac
    done
fi

# After parsing, ensure an action has been set
if [[ -z "$ACTION" ]]; then
    echo "ERROR: No action specified." >&2
    usage
fi

# For the 'version' action, ensure a version number was provided
if [[ "$ACTION" == "version" && -z "$SPECIFIC_VERSION" ]]; then
    echo "ERROR: --version requires a version number argument." >&2
    exit 1
fi

# Validate mutual exclusivity
if [[ "$ASSETS_ONLY" == "yes" && "$LIB_ONLY" == "yes" ]]; then
    echo "ERROR: --assets-only and --lib-only cannot be used together." >&2
    exit 1
fi

# -------------------------------------------------------------------
# Architecture detection (or override)
# -------------------------------------------------------------------

if [[ -n "$ARCH_OVERRIDE" ]]; then
    case "$ARCH_OVERRIDE" in
        x86_64)
            DB_SUFFIX="x86_64"
            APK_ARCH="x86_64"
            ;;
        x86)
            DB_SUFFIX="x86"
            APK_ARCH="x86"
            ;;
        arm64-v8a)
            DB_SUFFIX="arm64-v8a"
            APK_ARCH="arm64-v8a"
            ;;
        armeabi-v7a)
            DB_SUFFIX="armeabi-v7a"
            APK_ARCH="armeabi-v7a"
            ;;
        *)
            echo "ERROR: Unknown architecture '$ARCH_OVERRIDE'. Valid: x86_64, x86, arm64-v8a, armeabi-v7a" >&2
            exit 1
            ;;
    esac
else
    detect_arch
fi

# -------------------------------------------------------------------
# Action dispatch
# -------------------------------------------------------------------

case "$ACTION" in
    latest)
        if [[ "$QUIET" != "yes" ]]; then
            echo "Fetching latest $RELEASE_TYPE version for $APK_ARCH..."
        fi
        VER=$(fetch_latest_version)
        if [[ -z "$VER" ]]; then
            echo "ERROR: No $RELEASE_TYPE version found." >&2
            exit 1
        fi
        process_version "$VER" "$TARGET_DIR" "$KEEP_APK" "$DRY_RUN" "$ASSETS_ONLY" "$LIB_ONLY" "$FORCE" "$QUIET"
        ;;

    select)
        if [[ "$QUIET" != "yes" ]]; then
            echo "Fetching last $LIST_COUNT $RELEASE_TYPE versions for $APK_ARCH (newest first)..."
        fi
        mapfile -t VERSIONS < <(fetch_last_n_versions "$LIST_COUNT")
        if [[ ${#VERSIONS[@]} -eq 0 ]]; then
            echo "ERROR: No $RELEASE_TYPE versions found." >&2
            exit 1
        fi

        if ! command -v fzf >/dev/null 2>&1; then
            echo "ERROR: 'fzf' is required for interactive selection. Please install fzf." >&2
            echo "Available $RELEASE_TYPE versions (newest first):" >&2
            printf '  %s\n' "${VERSIONS[@]}" >&2
            exit 1
        fi

        # fzf already receives newest→oldest order
        VER=$(printf "%s\n" "${VERSIONS[@]}" | fzf --prompt="Select Minecraft PE $RELEASE_TYPE version: " --height=10 --reverse)
        if [[ -z "$VER" ]]; then
            echo "No version selected. Exiting."
            exit 0
        fi
        process_version "$VER" "$TARGET_DIR" "$KEEP_APK" "$DRY_RUN" "$ASSETS_ONLY" "$LIB_ONLY" "$FORCE" "$QUIET"
        ;;

    version)
        # Specific version ignores release filter (user explicitly asked for it)
        process_version "$SPECIFIC_VERSION" "$TARGET_DIR" "$KEEP_APK" "$DRY_RUN" "$ASSETS_ONLY" "$LIB_ONLY" "$FORCE" "$QUIET"
        ;;

    list)
        if [[ "$QUIET" != "yes" ]]; then
            echo "Last $LIST_COUNT $RELEASE_TYPE versions for $APK_ARCH (newest first):"
        fi
        fetch_last_n_versions "$LIST_COUNT"
        ;;

    *)
        echo "ERROR: Unknown action '$ACTION'." >&2
        usage
        ;;
esac
