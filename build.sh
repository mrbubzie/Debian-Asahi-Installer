#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $(uname -m) == aarch64 ]]
R=$PWD; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p output "$W/tree" "$W/kernel" "$W/initrd"
base=https://cdimage.debian.org/debian-cd/current/arm64/iso-dvd
curl -fsSL --retry 3 "$base/SHA256SUMS" -o "$W/sums"
iso=$(awk '$2 ~ /^debian-13\..*-arm64-DVD-1\.iso$/ {print $2; exit}' "$W/sums")
test -n "$iso"
curl -fL --retry 3 "$base/$iso" -o "$W/$iso"
(cd "$W"; grep -F "  $iso" sums | sha256sum -c -)
xorriso -osirrox on -indev "$W/$iso" -extract / "$W/tree"
chmod -R u+w "$W/tree"
mapfile -t kernels < <(find lts -maxdepth 1 -name 'linux-image-*-asahi-lts-*.deb')
[[ ${#kernels[@]} == 1 ]]
dpkg-deb -x "${kernels[0]}" "$W/kernel"
rel=$(basename "$(find "$W/kernel/boot" -name 'vmlinuz-*' -print -quit)"); rel=${rel#vmlinuz-}
test -d "$W/kernel/lib/modules/$rel" || test -d "$W/kernel/usr/lib/modules/$rel"
# Preserve official installer userspace; replace its boot kernel and module tree.
init=$(find "$W/tree" -path '*/install.a64/initrd.gz' -print -quit)
test -n "$init"
(cd "$W/initrd"; gzip -dc "$init" | cpio -idmu --no-absolute-filenames)
rm -rf "$W/initrd/lib/modules" "$W/initrd/usr/lib/modules"
mods=$(find "$W/kernel" -type d -path "*/lib/modules/$rel" -print -quit)
mkdir -p "$W/initrd/lib/modules"
cp -a "$mods" "$W/initrd/lib/modules/"
depmod -b "$W/initrd" "$rel"
python3 "$R/integrate-udebs.py" "$W/tree" "$W/initrd" "$mods" "$rel"
cp "$W/kernel/boot/vmlinuz-$rel" "$(dirname "$init")/vmlinuz"
# Keep installer module loading independent of the stock module tree.
for module in nvme apple-nvme xhci-hcd xhci-pci usb-storage uas ext4 btrfs vfat brcmfmac; do
  if modinfo -b "$W/initrd" -k "$rel" "$module" >/dev/null 2>&1; then
    printf '%s\n' "$module" >> "$W/initrd/etc/modules"
  fi
done
mkdir -p "$W/tree/asahi"
cp -a lts/. "$W/tree/asahi/"
rm -f "$W/tree/asahi/SHA256SUMS"
cp lts-run.txt "$W/tree/asahi/"
# Download additional runtime packages against a clean Trixie base.
debootstrap --variant=minbase --arch=arm64 trixie "$W/root" https://deb.debian.org/debian
mkdir -p "$W/root/asahi"
cp -a lts/. "$W/root/asahi/"
printf 'deb [trusted=yes] file:/asahi ./\n' > "$W/root/etc/apt/sources.list.d/asahi.list"
printf '#!/bin/sh\nexit 101\n' > "$W/root/usr/sbin/policy-rc.d"
chmod +x "$W/root/usr/sbin/policy-rc.d"
(cd "$W/root/asahi"; dpkg-scanpackages --multiversion . /dev/null > Packages; gzip -kf Packages)
chroot "$W/root" apt-get update
mapfile -t pkgs < <(for p in lts/*.deb; do dpkg-deb -f "$p" Package; done)
chroot "$W/root" apt-get -y --download-only --no-install-recommends install "${pkgs[@]}" network-manager wpasupplicant grub-efi-arm64-bin grub2-common initramfs-tools sudo iw
mkdir -p "$W/tree/asahi/extra"
find "$W/root/var/cache/apt/archives" -maxdepth 1 -name '*.deb' -exec cp -t "$W/tree/asahi/extra/" {} +
# Build a flat repository including both artifact and additional packages.
(cd "$W/tree/asahi"; rm -f Packages Packages.gz; dpkg-scanpackages --multiversion . /dev/null > Packages; gzip -k Packages)
# Test the complete target package transaction without network access.
cp -a "$W/tree/asahi/." "$W/root/asahi/"
rm -f "$W/root/asahi/SHA256SUMS"
mkdir -p "$W/root/etc/apt/disabled-sources"
find "$W/root/etc/apt/sources.list.d" -maxdepth 1 -type f ! -name asahi.list -exec mv -t "$W/root/etc/apt/disabled-sources" {} +
rm -f "$W/root/etc/apt/sources.list"
rm -rf "$W/root/var/lib/apt/lists/"* "$W/root/var/cache/apt/archives/"*.deb
unshare -n chroot "$W/root" apt-get update
unshare -n chroot "$W/root" apt-get -y --no-install-recommends install "${pkgs[@]}" network-manager wpasupplicant grub-efi-arm64-bin grub2-common initramfs-tools sudo iw
[[ -z $(chroot "$W/root" dpkg --audit) ]]
test -s "$W/root/boot/vmlinuz-$rel"
test -d "$W/root/lib/modules/$rel"
chroot "$W/root" update-initramfs -c -k "$rel" || test -s "$W/root/boot/initrd.img-$rel"
test -s "$W/root/boot/initrd.img-$rel"
test -f "$W/root/usr/lib/grub/arm64-efi/modinfo.sh"
cp preseed.cfg "$W/initrd/preseed.cfg"
cp late.sh target.sh early.sh "$W/tree/asahi/"
mkdir -p "$W/initrd/usr/lib/base-installer.d"
cp early.sh "$W/initrd/usr/lib/base-installer.d/99asahi-target"
chmod +x "$W/initrd/usr/lib/base-installer.d/99asahi-target"
# Remove bootloader installer components from the menu by marking them non-menu in embedded status.
python3 "$R/installer-status.py" "$W/initrd"
(cd "$W/initrd"; find . -print0 | cpio --null -o -H newc | gzip -1 > "$init")
# Reuse the official ISO boot records and EFI image.
(cd "$W/tree"; rm -f md5sum.txt; find . -type f ! -name md5sum.txt -print0 | xargs -0 md5sum > md5sum.txt)
# Keep the imported boot image nodes intact: never replace the ISO root.
xorriso -indev "$W/$iso" -report_el_torito plain -report_system_area plain > output/original-boot-report.txt 2>&1
iso_init=${init#"$W/tree"}
xorriso -abort_on SORRY -indev "$W/$iso" -outdev "$W/remastered.iso" \
  -map "$init" "$iso_init" \
  -map "$(dirname "$init")/vmlinuz" "$(dirname "$iso_init")/vmlinuz" \
  -map "$W/tree/asahi" /asahi \
  -map "$W/tree/pool/main/a/asahi-installer-kernel" /pool/main/a/asahi-installer-kernel \
  -map "$W/tree/dists" /dists \
  -map "$W/tree/md5sum.txt" /md5sum.txt \
  -boot_image any replay
xorriso -indev "$W/remastered.iso" -report_el_torito plain -report_system_area plain > output/boot-report.txt 2>&1
# Require a bootable EFI entry and preserve an EFI MBR partition if present.
grep -Eq 'El Torito boot img *: *[0-9]+ +UEFI +y ' output/boot-report.txt
if grep -Eq 'MBR partition *:.*0xef' output/original-boot-report.txt; then
  grep -Eq 'MBR partition *:.*0xef' output/boot-report.txt
fi
mkdir -p "$W/verify"
xorriso -osirrox on -indev "$W/remastered.iso" \
  -extract "$iso_init" "$W/verify/initrd.gz" \
  -extract "$(dirname "$iso_init")/vmlinuz" "$W/verify/vmlinuz"
echo "Verifying embedded kernel and initramfs"
cmp "$init" "$W/verify/initrd.gz"
cmp "$(dirname "$init")/vmlinuz" "$W/verify/vmlinuz"
xorriso -osirrox on -indev "$W/remastered.iso" -extract /dists "$W/verify/dists" -extract /pool/main/a/asahi-installer-kernel "$W/verify/udebs"
python3 "$R/verify-udebs.py" "$W/verify" "$rel"
echo "Compressing installer image"
image=output/debian-trixie-asahi-arm64.img.xz
xz -v -T2 -3 -c "$W/remastered.iso" > "$image.partial" &
pid=$!
while kill -0 "$pid" 2>/dev/null; do
  sleep 15
  du -h "$image.partial"
done
wait "$pid"
test -s "$image.partial"
xz -t "$image.partial"
mv "$image.partial" "$image"
ls -lh "$image"
cp lts-run.txt output/
(cd output; sha256sum *.img.xz lts-run.txt boot-report.txt original-boot-report.txt > SHA256SUMS)

(cd output; sha256sum -c SHA256SUMS)
echo "Installer image verified and ready for upload"
