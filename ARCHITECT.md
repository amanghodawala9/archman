# Archman architecture

How the project works, from source files to an installed computer. For installing and
everyday use, read [README.md](README.md).

## Contents

- [1. The idea](#1-the-idea)
- [2. Directory map](#2-directory-map)
- [3. Building an ISO](#3-building-an-iso)
- [4. Templates and editions](#4-templates-and-editions)
- [5. Packages](#5-packages)
- [6. The live session](#6-the-live-session)
- [7. The installer](#7-the-installer)
- [8. The installed system](#8-the-installed-system)
- [9. The desktop](#9-the-desktop)
- [10. GitHub Actions](#10-github-actions)
- [11. How to change things](#11-how-to-change-things)
- [12. Debugging](#12-debugging)
- [13. Pitfalls and why the code looks that way](#13-pitfalls-and-why-the-code-looks-that-way)
- [14. Limits and test status](#14-limits-and-test-status)
- [15. Every file, one line each](#15-every-file-one-line-each)

### Diagrams in this guide

| Diagram | Shows | Section |
|---|---|---|
| [at-a-glance.svg](docs/at-a-glance.svg) | The six stages from repository to installed system | 1 |
| [overview.svg](docs/overview.svg) | Source files and packages going through mkarchiso | 1 |
| Build pipeline (Mermaid) | Every step of a build, inside and outside the image | 3 |
| Profile layering (Mermaid) | Which source directory wins when `build.sh` assembles a profile | 4 |
| [editions.svg](docs/editions.svg) | The four editions side by side, and what they share | 4 |
| [live-boot.svg](docs/live-boot.svg) | What happens when the ISO boots | 6 |
| [installer.svg](docs/installer.svg) | Installer pages and jobs, with Archman's two steps | 7 |
| Installed boot chain (Mermaid) | Firmware to desktop on the installed system | 8 |
| Who owns which file (Mermaid) | What updates change and what they never touch | 8 |
| Desktop startup (Mermaid) | Hyprland config order and the programs started at login | 9 |
| [workflow.svg](docs/workflow.svg) | The GitHub Actions jobs | 10 |

The three poster diagrams (`at-a-glance`, `editions`, `installer`) were designed in Canva
([editable design](https://www.canva.com/d/lLw9Pak9pmI1nl3), private to the repository owner)
and redrawn as SVG so they stay sharp and can be edited as text. The Mermaid diagrams render
directly on GitHub.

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

![Archman at a glance: repository, build, ISO, live session, installer, installed system](docs/at-a-glance.svg)

![Diagram: source files and packages go through mkarchiso into an ISO, which boots a live session and installs the system](docs/overview.svg)

### Main components

| Component | Job |
|---|---|
| archiso (`mkarchiso`) | Turns a profile directory into a bootable ISO |
| Calamares | Graphical installer |
| Hyprland | Wayland compositor: windows, shortcuts, animations. Configured in Lua |
| SDDM | Login screen |
| Waybar, Rofi, SwayNC, SwayOSD | Bar, menus, notifications, volume and brightness pop-ups |
| Hypridle, Hyprlock | Idle handling and the lock screen |
| PipeWire and WirePlumber | Sound |
| NetworkManager with wpa_supplicant | Wired, Wi-Fi and mobile networks |
| GRUB | Boot loader of the installed system |
| syslinux and systemd-boot | Boot menus of the ISO (BIOS and UEFI) |

## 2. Directory map

| Path | Contents | Ends up in |
|---|---|---|
| `distro.conf` | Name, ID and URL | Template variables |
| `packages.x86_64` | Packages in every edition | Installed into the image |
| `docs/` | Diagrams for this document | Not in the ISO |
| `rices/<edition>/` | Palette, wallpaper, bar, menu and window look | Template variables, `/etc/skel` |
| `skel/` | Desktop config shared by all editions | `/etc/skel`, then each user's home |
| `airootfs/` | System files: services, installer, login theme, commands | `/` |
| `profile/` | archiso profile: boot menus, build-time pacman config | The ISO itself |
| `pkgs/` | Build recipes for packages Arch does not ship | Local pacman repo |

**Scripts**

| Script | What it does |
|---|---|
| `build.sh` | Renders one edition and runs `mkarchiso` |
| `scripts/build-packages.sh` | Builds `pkgs/` into a local repo |
| `scripts/container-build.sh` | Runs a full build in an Arch container |
| `scripts/check.sh` | Fast checks without building an ISO |
| `scripts/wallpapers.py` | Draws the wallpapers from the palettes |
| `.github/workflows/build.yml` | Builds and releases on GitHub |

`repo/`, `work/` and `out/` are build output and are ignored by git.

Section 15 lists every file in the repository with its purpose.

## 3. Building an ISO

```mermaid
flowchart TD
    subgraph host ["On your machine: scripts/container-build.sh"]
        cb["Start a throwaway Arch container, project mounted read-only"]
        bp["build-packages.sh: makepkg each pkgs/ recipe as user builder"]
        repo[("Local repo 'archman' in ~/.cache/archman/repo")]
        cb --> bp --> repo
    end
    subgraph render ["build.sh: render the profile"]
        vars["Load distro.conf and rices/edition/theme.conf"]
        copy["Copy profile/, airootfs/, skel/, rices/edition/skel/ into work/edition/profile"]
        img["Place wallpaper and logo"]
        pk["Merge package lists"]
        fill["Replace every @@KEY@@, stop if one is unknown"]
        vars --> copy --> img --> pk --> fill
    end
    subgraph image ["mkarchiso"]
        pac["pacman installs all packages into an empty root"]
        hooks["Pacman hooks: os-release, then finalize-build"]
        sq["Compress the root to squashfs (xz, or zstd with --fast)"]
        iso(["archman-edition-YYYY.MM.DD-x86_64.iso"])
        pac --> hooks --> sq --> iso
    end
    check{"Hook failure in build.log?"}
    sum["Write the .sha256 file"]
    fail["Stop with an error"]
    repo --> pac
    fill --> pac
    iso --> check
    check -->|"No"| sum
    check -->|"Yes"| fail
```

### `build.sh <edition> [--fast]`

1. **Load variables** from `distro.conf` and `rices/<edition>/theme.conf`. Only keys in
   capitals are read; comments after a value and surrounding quotes are removed.
2. **Assemble the profile** in `work/<edition>/profile`, in this order. Later files win:
   1. `profile/`
   2. `airootfs/` → `airootfs/`
   3. `skel/` → `airootfs/etc/skel/`
   4. `rices/<edition>/skel/` → `airootfs/etc/skel/`
3. **Place the images**: the wallpaper goes to `/usr/share/backgrounds/<id>/wallpaper.jpg` and
   to the installer's welcome page; the logo is copied to the installer's branding.
4. **Write the package list**: `packages.x86_64` plus the optional `rices/<edition>/packages`,
   with comments and blank lines removed, sorted and without duplicates.
5. **Fill in the placeholders** with `sed` in every text file that has one. The build stops if
   an unknown one is left.
6. **Run `mkarchiso`**, which installs the packages into an empty root, compresses it to
   squashfs and creates the ISO. It needs the local repo; without `repo/archman.db` the build
   stops with a hint to run `build-packages.sh`.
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
| `ISO_VERSION` | Version in the file name | Today's date (UTC), or the date of `SOURCE_DATE_EPOCH` |
| `RENDER_ONLY=1` | Stop after step 5 | Off |

**Names.** The ISO file is `<DISTRO_ID>-<edition>-<ISO_VERSION>-x86_64.iso`. Its volume label is
`<DISTRO_ID>_<EDITION>` in capitals, cut to 32 characters (for example `ARCHMAN_CATPPUCCIN`).
`profile/profiledef.sh` sets both, plus the boot modes (`bios.syslinux` and
`uefi.systemd-boot`), the squashfs image type and the file permissions: everything in
`/usr/local/bin` and `/usr/local/lib/archman` is made executable, and the live sudoers file gets
mode 0440.

**Two pacman configurations.** `profile/pacman.conf` is used only while building. It knows
`core`, `extra` and the local `archman` repo, but not `multilib`, so no 32-bit package can be
listed in `packages.x86_64`. The installed system uses `airootfs/etc/pacman.conf`, which adds
`multilib` and drops the local repo.

### `finalize-build`: the last step inside the image

mkarchiso has no supported "run this at the end" script, so the project uses a pacman hook,
`zz-archman-build.hook`. It fires after the transaction that installs the `filesystem`
package, which is the single transaction that installs everything. The `zz-` prefix makes it
run after every other hook. It runs `/usr/local/lib/archman/finalize-build` inside the new root.
The script:

- deletes its own hook, so it never runs again
- installs the mirror list and generates the `en_US.UTF-8` locale
- sets the clock to UTC (the installer sets the real time zone)
- adds `mdns_minimal` to `/etc/nsswitch.conf`, so `.local` names resolve through Avahi
- rebuilds the font cache, dconf database and icon cache
- enables the system services and the graphical target, and PipeWire for every user
- removes Calamares' own menu entry, since `archman-install.desktop` replaces it
- creates the `live` user (from the finished `/etc/skel`) with no password, and locks root
- writes the stamp file `/usr/share/archman/finalized`

The other hook, `90-archman-os-release.hook`, fires in the same transaction and copies
Archman's `os-release` over the one from the `filesystem` package. It stays installed and does
the same after every later update of that package.

### `scripts/build-packages.sh [repo-dir]`

Runs as root in an Arch container. It creates a user `builder` (makepkg refuses root), updates
the system, and builds every directory in `pkgs/` with `makepkg --syncdeps`, without debug
packages or docs. A package whose exact `pkgver-pkgrel` file is already in the repo is skipped.
At the end it rebuilds `archman.db` from scratch, so the database never lists a package that is
gone.

### `scripts/container-build.sh <edition>…|all [--fast]`

The easiest way to build on any distribution. It starts a throwaway Arch container with
podman or docker, builds the packages, then runs `build.sh` for each edition. The project is
mounted read-only. Packages, repo and work files live in `~/.cache/archman`; ISOs go to `./out`.
Set `ARCHMAN_IMAGE` to use another container image. At the end the ISOs are handed back to the
owner of the project directory.

With rootless podman, "root" in the container may not mount some filesystems. The script
detects this from `/proc/self/uid_map` and runs the build as an ordinary user, which makes
mkarchiso use its own unprivileged mode. In a real-root container, as on GitHub, it builds directly.

## 4. Templates and editions

```mermaid
flowchart LR
    prof["profile/"] --> out
    air["airootfs/"] -->|"to /"| out
    skel["skel/"] -->|"to /etc/skel"| out
    rice["rices/edition/skel/"] -->|"to /etc/skel, wins"| out
    out["work/edition/profile"] --> sed{{"Replace @@KEY@@"}}
    dc[/"distro.conf"/] --> sed
    tc[/"rices/edition/theme.conf"/] --> sed
    bs[/"Values from build.sh"/] --> sed
    sed --> mk[["mkarchiso"]]
```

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
screen and installer. These files use placeholders: Kitty, Starship, Rofi, Waybar, SwayOSD,
SwayNC, btop, fastfetch, Hyprlock, GTK CSS, the Qt colour scheme, the SDDM theme, the Calamares
branding and slideshow, `os-release`, the hostname and the boot menus.

### What makes each edition different

![The four editions side by side, and what they share](docs/editions.svg)

| Edition | Title | Bar | Tiling | Corners | Blur |
|---|---|---|---|---|---|
| `catppuccin` | Mocha | Floating pills, top | Dwindle | 14 px | Gentle |
| `tokyonight` | Neon | Full width, top | Scrolling columns | 8 px | Yes, with glow |
| `gruvbox` | Retro | Sidebar, left | Master and stack | Square | None |
| `rosepine` | Rosewood | Dock, bottom | Dwindle | 20 px | Frosted glass |

Each edition has its own `hypr/theme.lua`, `waybar/config.jsonc`, `waybar/style.css` and
`rofi/theme.rasi`. The layouts add a few shortcuts of their own: Neon has Super + [ and ] to
scroll columns and Super + R to change column width; Retro has Super + M to make a window the
main one and Super + Shift + M to move the main area.

The wallpapers are original art drawn by `scripts/wallpapers.py` (needs `rsvg-convert` and
ImageMagick), so they can be redistributed freely. It reads each palette, draws a 3840×2160
SVG scene with one function per edition, and converts it to `wallpaper.jpg`. The random parts are seeded with the edition's name, so each drawing can be repeated exactly.

## 5. Packages

`packages.x86_64` is grouped by purpose: base, firmware, boot and disks, graphics, audio,
network, desktop, fonts, applications and virtual machine guests.

- **Firmware** uses Arch's split packages and leaves out `linux-firmware-nvidia`.
- **Graphics** covers Intel, AMD and virtual machines. NVIDIA is not supported.
- **Guest tools** for QEMU, VirtualBox and VMware are all in the ISO. The installer
  removes the ones a computer does not need.
- **Boot tools** for the ISO itself (`syslinux`, `memtest86+`, `edk2-shell`,
  `mkinitcpio-archiso`) are also removed by the installer.

### Packages from `pkgs/`

| Package | Version | Why it is here |
|---|---|---|
| `calamares` | 3.4.2 | The installer. Carries two patches, described below |
| `ckbcomp` | 1.250 | Used by Calamares for its keyboard page |
| `yay-bin` | 13.1.1 | Installs packages from the AUR |
| `bibata-cursor-theme-bin` | 2.0.7 | Mouse cursor |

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

![Diagram: firmware, boot menu, kernel, root filesystem, SDDM, Hyprland, archman-autostart, desktop with installer](docs/live-boot.svg)

### Boot menus

| Entry | Kernel options | BIOS | UEFI |
|---|---|---|---|
| Try or install | `quiet loglevel=3` | Default | Default |
| Safe graphics | `nomodeset` | Yes | Yes |
| Copy to RAM | `copytoram=y` (needs 8 GB or more) | Yes | Yes |
| Memtest86+ | | Yes | Yes |
| Boot existing OS, hardware info, reboot, power off | | Yes | No |

Both menus wait 5 seconds. The BIOS menu also listens on the first serial port. The kernel
finds the ISO by its UUID (`archisosearchuuid`), and the live initramfs
(`etc/mkinitcpio.conf.d/archiso.conf`) has the archiso hooks that mount the squashfs image with
a writable layer in RAM on top.

### What is different in the live session

Changes made in the live session live in RAM and are lost at power-off. These files exist
only for it, and the installer removes them:

| File in `airootfs/` | Purpose |
|---|---|
| `etc/sddm.conf.d/zz-live.conf` | Automatic login as `live`, straight into Hyprland. Logging out logs in again |
| `etc/sudoers.d/00-live` | sudo without a password |
| `etc/mkinitcpio.conf.d/archiso.conf` | Initramfs that can boot from the ISO |
| `etc/systemd/logind.conf.d/live.conf` | Never suspend during an installation, even when the lid closes |
| `etc/systemd/journald.conf.d/live.conf` | Keep logs in RAM |
| `etc/systemd/system/archman-live-keyring.service` | Prepare pacman's keys at boot, so `pacman` works in the live session |

The `live` user has no password and is in `wheel`, `video`, `audio`, `input` and `storage`.
Scripts that must behave differently in the live session check whether `/run/archiso` exists:

- `archman-autostart` opens the installer and reloads Hyprland whenever the installer writes
  a new keyboard layout, so passwords are typed with the layout the new system will use.
- Hypridle never locks, blanks or suspends.
- `archman-install` refuses to run anywhere else.

## 7. The installer

![The installer's pages, then its jobs in order, with Archman's prepare and finish steps](docs/installer.svg)

`archman-install` starts Calamares as root through sudo and passes on the Wayland display, the
cursor and the live user's Qt theme, so the installer looks like the rest of the desktop. It
does nothing if Calamares is already open. `etc/calamares/settings.conf` lists the pages and
jobs; each job has a file in `modules/`. Cancelling is possible until the installation starts.

**Pages:** Welcome → Location → Keyboard → Partitions → Users → Summary → Install → Finish

| Page | Settings in `modules/` |
|---|---|
| Welcome | Needs 2 GB of RAM and root. Also checks power and screen size. Internet is not needed |
| Location | UTC by default; suggests a time zone from the KDE GeoIP service when online |
| Keyboard | Guesses the layout; writes `/etc/X11/xorg.conf.d/00-keyboard.conf` and the console keymap |
| Partitions | Needs 15 GB. Btrfs by default, ext4 and XFS offered. Optional encryption (LUKS1). No swap partition by default |
| Users | One account, shell zsh, home directory readable only by the owner. The password needs at least one character. Names `root` and `live` are refused. The computer name defaults to `archman` |
| Finish | Offers to restart |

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

`unpackfs` reads `/run/archiso/airootfs`, the read-only image, in every boot mode including
copy to RAM. Changes made in the live session are therefore never copied to the new system.

Both scripts are `/usr/local/lib/archman/target-setup`, run inside the new system:

- **`prepare`** (up to 5 minutes) deletes the live-only files, the keyring service and the
  `live` user, and puts the kernel in `/boot`, which is empty in the image. It then checks that
  the kernel has no holes (see section 13) and that the kernel's mkinitcpio preset exists.
- **`finish`** (up to 15 minutes) uninstalls Calamares, `ckbcomp` and the live boot tools,
  and the guest tools of other virtual machines. It decides with `systemd-detect-virt`: QEMU
  and KVM keep the QEMU tools, VirtualBox its own, VMware its own, and a real computer none.
  It then creates fresh pacman keys, and deletes the installer's config, its launcher and both
  setup scripts.

The installer's look comes from `branding/archman/`: sidebar colours from the palette, a
1080×720 window, the wallpaper on the welcome page, and a slideshow of six shortcut tips that
changes every 9 seconds while the installation runs.

### Disk layout

The default is Btrfs; ext4 and XFS are also offered.

| Btrfs subvolume | Mounted at |
|---|---|
| `@` | `/` |
| `@home` | `/home` |
| `@cache` | `/var/cache` |
| `@log` | `/var/log` |
| `@swap` | Only if a swap file is chosen |

Btrfs is mounted with `compress=zstd:1` and `noatime`. This naming suits Timeshift and Snapper,
though neither is preinstalled. UEFI systems get a 512 MiB EFI partition at `/boot/efi`, and
GRUB is also copied to the firmware's fallback path, for computers that forget boot entries.

Swap on disk is optional (none, small, enough to suspend, or a file), because every system
already has compressed swap in RAM.

**Encryption** covers everything except the EFI partition, including `/boot`. GRUB asks for the
passphrase, then a key file inside the encrypted disk unlocks it for Linux, so the user types
it once. It uses LUKS1 because GRUB cannot unlock every LUKS2 setup.

## 8. The installed system

```mermaid
flowchart LR
    fw["Firmware, BIOS or UEFI"] --> grub["GRUB, 3-second menu with other systems"]
    grub -->|"Encrypted: asks the passphrase"| kern["Linux and initramfs"]
    kern -->|"Key file unlocks the disk"| sysd["systemd, graphical.target"]
    sysd --> sddm["SDDM with the Archman theme"]
    sddm --> hypr["Hyprland"]
    hypr --> auto["archman-autostart"]
```

| Area | Setup |
|---|---|
| Accounts | First user is in `wheel` (sudo), `users`, `lp`, `video`, `audio`, `input` and `storage`. Root is locked. Shell is zsh |
| Swap | Compressed swap in RAM (zram): half of memory, 8 GiB at most |
| Boot | GRUB with a 3-second menu. It looks for other systems such as Windows |
| Network | NetworkManager, with systemd-resolved for DNS and Avahi for `.local` names |
| Sound | PipeWire, replacing PulseAudio and JACK, started for each user on demand |
| Services | NetworkManager, ModemManager, resolved, timesyncd, Bluetooth, Avahi, power profiles, SDDM, and the guest service of the virtual machine if there is one |
| Maintenance | Weekly SSD trim and package cache cleanup |
| Repositories | `core`, `extra` and `multilib`, with three worldwide mirrors. `reflector` is installed for a ranked list |
| Settings | `sysctl.d/99-archman.conf` makes the kernel prefer zram swap and raises a limit some games need |
| App look | A system dconf database sets the dark GTK theme, Papirus icons, the cursor and fonts for GTK apps |

Arch's `filesystem` package owns `/etc/os-release`. The hook `90-archman-os-release.hook` puts
the Archman version back after each update of that package. `os-release` says `ID=archman`,
`ID_LIKE=arch`, and names the edition in `VARIANT` and `VARIANT_ID`.

### Updates

```mermaid
flowchart LR
    pacman["pacman -Syu or update"] -->|"Updates"| pkgs["Files owned by Arch packages"]
    pacman -.->|"Never touches"| local["Archman files from the ISO: /usr/local, /etc/calamares leftovers, SDDM theme, hooks"]
    pacman -.->|"Never touches"| home["Your home: ~/.config, user.lua, .zshrc.local"]
    iso["A newer ISO"] -.->|"Does not change"| installed["Existing installations"]
```

Arch packages update normally. `update` (`archman-update`) runs `yay -Syu`, which updates Arch
and AUR packages, then `flatpak update`. Archman's own files, such as the `archman-*` commands
and the login theme, belong to no package. **They stay as they were at installation**, and a
new ISO does not change existing installations. Shipping them as an `archman-desktop` package in
an online repository would solve this, if it becomes a need.

## 9. The desktop

### Startup

```mermaid
flowchart TD
    hl["Hyprland reads ~/.config/hypr/hyprland.lua"] --> th["require theme: edition look and layout"]
    th --> us["require user: your settings, if the file exists"]
    hl -->|"hyprland.start event"| auto["archman-autostart"]
    auto --> sysu["systemd user units: polkit agent, SwayNC"]
    auto --> bg["Wallpaper, Waybar, SwayOSD, Hypridle"]
    auto --> app["Network and Bluetooth applets, clipboard history, user folders"]
    auto --> live{"Live session?"}
    live -->|"Yes"| inst["Keyboard watcher and the installer"]
    live -->|"No, first login"| hello["Welcome notification, once"]
```

SDDM starts Hyprland, which reads `~/.config/hypr/hyprland.lua` and runs `archman-autostart`.
That starts the bar, wallpaper, notifications, volume pop-ups, idle handling, clipboard
history, network and Bluetooth applets and the password prompt service. On the first
login it also shows a short welcome message, and marks it shown in `~/.local/state/archman/welcomed`.

### Hyprland config

| File | Contents | Who edits it |
|---|---|---|
| `hyprland.lua` | Environment, input, shortcuts, window rules | Project, shared |
| `theme.lua` | Look, animations, tiling layout | Project, per edition |
| `user.lua` | Personal settings, loaded last so they win | The user |

- **Shortcuts** go through the helper functions `bind` and `run`, which take a description.
  `Super + /` lists every shortcut that has one, so the list is never out of date.
  `archman-keys` reads them with `hyprctl binds -j` and turns the modifier bits into names.
- **Keyboard layout** is read from `/etc/X11/xorg.conf.d/00-keyboard.conf`, which the installer
  writes. In the live session a file watcher reloads Hyprland when it changes, so passwords
  are typed with the chosen layout. `user.lua` can override it.
- **Environment**: Wayland for Qt and Electron apps, the qt6ct theme, the Bibata cursor, and
  `TERMINAL`, `BROWSER` and `EDITOR` (Neovim).
- **Input**: natural scrolling on touchpads, focus follows the mouse, and a three-finger
  horizontal swipe changes workspace.
- **Window rules**: apps cannot maximise themselves; small tools (volume, network, Bluetooth,
  calculator, settings, screenshot editor) float in the centre; the installer floats at
  1080×720; picture-in-picture windows float and stay on every workspace.
- **Media keys** go through SwayOSD, which shows the new level, and `playerctl`.

### Waybar

`modules.jsonc` defines every module once: menu, workspaces, window title, clock, volume,
network, Bluetooth, brightness, battery, power profile, tray, notifications and power. Each
edition's `config.jsonc` includes it and chooses which modules to show, where, and what to
override. `style.css` sets the look and imports `colors.css`, the palette.

Clicking the network module opens `archman-wifi`, the volume module opens the mixer, and the
notification module opens SwayNC's panel (right-click: do not disturb).

### Commands

| Command | Does |
|---|---|
| `archman-autostart` | Starts the desktop's programs at login |
| `archman-install` | Opens the installer (live session only) |
| `archman-keys` | Searchable list of shortcuts |
| `archman-wifi` | Wi-Fi menu. The password goes through stdin, so it never shows in the process list. A wrong password is not remembered; enterprise networks open the connection editor |
| `archman-powermenu` | Lock, suspend, log out, restart, shut down |
| `archman-screenshot` | `region`, `screen` or `edit`. Saves to `~/Pictures/Screenshots` and copies to the clipboard |
| `archman-wallpaper` | `restore`, `pick` (from `~/Pictures/Wallpapers`) or `set <file>` |
| `archman-nightlight` | Warmer screen colours on or off |
| `archman-update` | Updates Arch, AUR and Flatpak packages. Alias: `update` |

The current wallpaper is a link at `~/.local/state/archman/wallpaper`. The lock screen
follows the same link.

### Idle

Locks after 5 minutes, turns the screen off after 6 and suspends after 30. It also locks before
every suspend. The live session does none of these.

### Other config in `skel/`

| Config | Notes |
|---|---|
| `kitty` | Terminal. Palette in `theme.conf`; personal settings in `~/.config/kitty/user.conf` |
| `.zshrc`, `starship.toml` | Shell: history, completion, suggestions, syntax highlighting, fzf, zoxide, `eza` and `bat` aliases. Personal settings in `~/.zshrc.local` |
| `gtk-3.0`, `gtk-4.0`, `qt6ct` | App themes: dark adw-gtk3, Papirus icons, Inter and JetBrains Mono, accent colour |
| `rofi` | Launcher settings; each edition adds `theme.rasi` |
| `swaync`, `swayosd` | Notifications (position from `NOTIFY_Y`) and pop-ups |
| `btop`, `fastfetch` | System monitor and the summary shown in new terminals |
| `mimeapps.list`, `xfce4/helpers.rc` | Default apps, and the terminal Thunar opens |

### Login screen

The SDDM theme in `usr/share/sddm/themes/archman/` is written in QML. It shows the wallpaper,
a clock, the user and session pickers, a Caps Lock warning, and restart and shut down buttons.
Its colours, corner radius and font come from the palette through `theme.conf`.

## 10. GitHub Actions

![Diagram: check and packages run first, then one iso job per edition, then release](docs/workflow.svg)

| Job | What it does |
|---|---|
| `check` | Runs `scripts/check.sh`, lists the editions found in `rices/`, and fixes one version date for the whole run |
| `packages` | Builds `pkgs/`. Cached until the recipes change or a new month starts. Passed on as an artifact kept for 1 day |
| `iso` | Builds all editions in parallel, each in its own privileged Arch container. Work files go to `/mnt`, where the runner has more disk space. One failed edition does not stop the others |
| `release` | Publishes a GitHub release |

| Trigger | Result |
|---|---|
| Push to `main` (except changes to `.md` files and the licence only) | ISOs as artifacts, kept 14 days |
| Pull request | The same |
| 1st of each month, 03:00 UTC | ISOs and a release |
| Started by hand | Choose the edition, and whether to publish a release |

A newer push to the same pull request cancels its running build; pushes to `main` wait their turn instead.

The release is tagged `v<date>`. Its assets are the ISOs and one `SHA256SUMS` file. If a release
with that tag exists already, the files are replaced. GitHub limits release files to 2 GiB.
Larger ISOs are split into 1900 MB parts, and the release notes say how to join them. The
packages are rebuilt monthly because Arch's libraries keep moving, and an old Calamares build
could stop working with newer ones.

`check.sh` runs shellcheck, renders every edition (which catches unknown placeholders), has
Hyprland validate each config as an unprivileged user, and confirms that every package exists
in the Arch repositories.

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
| Change the boot menus | `profile/syslinux/` (BIOS) and `profile/efiboot/loader/` (UEFI) |
| Change default apps | `skel/.config/mimeapps.list` |
| Change the mirrors | `airootfs/usr/share/archman/mirrorlist` |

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
| The desktop did not start something | Run `archman-autostart`'s lines one by one in a terminal |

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
- Bluetooth, suspend and keyboard layouts other than US.
- The safe graphics and copy-to-RAM boot entries.

**Loose ends**

- `finalize-build` writes `/usr/share/archman/finalized` and its comment says that `build.sh`
  and the tests look for it, but nothing in the repository reads it. `build.sh` relies on the
  hook error search instead.
- `RICE_DESC` is defined for every edition but not shown anywhere.
- Pushes that change only files in `docs/` still start a full ISO build, because the workflow
  skips only `.md` files and the licence.

## 15. Every file, one line each

**Top level**

| File | Purpose |
|---|---|
| `README.md` | Installing and everyday use |
| `ARCHITECT.md` | This guide |
| `LICENSE` | Licence |
| `.gitignore` | Ignores `repo/`, `work/` and `out/` |
| `distro.conf` | Distro name, ID and URL |
| `packages.x86_64` | Packages in every edition |
| `build.sh` | Builds one edition |
| `.github/workflows/build.yml` | Checks, builds and releases on GitHub |

**`scripts/`**

| File | Purpose |
|---|---|
| `build-packages.sh` | Builds `pkgs/` into the local repo |
| `container-build.sh` | Full build in a throwaway Arch container |
| `check.sh` | shellcheck, template rendering, Hyprland config and package checks |
| `wallpapers.py` | Draws each edition's wallpaper from its palette |

**`pkgs/`**

| File | Purpose |
|---|---|
| `calamares/PKGBUILD` | Installer, with the two patches below |
| `calamares/lowercase-fs-names.patch` | Matches filesystem names between Calamares and its disk library |
| `calamares/dark-partition-labels.patch` | Readable partition labels on dark themes |
| `ckbcomp/PKGBUILD` | Keyboard map converter used by Calamares |
| `yay-bin/PKGBUILD` | AUR helper |
| `bibata-cursor-theme-bin/PKGBUILD` | Cursor theme |

**`profile/`** (the archiso profile)

| File | Purpose |
|---|---|
| `profiledef.sh` | ISO name, label, boot modes, compression, file permissions |
| `pacman.conf` | Repositories used while building, including the local repo |
| `efiboot/loader/loader.conf` | UEFI menu: 5-second timeout, default entry |
| `efiboot/loader/entries/01-live.conf` … `04-memtest.conf` | UEFI entries: normal, safe graphics, copy to RAM, memory test |
| `syslinux/syslinux.cfg` | BIOS entry point, includes `archiso_sys.cfg` |
| `syslinux/archiso_sys.cfg` | Default entry and 5-second timeout |
| `syslinux/archiso_head.cfg` | BIOS menu look and serial console |
| `syslinux/archiso_sys-linux.cfg` | BIOS entries: normal, safe graphics, copy to RAM |
| `syslinux/archiso_tail.cfg` | BIOS extras: existing OS, memory test, hardware info, reboot, power off |
| `syslinux/splash.png` | BIOS menu background |

**`airootfs/etc/`** (system configuration)

| File | Purpose |
|---|---|
| `hostname`, `locale.conf`, `vconsole.conf` | Defaults until the installer writes the real ones |
| `pacman.conf` | Repositories of the installed system, with `multilib` |
| `pacman.d/hooks/zz-archman-build.hook` | Runs `finalize-build` once during the build |
| `pacman.d/hooks/90-archman-os-release.hook` | Keeps Archman's `os-release` after updates |
| `X11/xorg.conf.d/00-keyboard.conf` | Keyboard layout, read by Hyprland |
| `dconf/profile/user`, `dconf/db/local.d/00-archman` | System defaults for GTK apps |
| `sddm.conf.d/10-theme.conf` | Login theme and cursor |
| `sddm.conf.d/zz-live.conf` | Live only: automatic login |
| `sudoers.d/00-live` | Live only: sudo without a password |
| `mkinitcpio.conf.d/archiso.conf` | Live only: initramfs that boots from the ISO |
| `systemd/logind.conf.d/live.conf` | Live only: never suspend |
| `systemd/journald.conf.d/live.conf` | Live only: logs in RAM |
| `systemd/system/archman-live-keyring.service` | Live only: pacman keys at boot |
| `systemd/resolved.conf.d/archman.conf` | Leaves `.local` names to Avahi |
| `systemd/zram-generator.conf` | Compressed swap in RAM |
| `sysctl.d/99-archman.conf` | Swap and memory map settings |
| `calamares/settings.conf` | Installer pages and job order |
| `calamares/modules/*.conf` | One file per installer job (section 7) |
| `calamares/branding/archman/branding.desc` | Installer names, colours, window size, images |
| `calamares/branding/archman/show.qml` | Slideshow during installation |
| `calamares/branding/archman/stylesheet.qss` | Installer widget colours |

**`airootfs/usr/`** (programs and data)

| File | Purpose |
|---|---|
| `local/bin/archman-*` | The commands in section 9 |
| `local/lib/archman/finalize-build` | Last build step inside the image (section 3) |
| `local/lib/archman/target-setup` | Installer steps `prepare` and `finish` (section 7) |
| `share/applications/archman-install.desktop` | "Install Archman" in the app launcher |
| `share/applications/archman-update.desktop` | "Update system" in the app launcher |
| `share/archman/mirrorlist` | Mirrors for the installed system |
| `share/archman/os-release` | System identity |
| `share/icons/hicolor/scalable/apps/archman.svg` | Logo |
| `share/qt6ct/colors/archman.conf` | Qt colour scheme from the palette |
| `share/sddm/themes/archman/` | Login screen: `Main.qml`, `theme.conf`, `metadata.desktop` |

**`skel/.config/`** (shared desktop config, copied to each new home)

| File | Purpose |
|---|---|
| `hypr/hyprland.lua` | Shared Hyprland config |
| `hypr/user.lua` | Empty file with examples, for the user |
| `hypr/hypridle.conf` | Lock, screen off and suspend timers |
| `hypr/hyprlock.conf` | Lock screen |
| `waybar/modules.jsonc`, `waybar/colors.css` | Bar modules and palette |
| `rofi/config.rasi`, `rofi/colors.rasi` | Launcher settings and palette |
| `kitty/kitty.conf`, `kitty/theme.conf` | Terminal settings and palette |
| `starship.toml` | Shell prompt |
| `swaync/config.json`, `swaync/style.css` | Notifications |
| `swayosd/style.css` | Volume and brightness pop-ups |
| `gtk-3.0/`, `gtk-4.0/` | GTK theme settings and accent colour |
| `qt6ct/qt6ct.conf` | Qt theme, fonts and icons |
| `btop/btop.conf`, `btop/themes/archman.theme` | System monitor |
| `fastfetch/config.jsonc` | System summary in new terminals |
| `mimeapps.list` | Default apps |
| `xfce4/helpers.rc` | Terminal and browser used by Thunar |

`skel/.zshrc` is the shell configuration.

**`rices/<edition>/`**

| File | Purpose |
|---|---|
| `theme.conf` | Palette and theme keys |
| `wallpaper.jpg` | Default wallpaper, login and installer background |
| `skel/.config/hypr/theme.lua` | Look, animations and tiling layout |
| `skel/.config/waybar/config.jsonc`, `style.css` | Bar layout and look |
| `skel/.config/rofi/theme.rasi` | Launcher look |
| `packages` (optional) | Extra packages for this edition. None exists yet |

**`docs/`**

| File | Purpose |
|---|---|
| `at-a-glance.svg`, `editions.svg`, `installer.svg` | Poster diagrams, from the Canva design |
| `overview.svg`, `live-boot.svg`, `workflow.svg` | Flow diagrams |
