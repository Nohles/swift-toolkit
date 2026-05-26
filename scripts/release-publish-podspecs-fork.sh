#!/usr/bin/env bash
# =============================================================================
# release-publish-podspecs-fork.sh [--dry-run] [--podspecs-dir DIR]
# =============================================================================
# Publish generated Readium podspecs to the Nohles/podspecs CocoaPods spec repo.
#
# Expects podspecs to already be generated (`make podspecs`) with the target
# version in Support/CocoaPods/Specs.swift.
#
# --dry-run         Print actions without cloning or pushing
# --podspecs-dir    Local clone of Nohles/podspecs (default: ../podspecs)
# =============================================================================

set -euo pipefail

. "$(cd "$(dirname "$0")" && pwd)/release-common.sh"

PODSPECS=(
    "ReadiumInternal"
    "ReadiumShared"
    "ReadiumStreamer"
    "ReadiumNavigator"
    "ReadiumOPDS"
    "ReadiumLCP"
    "ReadiumAdapterGCDWebServer"
    "ReadiumAdapterLCPSQLite"
)

PODSPECS_REMOTE="${PODSPECS_REMOTE:-https://github.com/Nohles/podspecs.git}"
PODSPECS_DIR="$(cd "$REPO_ROOT/.." && pwd)/podspecs"

DRY_RUN=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        --podspecs-dir)
            PODSPECS_DIR="${2:?'--podspecs-dir requires a path'}"
            shift 2
            ;;
        *)
            error "Unknown argument: $1. Usage: $(basename "$0") [--dry-run] [--podspecs-dir DIR]"
            ;;
    esac
done

VERSION="$(grep '^let version = ' "$REPO_ROOT/Support/CocoaPods/Specs.swift" | sed -E 's/.*"([^"]+)".*/\1/')"
[[ -n "$VERSION" ]] || error "Could not read version from Support/CocoaPods/Specs.swift"

info "Publishing Readium podspecs version $VERSION to $PODSPECS_REMOTE"

for name in "${PODSPECS[@]}"; do
    src="$REPO_ROOT/Support/CocoaPods/${name}.podspec"
    [[ -f "$src" ]] || error "Missing $src — run 'make podspecs' first"
done

if [[ $DRY_RUN -eq 1 ]]; then
    for name in "${PODSPECS[@]}"; do
        dry_skip "copy ${name}.podspec → ${PODSPECS_DIR}/${name}/${VERSION}/"
    done
    dry_skip "git -C $PODSPECS_DIR commit and push"
    exit 0
fi

if [[ ! -d "$PODSPECS_DIR/.git" ]]; then
    info "Cloning $PODSPECS_REMOTE into $PODSPECS_DIR"
    git clone "$PODSPECS_REMOTE" "$PODSPECS_DIR"
fi

cd "$PODSPECS_DIR"
git fetch origin
default_branch="$(git remote show origin | sed -n '/HEAD branch/s/.*: //p')"
git checkout "$default_branch"
git pull --ff-only

for name in "${PODSPECS[@]}"; do
    dest_dir="${name}/${VERSION}"
    mkdir -p "$dest_dir"
    cp "$REPO_ROOT/Support/CocoaPods/${name}.podspec" "${dest_dir}/${name}.podspec"
    info "  ✓ ${dest_dir}/${name}.podspec"
done

if git diff --quiet && git diff --cached --quiet && [[ -z "$(git ls-files --others --exclude-standard)" ]]; then
    info "No changes to commit in podspecs repo."
    exit 0
fi

for name in "${PODSPECS[@]}"; do
    git add "${name}/${VERSION}"
done

git commit -m "Add Readium ${VERSION} podspecs from Nohles/swift-toolkit"
git push origin HEAD

info "Published podspecs $VERSION to $PODSPECS_REMOTE"
