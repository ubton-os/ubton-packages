#!/usr/bin/env bash
#
# Build every Ubton Debian package into one directory.
#
#   scripts/build-debs.sh --output /tmp/ubton-repo/pool --version 1.0.0
#
# The local packages in packages/ are built first, then the component
# repositories (ubton-desktop, ubton-firefox, ubton-installer). Each source
# tree is copied to a temporary directory, so a build never dirties a git
# checkout or leaves debhelper state behind.
#
set -Eeuo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/.." && pwd)

OUTPUT=""
VERSION=""
CODENAME=""
MAINTAINER="Ubton OS Developers <jigneshshukla212@gmail.com>"
COMPONENTS_DIR="${UBTON_COMPONENTS_DIR:-$(dirname "$ROOT")}"
ONLY=""
COMPONENTS="ubton-desktop ubton-firefox ubton-installer"

die() { printf 'build-debs: %s\n' "$*" >&2; exit 1; }
log() { printf '[ubton-debs] %s\n' "$*" >&2; }

usage() {
    cat <<EOF
Usage: $0 --output DIR [options]

Options:
  --output DIR          directory that receives the .deb files (required)
  --version VERSION     override every package version (e.g. 1.0.0)
  --codename NAME       product codename (recorded, not used in the filename)
  --maintainer "Name <mail>"
  --components-dir DIR  where the component repositories live
  --only a,b,c          build only these package names
  --no-components       build only the packages in this repository
  -h, --help            this text
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --output)         OUTPUT=${2:?--output needs a value}; shift 2 ;;
        --version)        VERSION=${2:?--version needs a value}; shift 2 ;;
        --codename)       CODENAME=${2:?--codename needs a value}; shift 2 ;;
        --maintainer)     MAINTAINER=${2:?--maintainer needs a value}; shift 2 ;;
        --components-dir) COMPONENTS_DIR=${2:?--components-dir needs a value}; shift 2 ;;
        --only)           ONLY=${2:?--only needs a value}; shift 2 ;;
        --no-components)  COMPONENTS=""; shift ;;
        -h|--help)        usage; exit 0 ;;
        *)                die "unknown option: $1" ;;
    esac
done

[[ -n "$OUTPUT" ]] || { usage >&2; exit 2; }
command -v dpkg-buildpackage >/dev/null 2>&1 || die "dpkg-buildpackage is missing"
command -v dpkg-deb >/dev/null 2>&1 || die "dpkg-deb is missing"

mkdir -p "$OUTPUT"
OUTPUT=$(cd "$OUTPUT" && pwd)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/ubton-debs.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/src" "$WORK/logs"

want() {
    [[ -z "$ONLY" ]] && return 0
    case ",$ONLY," in
        *",$1,"*) return 0 ;;
        *) return 1 ;;
    esac
}

build_one() {
    local name=$1 src=$2
    local dest="$WORK/src/$name"

    [[ -d "$src" ]] || die "source directory not found: $src"
    [[ -f "$src/debian/control" ]] || die "no debian/control in $src"

    log "preparing $name"
    cp -a "$src/." "$dest/"
    rm -rf "$dest/.git" "$dest/.github" "$dest/.gitignore"
    rm -rf "$dest/debian/.debhelper" "$dest/debian/$name"
    rm -f  "$dest/debian/files" "$dest/debian/debhelper-build-stamp"
    rm -f  "$dest"/debian/*.substvars "$dest"/debian/*.debhelper.log

    if [[ -n "$VERSION" ]]; then
        local v=$VERSION
        [[ "$v" == *-* ]] || v="$v-1"
        sed -i "1s/^\([^ ]*\) ([^)]*)/\1 ($v)/" "$dest/debian/changelog"
    fi
    if [[ -n "$MAINTAINER" ]]; then
        sed -i "s|^Maintainer:.*|Maintainer: $MAINTAINER|" "$dest/debian/control"
    fi

    log "building $name"
    if ! ( cd "$dest" && dpkg-buildpackage -b -us -uc -d ) \
            >"$WORK/logs/$name.log" 2>&1; then
        tail -60 "$WORK/logs/$name.log" >&2
        die "build failed: $name (log: $WORK/logs/$name.log)"
    fi

    shopt -s nullglob
    local debs=("$WORK/src/${name}_"*.deb)
    shopt -u nullglob
    if [[ ${#debs[@]} -eq 0 ]]; then
        tail -40 "$WORK/logs/$name.log" >&2
        die "no .deb produced for $name"
    fi
    local deb
    for deb in "${debs[@]}"; do
        cp -f "$deb" "$OUTPUT/"
        log "  -> $(basename "$deb")"
        rm -f "$deb"
    done
}

# Local packages (ubton-base-files, ubton-tweaks, metapackages).
for dir in "$ROOT"/packages/*/; do
    name=$(basename "$dir")
    want "$name" || continue
    build_one "$name" "$dir"
done

# Component repositories, each with its own debian/ directory.
for name in $COMPONENTS; do
    want "$name" || continue
    build_one "$name" "$COMPONENTS_DIR/$name"
done

count=$(find "$OUTPUT" -maxdepth 1 -name '*.deb' | wc -l)
log "done: $count package(s) in $OUTPUT"
[[ "$count" -gt 0 ]] || die "no packages were built"
