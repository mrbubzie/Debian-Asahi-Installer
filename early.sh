#!/bin/sh
set -eu
# Install target packages before Debian Installer reaches bootloader selection.
/bin/sh /cdrom/asahi/target.sh
