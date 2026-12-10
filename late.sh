#!/bin/sh
set -eu
/bin/sh /cdrom/asahi/target.sh
# Refuse to write an unmounted ESP or one without existing Asahi infrastructure.
grep -q ' /target/boot/efi ' /proc/mounts
test -d /target/boot/efi/m1n1
# Preserve existing fallback loader; require explicit manual replacement if occupied.
esp=/target/boot/efi
mkdir -p "$esp/EFI/BOOT"
if [ -f "$esp/EFI/BOOT/BOOTAA64.EFI" ] && [ ! -f "$esp/EFI/BOOT/BOOTAA64.EFI.pre-debian" ]; then
  cp "$esp/EFI/BOOT/BOOTAA64.EFI" "$esp/EFI/BOOT/BOOTAA64.EFI.pre-debian"
fi
in-target grub-install --target=arm64-efi --efi-directory=/boot/efi --bootloader-id=debian --no-nvram --removable
in-target grub-mkconfig -o /boot/grub/grub.cfg
test -s "$esp/EFI/BOOT/BOOTAA64.EFI"
test -s /target/boot/grub/grub.cfg
