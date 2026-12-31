#!/usr/bin/env bash
# Build ISOs from any Linux distribution, in a throwaway Arch container.
# Works with rootless podman (no sudo needed) or docker.
#
# Usage: scripts/container-build.sh <rice>... [--fast]     ("all" builds every edition)
#
# ISOs end up in ./out. Packages are cached in ~/.cache/archman.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
image=docker.io/library/archlinux:base-devel

if [[ -z "${ARCHMAN_IN_CONTAINER:-}" ]]; then
    [[ $# -gt 0 ]] || { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1; }
    engine="$(command -v podman || command -v docker)" || { echo "Install podman or docker first." >&2; exit 1; }
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/archman"
    mkdir -p "$cache/pkg" "$cache/repo" "$cache/work" "$root/out"
    exec "$engine" run --rm --privileged \
        -v "$root:/src:ro" -v "$root/out:/out" -v "$cache/repo:/repo" -v "$cache/work:/work" \
        -v "$cache/pkg:/var/cache/pacman/pkg" -e ARCHMAN_IN_CONTAINER=1 -e ISO_VERSION \
        "${ARCHMAN_IMAGE:-$image}" /src/scripts/container-build.sh "$@"
fi

# --- Inside the container ---
trap 'chown -R "$(stat -c %u:%g /src)" /out' EXIT
sed -i 's/^\[options\]/[options]\nDisableDownloadTimeout/' /etc/pacman.conf
pacman -Syu --noconfirm --needed archiso grub
/src/scripts/build-packages.sh /repo

fast=() rices=()
for arg in "$@"; do
    case "$arg" in
        --fast) fast=(--fast) ;;
        all)    for dir in /src/rices/*/; do rices+=("$(basename "$dir")"); done ;;
        *)      rices+=("$arg") ;;
    esac
done

run=(env REPO_DIR=/repo WORK_DIR=/work OUT_DIR=/out)
if [[ "$(awk 'NR == 1 { print $3 }' /proc/self/uid_map)" -lt 4294967295 ]]; then
    # Rootless: our "root" may not mount devtmpfs, so use mkarchiso's own
    # unprivileged mode, with a nested user namespace for an ordinary user.
    echo 'builder:2000:63000' | tee /etc/subuid > /etc/subgid
    chmod u+s /usr/bin/newuidmap /usr/bin/newgidmap    # file capabilities do not survive rootless image layers
    chown builder: /work
    chown -R builder: /out
    chmod 1777 /var/cache/pacman/pkg
    run=(setpriv --reuid=builder --regid=builder --init-groups env HOME=/home/builder "${run[@]:1}")
fi
for rice in "${rices[@]}"; do
    "${run[@]}" /src/build.sh "$rice" "${fast[@]}"
done
