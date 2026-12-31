#!/usr/bin/env bash
# Build the packages in pkgs/ that are not in the official Arch repositories
# and collect them in a local pacman repo. Runs as root inside an Arch container
# (makepkg refuses root, so the work is done as the unprivileged "builder" user).
#
# Usage: scripts/build-packages.sh [repo-dir]     (default: ./repo)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$(mkdir -p "${1:-$root/repo}" && cd "${1:-$root/repo}" && pwd)"

[[ $EUID -eq 0 ]] || { echo "Run as root (inside an Arch container)." >&2; exit 1; }

id builder &>/dev/null || useradd -m builder
echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
pacman -Syu --noconfirm --needed base-devel git

build="$(mktemp -d /var/tmp/archman-pkgs.XXXXXX)"
trap 'rm -rf "$build"' EXIT
mkdir "$build/out"
cp -R "$root"/pkgs/. "$build/"
chown -R builder: "$build"

for dir in "$root"/pkgs/*/; do
    name="$(basename "$dir")"
    # shellcheck source=/dev/null disable=SC2154
    ver="$(source "$dir/PKGBUILD"; echo "$pkgver-$pkgrel")"
    if compgen -G "$repo/$name-$ver-*.pkg.tar.zst" >/dev/null; then
        echo "==> $name $ver already built"
        continue
    fi
    echo "==> Building $name $ver"
    rm -f "$repo/$name"-[0-9]*.pkg.tar.zst
    (cd "$build/$name" && sudo -u builder env PKGDEST="$build/out" PKGEXT=.pkg.tar.zst \
        OPTIONS='(strip !debug !docs)' MAKEFLAGS="-j$(nproc)" \
        makepkg --syncdeps --noconfirm --needed)
    cp "$build"/out/"$name"-[0-9]*.pkg.tar.zst "$repo/"
done

# Rebuild the database from scratch so it never lists packages that are gone.
rm -f "$repo"/archman.{db,files}*
repo-add -q "$repo/archman.db.tar.gz" "$repo"/*.pkg.tar.zst
echo "==> Repo ready: $repo"
