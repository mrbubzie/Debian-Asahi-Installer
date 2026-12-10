#!/bin/sh
set -eu
# No automatic partitioning or bootloader writes. Target ESP must be chosen manually.
mkdir -p /target/opt/asahi-offline
cp -a /cdrom/asahi/. /target/opt/asahi-offline/
printf 'deb [trusted=yes] file:/opt/asahi-offline ./\n' > /target/etc/apt/sources.list.d/asahi-offline.list
opts='-o Dir::Etc::sourcelist=/etc/apt/sources.list.d/asahi-offline.list -o Dir::Etc::sourceparts=-'
in-target apt-get $opts update
set --
for p in /target/opt/asahi-offline/*.deb; do
  set -- "$@" "$(in-target dpkg-deb -f "${p#/target}" Package)"
done
in-target apt-get $opts -y --no-install-recommends install "$@" network-manager wpasupplicant grub-efi-arm64 initramfs-tools sudo iw
in-target systemctl enable NetworkManager
# Intentionally do not flash m1n1 or write an EFI loader automatically.
