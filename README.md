# Debian Trixie Asahi installer — experimental prototype
Independent repository. Run the manual workflow. It retrieves the newest successful build-debian.yml run and its final artifact from mrbubzie/Asahi-LTS. Expired/missing artifacts fail rather than silently use another version. Cross-repository artifact access may require a token with Actions read access; replace GH_TOKEN with a repository secret if necessary.

Remasters official Debian ARM64 DVD-1, retaining Debian Installer userspace and offline base packages. Replaces installer kernel/modules with Asahi LTS and includes the artifact and NetworkManager dependencies. Output is compressed hybrid ISO bytes suitable for raw USB writing if EFI boot works. Not a live desktop.

IMPORTANT: this is not a validated installer. Debian Installer kernel udebs are built for Debian's kernel ABI, not Asahi; replacing the module tree does not rebuild those udebs or their metadata. Installer hardware detection and module loading may fail. The target bootloader is deliberately not installed automatically: manual setup of an existing Asahi-owned ESP and GRUB is required. Never select whole internal disk partitioning on an Apple Silicon Mac. Device-specific Apple firmware is not bundled. The additional dependency collection has not been proven against an offline installed target. No automatic m1n1 flashing. Test only on expendable media. Do not use on a production Mac until the d-i udeb integration and boot process are validated.

## CI v2
All image construction runs on the native ARM64 GitHub runner. Set repository Actions secret LTS_ARTIFACT_TOKEN to a fine-grained token with Actions read access to mrbubzie/Asahi-LTS if the default token cannot download cross-repository artifacts. No local build is required. CI now performs an actual network-isolated target package install before image creation and records boot metadata. This does not test Debian Installer itself. Stock kernel udebs remain incompatible with the replacement kernel; installer component loading and actual boot/install are not validated. Manual target EFI setup is still required; do not overwrite Apple boot partitions. The official DVD remaster is installer media, not a live desktop or a verified USB-hybrid image. Proprietary firmware is not included. 

### v3 ISO remaster correction
Map only changed files into the original ISO, preserving imported EFI boot nodes. Fail on xorriso SORRY, verify the EFI boot entry and compare the embedded kernel/initramfs. Original and new boot reports are published. Hardware boot remains untested.

## v4
Compression progress, XZ integrity and explicit image/checksum gates before upload. The previous missing artifact cause remains unconfirmed.

## v5 experimental repair
Target package installation, initramfs validation, offline GRUB binaries, and a guarded fallback EFI install are added. Select the existing Asahi ESP manually without formatting; the fallback EFI executable is backed up before replacement. Firmware import supports an existing vendorfw/firmware.tar or firmware.tar.gz only; other formats and installer-time Wi-Fi are not implemented. The generated ABI-specific aggregate udeb is staged separately and is not integrated into anna's stock package index; stock module warnings can persist. Bootloader skip handling and the base-installer hook require hardware testing. Do not use on a production disk. No full ARM64 build or installation was executed during authoring.

## v6 experimental
Installer kernel udebs are now indexed in the standard DVD package pool. Module category packages depend on a shared full module bundle rather than duplicating modules. Modified DVD Release metadata is unsigned; local installer trust is explicitly enabled. This is not a production signed distribution. The final ISO is checked for the indexed kernel and package hashes. Full ARM64 CI and physical installer testing are still required; category aliases do not reproduce all upstream module grouping semantics. Existing target and firmware limitations from v5 remain.

## v7
Generate kernel udebs even when the DVD index has no stock kernel-image udeb. Synthetic no-stock-index test passed; full ARM64 and hardware testing pending. Category packages share one module payload.
