#!/usr/bin/env bash
# shellcheck disable=SC2034
# Rendered by build.sh, which fills in the placeholders.

iso_name="@@DISTRO_ID@@-@@RICE@@"
iso_label="@@ISO_LABEL@@"
iso_publisher="@@DISTRO_NAME@@ <@@DISTRO_URL@@>"
iso_application="@@DISTRO_NAME@@ @@RICE_TITLE@@ live/install medium"
iso_version="@@ISO_VERSION@@"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=(@@SQUASHFS_OPTIONS@@)
file_permissions=(
  ["/etc/sudoers.d"]="0:0:750"
  ["/etc/sudoers.d/00-live"]="0:0:440"
  ["/usr/local/lib/archman/"]="0:0:755"
  ["/usr/local/bin/"]="0:0:755"
)
