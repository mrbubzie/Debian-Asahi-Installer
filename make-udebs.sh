#!/bin/bash
set -euo pipefail
mods=$1 rel=$2 out=$3
mkdir -p "$out"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$work/DEBIAN" "$work/lib/modules"
cp -a "$mods" "$work/lib/modules/$rel"
cat > "$work/DEBIAN/control" <<CONTROL
Package: kernel-image-$rel-di
Version: 1
Architecture: arm64
Section: debian-installer
Priority: optional
Package-Type: udeb
Maintainer: Asahi LTS local build <root@localhost>
Description: Asahi LTS installer kernel modules
CONTROL
dpkg-deb --build "$work" "$out/kernel-image-${rel}-di_1_arm64.udeb"
(cd "$out"; dpkg-scanpackages -t udeb . /dev/null > Packages; gzip -kf Packages)
