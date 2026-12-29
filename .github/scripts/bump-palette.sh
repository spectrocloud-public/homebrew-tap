#!/usr/bin/env bash
# Updates Formula/palette.rb to the newest Palette CLI darwin-arm64 release.
#
# Usage: bump-palette.sh [--detect] [VERSION]
#   VERSION   e.g. 4.11.4. If omitted, the newest published version is detected.
#   --detect  only report whether a newer version exists; download nothing and
#             leave the formula untouched (cheap enough to run every few minutes).
#
# software.spectrocloud.com does not allow listing its folders, so detection
# probes candidate versions newer than the one in the formula (next patches,
# next minors, next major) with HEAD requests, and repeats from the newest hit.
#
# Writes changed=true|false and version=X.Y.Z to $GITHUB_OUTPUT when set.
set -euo pipefail

detect_only=false
if [ "${1:-}" = "--detect" ]; then
  detect_only=true
  shift
fi

FORMULA="${FORMULA:-Formula/palette.rb}"
BASE="https://software.spectrocloud.com/palette-cli"
PLATFORM="darwin-arm64"
PATCH_GAP="${PATCH_GAP:-10}"     # patches past the current one to try
MINOR_GAP="${MINOR_GAP:-3}"      # minors past the current one to try
PATCH_RANGE="${PATCH_RANGE:-20}" # patches 0..N to try in a new minor/major

url_for() { echo "$BASE/v$1/$PLATFORM/cli/palette"; }

exists() {
  [ "$(curl -s -o /dev/null -w '%{http_code}' -I "$(url_for "$1")")" = 200 ]
}

output() {
  [ -n "${GITHUB_OUTPUT:-}" ] && echo "$1" >>"$GITHUB_OUTPUT"
  return 0
}

newest() { sort -t. -k1,1n -k2,2n -k3,3n | tail -1; }

candidates() {
  local major minor patch i j k
  IFS=. read -r major minor patch <<<"$1"
  for ((i = patch + 1; i <= patch + PATCH_GAP; i++)); do echo "$major.$minor.$i"; done
  for ((j = minor + 1; j <= minor + MINOR_GAP; j++)); do
    for ((k = 0; k <= PATCH_RANGE; k++)); do echo "$major.$j.$k"; done
  done
  for ((j = 0; j <= MINOR_GAP; j++)); do
    for ((k = 0; k <= PATCH_RANGE; k++)); do echo "$((major + 1)).$j.$k"; done
  done
}

# Prints the newest published version among the candidates above $1, if any.
find_newer() {
  # $0/$1 must expand inside the `sh -c` child (as BASE/PLATFORM), not here.
  # shellcheck disable=SC2016
  candidates "$1" |
    xargs -P 16 -I{} sh -c \
      'if [ "$(curl -s -o /dev/null -w "%{http_code}" -I "$0/v{}/$1/cli/palette")" = 200 ]; then echo {}; fi' \
      "$BASE" "$PLATFORM" |
    newest
}

current=$(sed -nE 's#.*palette-cli/v([0-9]+\.[0-9]+\.[0-9]+)/.*#\1#p' "$FORMULA" | head -1)
[ -n "$current" ] || { echo "Could not read the current version from $FORMULA" >&2; exit 1; }
echo "Formula version: $current"

target="${1:-}"
target="${target#v}"
if [ -n "$target" ]; then
  [[ "$target" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid version: $target" >&2; exit 1; }
  exists "$target" || { echo "Not published: $(url_for "$target")" >&2; exit 1; }
else
  target="$current"
  while next=$(find_newer "$target") && [ -n "$next" ]; do
    echo "Found newer: $next"
    target="$next"
  done
fi

if [ "$target" = "$current" ]; then
  echo "Already up to date ($current)."
  output "changed=false"
  output "version=$current"
  exit 0
fi

if [ "$detect_only" = true ]; then
  echo "Newer version available: $current -> $target"
  output "changed=true"
  output "version=$target"
  exit 0
fi

echo "Downloading $target to compute its checksum..."
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl -sSfL -o "$tmp" "$(url_for "$target")"

# Refuse to pin anything but a macOS arm64 executable (file(1) words it
# "Mach-O 64-bit executable arm64" on macOS, "Mach-O 64-bit arm64 executable" on Linux).
kind=$(file -b "$tmp")
if ! grep -qE 'Mach-O 64-bit.*arm64' <<<"$kind"; then
  echo "Downloaded file is not a macOS arm64 binary: $kind" >&2
  exit 1
fi
echo "Binary: $kind"

if command -v sha256sum >/dev/null; then
  sha=$(sha256sum "$tmp" | cut -d' ' -f1)
else
  sha=$(shasum -a 256 "$tmp" | cut -d' ' -f1)
fi
echo "sha256: $sha"

V="$target" SHA="$sha" perl -pi -e '
  s{palette-cli/v[0-9]+\.[0-9]+\.[0-9]+/}{palette-cli/v$ENV{V}/};
  s{sha256 "[0-9a-f]{64}"}{sha256 "$ENV{SHA}"};
' "$FORMULA"

echo "Updated $FORMULA: $current -> $target"
output "changed=true"
output "version=$target"
