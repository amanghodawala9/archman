# Archman

Arch Linux with Hyprland, set up and ready to use. Boot the ISO, click through a
graphical installer, and you have a finished desktop. There are four editions, each with
its own look and its own ISO.

| Edition | Look | Bar | Tiling |
|---|---|---|---|
| **catppuccin** (Mocha) | Soft corners, gentle blur | Floating pills, top | Dwindle |
| **tokyonight** (Neon) | Glowing gradient borders | Full width, top | Scrolling columns |
| **gruvbox** (Retro) | Square, solid, no blur; easy on old laptops | Sidebar, left | Master and stack |
| **rosepine** (Rosewood) | Wide gaps, frosted glass | Dock, bottom | Dwindle |

## Install

1. Download an ISO from **Releases**, or from the latest **Build ISOs** run under **Actions**.
2. Write it to a USB stick (this erases the stick):
   `sudo dd if=archman-….iso of=/dev/sdX bs=4M status=progress oflag=sync`.
   Ventoy, balenaEtcher and Rufus (in DD mode) work too.
3. Turn off Secure Boot in the firmware settings, then boot from the stick.
4. The installer opens by itself. It works offline, with BIOS and UEFI, next to an existing
   system, and with full disk encryption.

If the screen stays black, pick **safe graphics** in the boot menu.

## What you get

- **Sound**: PipeWire, with firmware for recent Intel and AMD laptops.
- **Wi-Fi and Bluetooth**: NetworkManager and BlueZ with a network menu in the bar.
  Firmware for Intel, Realtek, MediaTek, Atheros, Broadcom and Marvell is included.
- **Graphics**: Intel, AMD and virtual machines. NVIDIA is not supported.
- **Apps**: Firefox, Kitty, Thunar, mpv, image and PDF viewers, a text editor, Flatpak.
- **System**: Btrfs with compression, compressed swap in RAM, the Arch repositories with
  multilib, and `yay` for the AUR.

Some older Broadcom cards (BCM4360, common in 2013–2015 MacBooks) need a driver that breaks
other Broadcom cards, so it is not preinstalled. Connect by cable or phone tethering and run
`sudo pacman -S broadcom-wl-dkms`, then restart.

## Everyday shortcuts

| Keys | Action |
|---|---|
| Super + Space | App launcher |
| Super + Return | Terminal |
| Super + Q | Close window |
| Super + 1…0 | Switch workspace (add Shift to take the window along) |
| Super + V | Clipboard history |
| Super + Shift + S | Screenshot of a region |
| Super + W | Change wallpaper |
| Super + Escape | Power menu |
| **Super + /** | **List every shortcut** |

Put your own settings in `~/.config/hypr/user.lua`; it is loaded last and wins. To update
everything, run `update` in a terminal.

## Build it yourself

With podman (no root needed) or docker, on any distribution:

```sh
scripts/container-build.sh catppuccin          # or "all"; the ISO lands in ./out
scripts/container-build.sh catppuccin --fast   # larger ISO, quicker build, for testing
```

GitHub Actions builds all four on every push to `main` and keeps them for 14 days as
artifacts. It publishes a release on the 1st of each month, or when you start the workflow
by hand with **Publish a GitHub release** ticked.

## Layout

[ARCHITECT.md](ARCHITECT.md) explains how it all works, from the build to the installed system,
with diagrams of each stage and a one-line description of every file.

![Archman at a glance](docs/at-a-glance.svg)

```
distro.conf          name and URL: change these to rebrand
packages.x86_64      packages in every edition
rices/<edition>/     theme.conf (palette), wallpaper, and config that differs
skel/                config shared by all editions, copied to each user's home
airootfs/            system files: services, installer, login screen, helper scripts
pkgs/                packages Arch does not ship (Calamares, yay, cursor theme)
profile/             archiso profile and boot menus
build.sh             fills in the theme and runs mkarchiso
scripts/check.sh     quick checks: shellcheck, Hyprland config, package names
docs/                diagrams for ARCHITECT.md
```

`@@KEY@@` in any file is replaced by the value from `theme.conf` or `distro.conf`.
To add an edition, copy a directory in `rices/`, change its `theme.conf`, and add its name to
the list in `.github/workflows/build.yml`.
