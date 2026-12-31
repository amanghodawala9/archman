#!/usr/bin/env bash
# Fast checks that need no ISO build. Runs on Arch with shellcheck and hyprland.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "==> shellcheck"
mapfile -t scripts < <(grep -rlE '^#!/usr/bin/env bash' build.sh scripts airootfs)
shellcheck --severity=warning "${scripts[@]}"

export WORK_DIR; WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
chmod 755 "$WORK_DIR"
id checker &>/dev/null || useradd -M checker

for dir in rices/*/; do
    rice="$(basename "$dir")"
    RENDER_ONLY=1 ./build.sh "$rice"
    profile="$WORK_DIR/$rice/profile"

    echo "==> $rice: Hyprland config"
    chmod -R a+rX "$WORK_DIR"
    config="$profile/airootfs/etc/skel/.config/hypr/hyprland.lua"
    result="$(setpriv --reuid=checker --regid=checker --clear-groups env HOME="$profile/airootfs/etc/skel" \
        XDG_RUNTIME_DIR=/tmp Hyprland --verify-config -c "$config" 2>&1 || true)"
    grep -qx 'config ok' <<< "$result" || { echo "$result" >&2; exit 1; }

    echo "==> $rice: packages exist"
    # Everything except our own packages must be in the Arch repositories
    grep -vxFf <(basename -a pkgs/*/) "$profile/packages.x86_64" | xargs pacman -Sp --print-format %n >/dev/null
done
echo "==> All good"
