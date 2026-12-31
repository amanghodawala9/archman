#!/usr/bin/env bash
# Build an ISO for one edition. Needs archiso, on Arch or in an Arch
# container (scripts/container-build.sh sets one up for you).
#
# Usage: ./build.sh <rice> [--fast]
#   --fast   quick zstd compression: bigger ISO, much shorter build (for testing)
#
# Environment:
#   REPO_DIR   local package repo (default ./repo, see scripts/build-packages.sh)
#   WORK_DIR   scratch space      (default ./work)
#   OUT_DIR    where ISOs go      (default ./out)
#   RENDER_ONLY=1  stop after rendering the archiso profile (used by the CI checks)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rice="${1:-}"
fast="${2:-}"

if [[ -z "$rice" || ! -f "$root/rices/$rice/theme.conf" ]]; then
    echo "Usage: $0 <rice> [--fast]"
    echo "Available: $(cd "$root/rices" && echo *)"
    exit 1
fi

export REPO_DIR="${REPO_DIR:-$root/repo}"
work="${WORK_DIR:-$root/work}/$rice"
out="${OUT_DIR:-$root/out}"
profile="$work/profile"
tree="$profile/airootfs"
skel="$tree/etc/skel"

# --- Theme variables ---------------------------------------------------------
# Every KEY=value in distro.conf and theme.conf can be used as @@KEY@@ in any
# text file. For each RRGGBB colour there is also @@KEY_RGB@@ ("30, 30, 46").
declare -A vars=()
load_vars() {
    local key value
    while IFS='=' read -r key value; do
        [[ "$key" =~ ^[A-Z][A-Z0-9_]*$ ]] || continue
        value="${value%%[[:space:]]#*}"
        value="${value%"${value##*[![:space:]]}"}"
        value="${value#\"}"; value="${value%\"}"
        vars[$key]="$value"
        if [[ "$value" =~ ^[0-9a-fA-F]{6}$ ]]; then
            vars[${key}_RGB]="$((16#${value:0:2})), $((16#${value:2:2})), $((16#${value:4:2}))"
        fi
    done < "$1"
}
load_vars "$root/distro.conf"
load_vars "$root/rices/$rice/theme.conf"

now="${SOURCE_DATE_EPOCH:-$(date +%s)}"
vars[RICE]="$rice"
vars[REPO_DIR]="$REPO_DIR"
vars[ISO_VERSION]="${ISO_VERSION:-$(date -u -d "@$now" +%Y.%m.%d)}"
label="${vars[DISTRO_ID]^^}_${rice^^}"
vars[ISO_LABEL]="${label:0:32}"
if [[ "$fast" == --fast ]]; then
    vars[SQUASHFS_OPTIONS]="'-comp' 'zstd' '-Xcompression-level' '3' '-b' '1M'"
else
    vars[SQUASHFS_OPTIONS]="'-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M'"
fi

# --- Assemble the profile ----------------------------------------------------
echo "==> Rendering profile for '$rice'"
rm -rf "$work"
mkdir -p "$tree" "$skel" "$out"
cp -R "$root"/profile/. "$profile/"
cp -R "$root"/airootfs/. "$tree/"
cp -R "$root"/skel/. "$skel/"
cp -R "$root/rices/$rice/skel/." "$skel/"      # edition files win over shared ones
install -Dm644 "$root/rices/$rice/wallpaper.jpg" "$tree/usr/share/backgrounds/${vars[DISTRO_ID]}/wallpaper.jpg"
install -Dm644 "$root/rices/$rice/wallpaper.jpg" "$tree/etc/calamares/branding/archman/welcome.jpg"
cp "$tree/usr/share/icons/hicolor/scalable/apps/archman.svg" "$tree/etc/calamares/branding/archman/logo.svg"

{ cat "$root/packages.x86_64"
  [[ ! -f "$root/rices/$rice/packages" ]] || cat "$root/rices/$rice/packages"
} | sed 's/#.*//; s/[[:space:]]*$//; /^$/d' | sort -u > "$profile/packages.x86_64"

sed_script="$(mktemp)"
trap 'rm -f "$sed_script"' EXIT
for key in "${!vars[@]}"; do
    value="${vars[$key]//\\/\\\\}"; value="${value//|/\\|}"; value="${value//&/\\&}"
    echo "s|@@${key}@@|${value}|g" >> "$sed_script"
done
grep -rIlZ '@@[A-Z0-9_]*@@' "$profile" | xargs -0 -r sed -i -f "$sed_script"

if grep -rnI '@@[A-Z0-9_]*@@' "$profile"; then
    echo "error: unknown @@PLACEHOLDER@@ above; define it in rices/$rice/theme.conf" >&2
    exit 1
fi

[[ -z "${RENDER_ONLY:-}" ]] || { echo "==> Profile: $profile"; exit 0; }

# --- Build -------------------------------------------------------------------
[[ -f "$REPO_DIR/archman.db" ]] || { echo "No package repo in $REPO_DIR: run scripts/build-packages.sh first." >&2; exit 1; }

mkarchiso -v -r -w "$work/build" -o "$out" "$profile" 2>&1 | tee "$work/build.log"

# pacman carries on when a hook fails, so check for that here.
if grep -n 'command failed to execute correctly' "$work/build.log"; then
    echo "error: a pacman hook failed while building the image" >&2
    exit 1
fi

iso="${vars[DISTRO_ID]}-$rice-${vars[ISO_VERSION]}-x86_64.iso"
(cd "$out" && sha256sum "$iso" > "$iso.sha256")
echo "==> $out/$iso ($(du -h "$out/$iso" | cut -f1))"
