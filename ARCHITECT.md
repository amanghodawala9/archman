# Archman architecture

How the project works, from source files to an installed computer. For installing and
everyday use, read [README.md](README.md).

**Contents:**
[1. The idea](#1-the-idea) ·
[2. Directory map](#2-directory-map) ·
[3. Building an ISO](#3-building-an-iso) ·
[4. Templates and editions](#4-templates-and-editions) ·
[5. Packages](#5-packages) ·
[6. The live session](#6-the-live-session) ·
[7. The installer](#7-the-installer) ·
[8. The installed system](#8-the-installed-system) ·
[9. The desktop](#9-the-desktop) ·
[10. GitHub Actions](#10-github-actions) ·
[11. How to change things](#11-how-to-change-things) ·
[12. Debugging](#12-debugging) ·
[13. Pitfalls and why the code looks that way](#13-pitfalls-and-why-the-code-looks-that-way) ·
[14. Limits and test status](#14-limits-and-test-status)

## 1. The idea

Archman is Arch Linux with Hyprland already configured. It uses the normal Arch
repositories and adds a graphical installer, a theme and a few helper commands.
Four rules explain most of the design:

1. **The live system is the installed system.** The installer copies the ISO's root
   filesystem to disk and then removes the live-only parts. That is why installation works
   offline, and why what you see in the live session is what you get.
2. **One shared base, four thin editions.** An edition (a "rice") is a palette, a wallpaper
   and four config files. Everything else is shared.
3. **Themes are applied at build time.** Placeholders such as `@@ACCENT@@` become real
   values while the ISO is built. The installed system has plain config files and no theme engine.
4. **Users' files belong to users.** Desktop config is copied into each home directory when
   the account is created. System updates never overwrite it.

```mermaid
flowchart LR
    A[Source files] -->|build.sh| B[archiso profile]
    P["pkgs/ recipes"] -->|build-packages.sh| R[(Local pacman repo)]
    B --> M[mkarchiso]
    R --> M
    X[(Arch repositories)] --> M
    M --> I[ISO]
    I -->|boot| L[Live session]
    L -->|Calamares| D[Installed system]
```

### Main components

| Component | Job |
|---|---|
| archiso (`mkarchiso`) | Turns a profile directory into a bootable ISO |
| Calamares | Graphical installer |
| Hyprland | Wayland compositor: windows, shortcuts, animations. Configured in Lua |
| SDDM | Login screen |
| Waybar, Rofi, SwayNC, SwayOSD | Bar, menus, notifications, volume and brightness pop-ups |
| PipeWire and WirePlumber | Sound |
| NetworkManager with wpa_supplicant | Wired, Wi-Fi and mobile networks |
| GRUB | Boot loader of the installed system |

## 2. Directory map

| Path | Contents | Ends up in |
|---|---|---|
| `distro.conf` | Name, ID and URL | Template variables |
| `packages.x86_64` | Packages in every edition | Installed into the image |
| `rices/<edition>/` | Palette, wallpaper, bar, menu and window look | Template variables, `/etc/skel` |
| `skel/` | Desktop config shared by all editions | `/etc/skel`, then each user's home |
| `airootfs/` | System files: services, installer, login theme, commands | `/` |
| `profile/` | archiso profile: boot menus, build-time pacman config | The ISO itself |
| `pkgs/` | Build recipes for packages Arch does not ship | Local pacman repo |
| `build.sh` | Renders one edition and runs `mkarchiso` | |
| `scripts/build-packages.sh` | Builds `pkgs/` into a local repo | |
| `scripts/container-build.sh` | Runs a full build in an Arch container | |
| `scripts/check.sh` | Fast checks without building an ISO | |
| `scripts/wallpapers.py` | Draws the wallpapers from the palettes | `rices/*/wallpaper.jpg` |
| `.github/workflows/build.yml` | Builds and releases on GitHub | |

`repo/`, `work/` and `out/` are build output and are ignored by git.

## 3. Building an ISO

### `build.sh <edition> [--fast]`

1. **Load variables** from `distro.conf` and `rices/<edition>/theme.conf`.
2. **Assemble the profile** in `work/<edition>/profile`, in this order. Later files win:
   1. `profile/`
   2. `airootfs/` → `airootfs/`
   3. `skel/` → `airootfs/etc/skel/`
   4. `rices/<edition>/skel/` → `airootfs/etc/skel/`
3. **Place the images**: the wallpaper goes to `/usr/share/backgrounds/<id>/` and to the
   installer's welcome page; the logo is copied to the installer.
4. **Write the package list**: `packages.x86_64` plus the optional `rices/<edition>/packages`.
5. **Fill in the placeholders**. The build stops if an unknown one is left.
6. **Run `mkarchiso`**, which installs the packages into an empty root, compresses it to
   squashfs and creates the ISO.
7. **Look for failed pacman hooks** in the log. Pacman itself carries on after a failed hook,
   so without this step a broken image would look like a success.
8. **Write a SHA-256 file** next to the ISO.

By default the image is compressed with xz (smaller, slow). `--fast` uses light zstd
compression, which gives a larger ISO in much less time. Use it for testing.

| Variable | Meaning | Default |
|---|---|---|
| `REPO_DIR` | Local package repo | `./repo` |
| `WORK_DIR` | Scratch space | `./work` |
| `OUT_DIR` | Where ISOs go | `./out` |
| `ISO_VERSION` | Version in the file name | Today's date (UTC) |
| `RENDER_ONLY=1` | Stop after step 5 | Off |

### `finalize-build`: the last step inside the image

mkarchiso has no supported "run this at the end" script, so the project uses a pacman hook,
`zz-archman-build.hook`. It runs `/usr/local/lib/archman/finalize-build` inside the new
root after all packages are installed. The script:

- deletes its own hook, so it never runs again
- installs the mirror list and generates the `en_US.UTF-8` locale
- rebuilds the font cache, dconf database and icon cache
- enables the system services, and PipeWire for every user
- creates the `live` user (from the finished `/etc/skel`) and locks the root account

### `scripts/container-build.sh <edition>…|all [--fast]`

The easiest way to build on any distribution. It starts a throwaway Arch container with
podman or docker, builds the packages, then runs `build.sh` for each edition. The project is
mounted read-only. Packages, repo and work files live in `~/.cache/archman`; ISOs go to `./out`.
Set `ARCHMAN_IMAGE` to use another container image.

With rootless podman, "root" in the container may not mount some filesystems. The script
detects this and runs the build as an ordinary user, which makes mkarchiso use its own
unprivileged mode. In a real-root container, as on GitHub, it builds directly.

## 4. Templates and editions

### Placeholders

Every `KEY=value` in `distro.conf` or `theme.conf` can be used as `@@KEY@@` in any text file of
the profile. Six-digit colours also get an `_RGB` form:

| In `theme.conf` | Placeholder | Result |
|---|---|---|
| `BASE=1e1e2e` | `#@@BASE@@` | `#1e1e2e` |
| `BASE=1e1e2e` | `rgba(@@BASE_RGB@@, 0.8)` | `rgba(30, 30, 46, 0.8)` |

`build.sh` adds `RICE`, `REPO_DIR`, `ISO_VERSION`, `ISO_LABEL` and `SQUASHFS_OPTIONS`.
Single percent signs, such as `%INSTALL_DIR%` in the boot menus, belong to mkarchiso instead.

### Theme keys

| Keys | Purpose |
|---|---|
| `RICE_TITLE`, `RICE_DESC` | Name shown to users, and a description (not displayed anywhere yet) |
| `BASE`, `MANTLE`, `SURFACE`, `OVERLAY` | Backgrounds, from windows to borders |
| `TEXT`, `MUTED` | Main and secondary text |
| `ACCENT`, `ACCENT2` | Highlights and gradients |
| `RED` `GREEN` `YELLOW` `BLUE` `MAGENTA` `CYAN` | Terminal and status colours |
| `ROUNDING`, `TERM_OPACITY` | Corner radius and terminal transparency |
| `FONT_UI`, `PROMPT`, `BTOP_ROUNDED`, `NOTIFY_Y` | Font, shell prompt symbol, btop corners, notification position |

One palette therefore themes the desktop, terminal, GTK and Qt apps, login screen, lock
screen and installer.

### What makes each edition different

| Edition | Title | Bar | Tiling | Corners | Blur |
|---|---|---|---|---|---|
| `catppuccin` | Mocha | Floating pills, top | Dwindle | 14 px | Gentle |
| `tokyonight` | Neon | Full width, top | Scrolling columns | 8 px | Yes, with glow |
| `gruvbox` | Retro | Sidebar, left | Master and stack | Square | None |
| `rosepine` | Rosewood | Dock, bottom | Dwindle | 20 px | Frosted glass |

Each edition has its own `hypr/theme.lua`, `waybar/config.jsonc`, `waybar/style.css` and
`rofi/theme.rasi`. The wallpapers are original art drawn by `scripts/wallpapers.py`
(needs `rsvg-convert` and ImageMagick), so they can be redistributed freely.

## 5. Packages

`packages.x86_64` is grouped by purpose: base, firmware, boot and disks, graphics, audio,
network, desktop, fonts, applications and virtual machine guests.

- **Firmware** uses Arch's split packages and leaves out `linux-firmware-nvidia`.
- **Graphics** covers Intel, AMD and virtual machines. NVIDIA is not supported.
- **Guest tools** for QEMU, VirtualBox and VMware are all in the ISO. The installer
  removes the ones a computer does not need.

### Packages from `pkgs/`

| Package | Why it is here |
|---|---|
| `calamares` | The installer. Carries two patches, described below |
| `ckbcomp` | Used by Calamares for its keyboard page |
| `yay-bin` | Installs packages from the AUR |
| `bibata-cursor-theme-bin` | Mouse cursor |

`build-packages.sh` builds them as an unprivileged user, because `makepkg` refuses root, and
collects them in a pacman repo named `archman`. A package is skipped if that version is
already there, so **raise `pkgrel` whenever you change a recipe or patch**.

| Calamares patch | Fixes |
|---|---|
| `lowercase-fs-names.patch` | The disk library says "Btrfs" where Calamares' own modules expect "btrfs". Without it, `/home` is missing from `/etc/fstab` and nobody can log in |
| `dark-partition-labels.patch` | Partition labels were always black, so unreadable on dark themes |

The local repo exists only during the build. The installed system knows only the official Arch
repositories, so these packages do not update through pacman unless the user gets them
from the AUR.

## 6. The live session

```mermaid
flowchart TD
    A[Firmware] --> B{Boot mode}
    B -->|BIOS| C[syslinux menu]
    B -->|UEFI| D[systemd-boot menu]
    C --> E[Kernel and archiso initramfs]
    D --> E
    E --> F[Squashfs with a RAM overlay]
    F --> G[SDDM logs in as live]
    G --> H[Hyprland]
    H --> I[archman-autostart]
    I --> J[Bar, notifications, applets]
    I --> K[Installer opens]
```

Both boot menus offer the same three ways to start: normal, **safe graphics** (`nomodeset`) and
**copy to RAM**, plus a memory test. The BIOS menu has a few extra tools.

Changes made in the live session live in RAM and are lost at power-off. These files exist
only for it, and the installer removes them:

| File in `airootfs/` | Purpose |
|---|---|
| `etc/sddm.conf.d/zz-live.conf` | Automatic login |
| `etc/sudoers.d/00-live` | sudo without a password |
| `etc/mkinitcpio.conf.d/archiso.conf` | Initramfs that can boot from the ISO |
| `etc/systemd/logind.conf.d/live.conf` | Never suspend during an installation |
| `etc/systemd/journald.conf.d/live.conf` | Keep logs in RAM |
| `etc/systemd/system/archman-live-keyring.service` | Prepare pacman's keys at boot |

Scripts that must behave differently in the live session check whether `/run/archiso` exists.

## 7. The installer

`archman-install` starts Calamares as root and passes on the Wayland and theme settings.
`etc/calamares/settings.conf` lists the pages and jobs; each job has a file in `modules/`.

**Pages:** Welcome → Location → Keyboard → Partitions → Users → Summary → Install → Finish

**Jobs, in order:**

| Job | What it does |
|---|---|
| `partition`, `mount` | Create, format and mount the disks |
| `unpackfs` | Copy the untouched live image (`/run/archiso/airootfs`) to disk |
| `machineid`, `fstab` | Unique machine ID and mount table |
| `locale`, `keyboard`, `localecfg` | Language, time zone, keyboard |
| **`shellprocess@prepare`** | Our script: turn the live copy into a normal system |
| `luksbootkeyfile`, `initcpiocfg` | Encryption key file and initramfs settings |
| `users`, `displaymanager` | Create the account and choose the Hyprland session |
| `networkcfg`, `hwclock` | Copy network settings and set the clock |
| `initcpio`, `grubcfg`, `bootloader` | Build the initramfs and install GRUB |
| **`shellprocess@finish`** | Our script: remove what is no longer needed |
| `umount` | Unmount cleanly |

Both scripts are `/usr/local/lib/archman/target-setup`, run inside the new system:

- **`prepare`** deletes the live-only files and the `live` user, and puts the kernel in
  `/boot`, which is empty in the image.
- **`finish`** uninstalls Calamares, the live boot tools and the guest tools of other
  virtual machines, creates fresh pacman keys, then deletes both setup scripts.

### Disk layout

The default is Btrfs; ext4 and XFS are also offered.

| Btrfs subvolume | Mounted at |
|---|---|
| `@` | `/` |
| `@home` | `/home` |
| `@cache` | `/var/cache` |
| `@log` | `/var/log` |

Btrfs is mounted with `compress=zstd:1` and `noatime`. This naming suits Timeshift and Snapper,
though neither is preinstalled. UEFI systems get a 512 MiB EFI partition at `/boot/efi`.

**Encryption** covers everything except the EFI partition, including `/boot`. GRUB asks for the
passphrase, then a key file inside the encrypted disk unlocks it for Linux, so the user types
it once. It uses LUKS1 because GRUB cannot unlock every LUKS2 setup.

## 8. The installed system

| Area | Setup |
|---|---|
| Accounts | First user is in `wheel` and uses sudo. Root is locked. Shell is zsh |
| Swap | Compressed swap in RAM (zram): half of memory, 8 GiB at most |
| Boot | GRUB with a 3-second menu. It looks for other systems such as Windows |
| Network | NetworkManager, with systemd-resolved for DNS and Avahi for `.local` names |
| Sound | PipeWire, replacing PulseAudio and JACK, started for each user on demand |
| Printing | CUPS, started on demand |
| Maintenance | Weekly SSD trim and package cache cleanup |
| Repositories | `core`, `extra` and `multilib` |
| Settings | `sysctl.d/99-archman.conf` tunes memory for zram and raises a limit some games need |

Arch's `filesystem` package owns `/etc/os-release`. The hook `90-archman-os-release.hook` puts
the Archman version back after each update of that package.

### Updates

Arch packages update normally. Archman's own files, such as the `archman-*` commands and the
login theme, belong to no package. **They stay as they were at installation**, and a new ISO
does not change existing installations. Shipping them as an `archman-desktop` package in an
online repository would solve this, if it becomes a need.

## 9. The desktop

### Startup

SDDM starts Hyprland, which reads `~/.config/hypr/hyprland.lua` and runs `archman-autostart`.
That starts the bar, wallpaper, notifications, volume pop-ups, idle handling, clipboard
history, network and Bluetooth applets and the password prompt service. On the first
login it also shows a short welcome message.

### Hyprland config

| File | Contents | Who edits it |
|---|---|---|
| `hyprland.lua` | Input, shortcuts, window rules | Project, shared |
| `theme.lua` | Look, animations, tiling layout | Project, per edition |
| `user.lua` | Personal settings, loaded last so they win | The user |

- **Shortcuts** go through the helper functions `bind` and `run`, which take a description.
  `Super + /` lists every shortcut that has one, so the list is never out of date.
- **Keyboard layout** is read from `/etc/X11/xorg.conf.d/00-keyboard.conf`, which the installer
  writes. In the live session a file watcher reloads Hyprland when it changes, so passwords
  are typed with the chosen layout.

### Waybar

`modules.jsonc` defines every module once. Each edition's `config.jsonc` chooses which to show,
where, and what to override. `style.css` sets the look and `colors.css` the palette.

### Commands

| Command | Does |
|---|---|
| `archman-autostart` | Starts the desktop's programs at login |
| `archman-install` | Opens the installer (live session only) |
| `archman-keys` | Searchable list of shortcuts |
| `archman-wifi` | Wi-Fi menu. The password goes through stdin, so it never shows in the process list |
| `archman-powermenu` | Lock, suspend, log out, restart, shut down |
| `archman-screenshot` | `region`, `screen` or `edit` |
| `archman-wallpaper` | `restore`, `pick` or `set <file>` |
| `archman-nightlight` | Warmer screen colours on or off |
| `archman-update` | Updates Arch, AUR and Flatpak packages. Alias: `update` |

The current wallpaper is a link at `~/.local/state/archman/wallpaper`. The lock screen
follows the same link.

### Idle

Locks after 5 minutes, turns the screen off after 6 and suspends after 30. The live session
does none of these.

### Other config in `skel/`

`kitty` (terminal), `starship.toml` and `.zshrc` (shell), `gtk-3.0`, `gtk-4.0` and `qt6ct` (app
themes), `btop`, `fastfetch`, `swaync`, `swayosd`, `rofi`, and `mimeapps.list` (default apps).
Personal shell settings go in `~/.zshrc.local`.

## 10. GitHub Actions

```mermaid
flowchart LR
    C[check] --> I
    P[packages] --> I["iso (one job per edition)"]
    I --> R[release]
```

| Job | What it does |
|---|---|
| `check` | Runs `scripts/check.sh` and lists the editions found in `rices/` |
| `packages` | Builds `pkgs/`. Cached until the recipes change or a new month starts |
| `iso` | Builds all editions in parallel, each in its own privileged Arch container |
| `release` | Publishes a GitHub release |

| Trigger | Result |
|---|---|
| Push to `main` (except docs and licence only) | ISOs as artifacts, kept 14 days |
| Pull request | The same |
| 1st of each month, 03:00 UTC | ISOs and a release |
| Started by hand | Choose the edition, and whether to publish a release |

GitHub limits release files to 2 GiB. Larger ISOs are split, and the release notes say how to
join them. The packages are rebuilt monthly because Arch's libraries keep moving, and an old
Calamares build could stop working with newer ones.

`check.sh` runs shellcheck, renders every edition (which catches unknown placeholders), has
Hyprland validate each config, and confirms that every package exists in the Arch repositories.

## 11. How to change things

| Goal | Change |
|---|---|
| Add an app to all editions | `packages.x86_64` |
| Add an app to one edition | `rices/<edition>/packages` (create the file) |
| Change colours | `rices/<edition>/theme.conf`, then run `scripts/wallpapers.py <edition>` |
| Change a shortcut | `skel/.config/hypr/hyprland.lua` |
| Change the bar | `rices/<edition>/skel/.config/waybar/` |
| Enable a system service | `airootfs/usr/local/lib/archman/finalize-build` |
| Change installer pages or defaults | `airootfs/etc/calamares/` |
| Add a file to the system | The same path under `airootfs/`. Programs in `/usr/local/bin` are made executable by the build |
| Change the logo | `airootfs/usr/share/icons/hicolor/scalable/apps/archman.svg` |

### Add an edition

1. Copy a directory in `rices/` and choose a short lowercase name.
2. Edit `theme.conf`, replace `wallpaper.jpg` and adjust the files in `skel/`.
3. Run the checks. The build and GitHub's "all" find the new directory by themselves.
4. To build it on its own by hand on GitHub, add it to the `rice` options in `build.yml`.
5. To draw its wallpaper with `wallpapers.py`, add a function with the same name there. Without
   one, always give that script the names of the editions to draw.

### Rename the distro

`distro.conf` controls every name a user sees: ISO files, boot menus, installer, hostname and `os-release`. Internal names, such as the `archman-*` commands and theme
folders, are written out in the files and need a search and replace.

### Test a change

```sh
scripts/container-build.sh gruvbox --fast    # then boot the ISO in a virtual machine
```

Run `scripts/check.sh` as root on Arch or in an Arch container with `shellcheck` and
`hyprland` installed. It adds a user named `checker`, so a container is the better place.

After changing the installer, `finalize-build` or `target-setup`, always do a full installation
and boot the result. Some of the bugs below only appeared after the first restart.

## 12. Debugging

| Problem | Look at |
|---|---|
| Build fails | `work/<edition>/build.log`, or `~/.cache/archman/work/<edition>/build.log` for container builds |
| What a template turned into | `RENDER_ONLY=1 ./build.sh <edition>`, then `work/<edition>/profile/` |
| Installation fails | `/root/.cache/calamares/session.log` in the live session |
| A service failed | `systemctl --failed`, `journalctl -b -p err` |
| Hyprland config error | `hyprctl configerrors` |

## 13. Pitfalls and why the code looks that way

Each of these was a real bug or build failure. Read this before simplifying the code.

| Code | Reason |
|---|---|
| `dd` copies the kernel in `target-setup` | The installer leaves holes in files in place of zeroes, and `cp`, `install` and `cat` keep them on Btrfs. GRUB cannot read a file ending in a hole, so the system did not boot |
| `fc-cache -sf` in `finalize-build` | mkarchiso fixes file timestamps, so fontconfig trusted a half-finished cache and most fonts and icons were missing |
| "Btrfs" with a capital in `partition.conf` | The name must match the disk library exactly, or the installer rejects it |
| `GRUB_DISABLE_BOOTNEXT` | GRUB otherwise adds a menu entry for every device the firmware knows |
| `build.sh` searches the log for hook errors | Pacman does not fail when a hook does |
| `syslinux.cfg` is a single include | BIOS boot stops at a bare prompt if this file does not lead to a menu |
| Module widths in gruvbox's `style.css` | Custom modules do not stretch across a vertical bar, so icons were cut off. Test every edition after changing shared modules |
| setuid on `newuidmap` in `container-build.sh` | File capabilities are lost in rootless containers |

## 14. Limits and test status

**By design**

- No NVIDIA support, and Secure Boot must be off.
- 64-bit Intel and AMD only. The installer asks for 2 GB of RAM and 15 GB of disk space.
- Older Broadcom Wi-Fi (BCM4360) needs a driver installed by hand; see the README.
- Archman's own files do not update after installation (section 8).

**Tested in virtual machines (December 2026)**

- All four editions boot to the live desktop with no failed services.
- Full installations that boot and log in: UEFI with Btrfs, UEFI with encrypted Btrfs, BIOS with
  Btrfs, and BIOS with ext4.
- Sound output, and joining a simulated WPA2 Wi-Fi network.

**Not tested yet**

- Any real hardware.
- Installing next to another system, manual partitioning, XFS, and swap options.
- Bluetooth, suspend, printing and keyboard layouts other than US.
- The safe graphics and copy-to-RAM boot entries.
