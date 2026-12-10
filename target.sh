#!/bin/sh
set -eu
mkdir -p /target/opt/asahi-offline /target/etc/apt/sources.list.d
cp -a /cdrom/asahi/. /target/opt/asahi-offline/
printf 'deb [trusted=yes] file:/opt/asahi-offline ./\n' > /target/etc/apt/sources.list.d/asahi-offline.list
opts='-o Dir::Etc::sourcelist=/etc/apt/sources.list.d/asahi-offline.list -o Dir::Etc::sourceparts=-'
in-target apt-get $opts update
set --
for p in /target/opt/asahi-offline/linux-image-*.deb; do
  set -- "$@" "$(in-target dpkg-deb -f "${p#/target}" Package)"
done
in-target apt-get $opts -y --no-install-recommends install "$@" network-manager wpasupplicant grub-efi-arm64-bin grub2-common initramfs-tools sudo iw
rel=$(uname -r)
test -s "/target/boot/vmlinuz-$rel"
test -d "/target/lib/modules/$rel"
# Import firmware only from the explicitly mounted target ESP.
if grep -q ' /target/boot/efi ' /proc/mounts; then
  for archive in /target/boot/efi/vendorfw/firmware.tar /target/boot/efi/vendorfw/firmware.tar.gz; do
    [ -f "$archive" ] || continue
    mkdir -p /target/lib/firmware
    in-target tar -xf "${archive#/target}" -C /lib/firmware
  done
fi
in-target depmod "$rel"
if [ -s "/target/boot/initrd.img-$rel" ]; then
  in-target update-initramfs -u -k "$rel"
else
  in-target update-initramfs -c -k "$rel"
fi
test -s "/target/boot/initrd.img-$rel"
in-target systemctl enable NetworkManager
