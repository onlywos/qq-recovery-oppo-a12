> **Warning — personalized build, not a general release.** This is a custom
> recovery made for one specific Oppo A12 and one specific software setup
> (described below). It is published so the work is visible and reproducible,
> not as a supported release for other phones. Flashing a recovery image can
> leave a phone unable to boot. Back up your current recovery, boot image,
> and important data first, keep a known-good recovery image ready to flash
> back, and use this entirely at your own risk. No support or guarantee is
> provided.

# QQ Recovery — Oppo A12 (CPH2083 / OP4BFB)

A custom recovery based on plain [TWRP](https://twrp.me/) (the `twrp-12.1`
minimal manifest), built on GitHub Actions, with a small set of additions
written for this phone's quirks:

- automatic handling of the MediaTek `para` boot flag that otherwise sends
  every reboot back into recovery,
- automatic saving of the previous boot's crash logs (`pstore`) to the SD
  card,
- a complete backup/flash partition list, with sensitive partitions
  (IMEI/calibration data) clearly labelled,
- a full BusyBox and `magiskboot` in the recovery terminal,
- one-tap buttons for mounting system/vendor read-write, running `fstrim`,
  checking the SD card, and printing a short diagnostic report,
- and, in the newest build, extra information, a size check, and a
  read-back checksum verification when flashing an image file.

"QQ" is just the author's build prefix. Builds are numbered QQ1, QQ2, …
QQ11; each number is one build that changed one thing and was then tested on
the phone before the next change was made. The current build in this
repository is **QQ11** (see the
[qq11 release](https://github.com/onlywos/qq-recovery-oppo-a12/releases/tag/qq11)).
QQ11 itself has **not yet been tested on the phone** — see
[Test status](#test-status) below.

## Why a custom recovery at all?

The phone runs a GSI (Generic System Image — a generic Android system image
flashed over the phone's stock vendor partition) instead of Oppo's stock
system, and its kernel and root setup are also custom (see
[Related repositories](#related-repositories)). That kind of setup means
frequent flashing of boot images and frequent need for crash logs when a
build misbehaves. The recovery that was on the phone before (OrangeFox) had
three practical problems for this workflow:

1. **The `para` flag trap.** This phone has no `misc` partition. Instead,
   the MediaTek bootloader reads a flag at the start of the `para` partition
   (a small MediaTek partition used to pass boot-mode requests). Running
   `reboot recovery` writes the text `boot-recovery` there, and nothing
   cleared it afterwards — so *every* subsequent boot went back into
   recovery until the flag was erased by hand. A good boot image could look
   like a failed flash simply because the phone kept returning to recovery.
2. **Crash logs were easy to lose.** When a test kernel panics, the log of
   that boot is kept in `pstore` (a small persistent log area in RAM,
   exposed at `/sys/fs/pstore/`). It is overwritten by later boots, so it
   has to be copied somewhere safe as soon as recovery starts.
3. **Missing tools and partition entries.** The old recovery's `dd` was a
   trimmed version, and several partitions worth backing up (for example
   `nvram`, which holds IMEI and radio calibration data) were not all
   available for backup/flashing with clear warnings.

Plain TWRP was chosen as the base deliberately: it is the simplest base to
build and patch, and the extra features of heavier recovery forks were not
needed here. See [Deliberately not included](#deliberately-not-included).

## Tested device and setup

Everything in this repository was developed and tested on exactly one phone:

| Item | Value |
| --- | --- |
| Device | Oppo A12, model CPH2083 (board name OP4BFB), 3 GB RAM / 32 GB storage |
| Platform | MediaTek MT6765 (`mt6765`), arm64 |
| System | LineageOS 19.1 GSI (Android 12L) |
| Vendor | Stock Oppo A71 vendor partition (not modified by this recovery) |
| Data encryption | **Unencrypted** on this setup (`ro.crypto.state=unsupported`); internal storage is readable in recovery without any decryption step |
| Recovery partition | 64 MiB (67,108,864 bytes); the QQ11 image is about 30 MiB (31,430,656 bytes) |
| Recovery kernel | Prebuilt stock 4.9.117+ kernel extracted from the phone's previous recovery image (`device/oppo/CPH2083/prebuilt/Image.gz-dtb`, gzip kernel with appended device tree) — *not* the custom daily-use kernel |

**Not supported / not tested:** any other phone model, other Oppo A12
variants or vendor versions, encrypted `/data` (there is no decryption
support work in this tree — if your setup encrypts data, internal storage
will not be readable), and F2FS-formatted data (the fstab and kernel setup
here assume ext4). The device tree's OTA assert list mentions `OP4BFB`,
`CPH2077`, and `CPH2083`, but only the CPH2083 above has ever run this
recovery; treat the other names as inherited from the original device tree,
not as support.

## Features

### 1. Automatic `para` boot-flag clearing (builds QQ2–QQ4)

*What it does:* Every time recovery starts, it checks the first 32 bytes of
the `para` partition. If they contain exactly the text `boot-recovery`, it
zeroes those 32 bytes, so "Reboot System" and "Power Off" afterwards boot
into Android normally instead of returning to recovery. If the flag is not
there, nothing is written.

*How it works:* `init.recovery.mt6765.rc` runs
`device/oppo/CPH2083/recovery/root/sbin/qq-para.sh` on boot (with the
SELinux label `u:r:recovery:s0`, which turned out to be essential — without
it the script silently never ran). The script waits briefly for the
`/dev/block/platform/bootdevice/by-name/para` symlink, reads the flag with
`dd`, clears it with `dd if=/dev/zero … bs=32 count=1 conv=notrunc` only on
an exact match, and records the result (`cleared` / `clean` / `not-found`)
in `/tmp/qq-para-status` and the recovery log. The neighbouring `boot_para`
partition is never touched.

*Status:* **Phone-tested.** Confirmed working on 2026-12-30 in build QQ4
(the first build where the script actually ran): after installing a boot
image, "Reboot System" went straight to the Android home screen with no
manual flag clearing.

### 2. Automatic saving of crash logs (`pstore`) (builds QQ3–QQ4)

*What it does:* On recovery entry, all files in `/sys/fs/pstore/` (the
previous boot's kernel log / crash log) are copied to
`QQRecovery/logs/<date-time>/` on the SD card. The current recovery
session's own log (`recovery-session.log`) is copied into the same folder
and refreshed every 60 seconds, so it survives even if the phone is powered
off without a clean exit. Only the newest 30 session folders are kept;
older ones created by this feature are deleted automatically. Logs stay on
the card — nothing is uploaded anywhere.

*How it works:* `init.recovery.mt6765.rc` starts the `qq-pstore` service,
which runs `…/recovery/root/sbin/qq-pstore.sh`. It mounts the SD card
(`/dev/block/mmcblk1p1`, as VFAT) at a temporary mount point; if there is no
usable SD card it falls back to mounting userdata and writing to
`media/0/QQRecovery/logs/` on internal storage. Note the SD mount is VFAT
only, so an exFAT-formatted card will not be used for logs and the internal
fallback will be used instead.

*Known limit:* the phone's ramoops area only retains roughly the first
29 seconds of a boot log, so failures that happen later than that are still
not captured. This feature preserves what exists; it cannot extend it.

*Status:* **Phone-tested.** Confirmed on 2026-12-30 in build QQ4
(`QQRecovery/logs/` was created on the SD card as expected).

### 3. Complete partition backup/flash list with sensitive-partition labels (build QQ8)

*What it does:* The recovery fstab (`device/oppo/CPH2083/recovery.fstab`)
lists the partitions that matter for backup and image flashing on this
phone, with partition sizes in `BoardConfig.mk` verified against the actual
device. Partitions holding identity/calibration data are labelled as
sensitive right in the backup/flash lists, so they are hard to select by
accident:

| Partition | Label shown in recovery | Notes |
| --- | --- | --- |
| `recovery`, `boot` | Recovery / Boot | Backup + flash image |
| `vbmeta`, `dtbo` | `Vbmeta [HATI-HATI]`, `Dtbo [HATI-HATI]` | "[HATI-HATI]" is Indonesian for "careful" — verified-boot metadata and device-tree overlay |
| `para` | Para | Backup + flash image |
| `system` | System / System Image | Mountable (wipe in GUI) + raw image backup/flash |
| `vendor` | Vendor / Vendor Image | Mountable (wipe in GUI) + raw image backup/flash |
| `cache`, `data`, `metadata`, `frp` | Cache / Data / Metadata / Frp | `data` has no encryption flags (see tested setup) |
| `persist`, `nvcfg`, `proinfo` | `[SENSITIF]` ("sensitive") | Calibration / device data |
| `nvram`, `nvdata` | `[SENSITIF IMEI]` | IMEI and radio calibration — **never share backups of these** |
| Micro SD card, USB-OTG | storage | Removable storage |

*Status:* **Phone-tested.** The labels were confirmed visible on the phone
on 2026-12-30 in build QQ8. (An extra confirmation step before *restoring*
sensitive partitions was planned but is not implemented; the labels and the
flash-time warning in feature 6 are what exist today.)

### 4. Full BusyBox and `magiskboot` in the terminal (builds QQ5–QQ7)

*What it does:* The recovery ramdisk includes a complete BusyBox (v1.36.1.1,
with the full applet set — e.g. `dd conv=notrunc`, `md5sum`, `fstrim`) and
`magiskboot`, so boot/recovery images can be unpacked and repacked directly
on the phone from TWRP's terminal or `adb shell`.

*How it works:* Both binaries live in `…/recovery/root/sbin/`. Ramdisk
packing does not preserve their executable permission, so
`init.recovery.mt6765.rc` runs `chmod 0755` on them (and on the QQ shell
scripts) at every recovery boot; the build workflow also marks the `sbin`
files executable before building.

*Status:* **Phone-tested.** Confirmed on 2026-12-30 in build QQ7: both
`busybox` and `magiskboot` run immediately, with no manual `chmod` needed.
(Earlier builds QQ5/QQ6 are how the permission problem was found.)

### 5. One-tap action buttons in the Advanced menu (builds QQ9–QQ10)

*What it does:* Four extra buttons appear in TWRP's **Advanced** menu. Each
runs a small shell script and shows its output on screen:

| Button | Script | What it does |
| --- | --- | --- |
| QQ Mount Vendor+System RW | `qq-mount.sh` | Mounts `vendor` and `system` read-write (or remounts them read-write if already mounted), then prints the resulting mount lines |
| QQ Fstrim Data+Cache | `qq-fstrim.sh` | Mounts userdata and cache if needed, runs `busybox fstrim -v` on both (tells the flash storage which blocks are free; the `-v` output shows how many bytes were trimmed) |
| QQ Fsck SD Card | `qq-fsck.sh` | Unmounts the SD card and runs a **report-only** filesystem check (`fsck.fat -n`, or BusyBox `fsck -n` if available). It never repairs anything |
| QQ Diagnostik ("Diagnostics") | `qq-diag.sh` | Prints one screen of status: current `para` flag contents, battery percentage and charging status, recovery kernel version, MD5 checksum of the installed `boot` partition, free space on `/data` and the SD card, whether vendor/system are mounted, and the newest saved log folder |

*How it works:* `patches/qq-gui.py` patches TWRP's portrait theme XML at
build time, inserting the four list items before the "Reload Theme" entry.
Each button uses TWRP's `terminalcommand` action to run
`/system/bin/sh /sbin/<script>`, which is what makes the script output
visible on the action screen (build QQ9 used a different action type whose
output never appeared; QQ10 fixed that).

*Status:* **Phone-tested for visible output** on 2026-12-30 in build QQ10
(the button output is displayed). The individual scripts are simple and
were exercised through the buttons, but each button has not had a separate
formal pass/fail test recorded beyond that; treat the SD-card check in
particular as best-effort, since it depends on `fsck.fat` being present in
the build.

### 6. Flash-image information, size guard, and read-back verification (build QQ11)

*What it does:* When you flash an image file to a partition
(Install → Install Image), the log now shows, before anything is written:

- the file name and its size in bytes,
- the target partition's display name and size in bytes,
- a warning line if the target is a sensitive partition (display name
  containing `SENSITIF`, i.e. the IMEI/calibration partitions above),
- the MD5 checksum of the file.

If the file is larger than the target partition, flashing is **aborted
before writing** with an error message. After a successful flash, the
partition is read back over exactly the file's length, its MD5 is compared
with the file's MD5, and the log prints both checksums plus
`QQ VERIFIKASI COCOK` ("verification matches") or
`QQ VERIFIKASI TIDAK COCOK!` ("verification does not match").

*How it works:* `patches/qq-flash.py` patches TWRP's
`partitionmanager.cpp` at build time, inserting the information/size-check
code at the start of the image-flash path and the read-back comparison
(`busybox head -c <file-size> <partition> | busybox md5sum`) right after
`Flash_Image` succeeds.

*Status:* **Not yet phone-tested.** QQ11 is built and released
([qq11 release](https://github.com/onlywos/qq-recovery-oppo-a12/releases/tag/qq11),
image `recovery-qq11.img`, 31,430,656 bytes,
MD5 `500cd5c48f42d94613814d9eb007f0b8`), but as of this writing it has not
been flashed and verified on the phone. The planned test is to flash QQ11
from the previous build (QQ10) using Install Image and check that the log
shows the file/target/MD5 information and ends with the "matches" line.
Until that is done, consider this feature unproven — and note that if you
use it to flash QQ11 itself, the verification is being done by the *old*
recovery, not by QQ11.

### Standard TWRP behaviour

Everything else is stock TWRP from the `twrp-12.1` branch: install ZIPs and
images, backup/restore, wipe, mount, file manager, terminal, ADB sideload,
MTP and ADB over USB (configfs gadget setup in `init.recovery.usb.rc`,
USB-OTG storage enabled), logcat included. Device-specific settings in
`BoardConfig.mk` include the portrait HDPI theme, brightness path and
limits for this panel, the CPU temperature path, `TW_DEVICE_VERSION := QQ11`
(so the build number shows in the TWRP version string), no TWRP app / no
SuperSU installer, English as the default language, and an anti-rollback
security-patch date of 2099-12-31. The kernel command line runs SELinux in
permissive mode (`androidboot.selinux=permissive`), matching the recovery
this was derived from.

## Test status

Builds were added one change at a time and tested on the phone between
builds. Summary:

| Build | Change | Phone test |
| --- | --- | --- |
| QQ1 | Plain TWRP, stock extracted kernel | ✅ Boots, touch works, internal storage + SD readable, boot/recovery backup works |
| QQ2 | `para` flag clearing, first attempt | ❌ Script never ran (missing SELinux label in init); flag had to be cleared by hand |
| QQ3 | `pstore` log auto-save | Not tested separately; carried into QQ4 |
| QQ4 | `para` fix (SELinux label) + log auto-save | ✅ Confirmed 2026-12-30: logs saved to SD, Reboot System goes straight to Android |
| QQ5–QQ6 | BusyBox + `magiskboot` added | ❌ Permission-denied until manual `chmod 755` (root cause found) |
| QQ7 | `chmod 0755` on tools at recovery boot | ✅ Confirmed 2026-12-30: both tools run with no manual chmod |
| QQ8 | Sensitive-partition labels in fstab | ✅ Confirmed 2026-12-30: labels visible |
| QQ9 | Advanced-menu buttons, first attempt | ⚠️ Buttons appeared but script output was not shown |
| QQ10 | Buttons switched to `terminalcommand` | ✅ Confirmed 2026-12-30: output is displayed |
| QQ11 | Flash info + size guard + MD5 read-back verify | ⏳ **Pending — built and released, not yet tested on the phone** |

## What it changes — and what it does not touch

**Installing** the image writes only the `recovery` partition.

**At runtime**, recovery additionally:

- zeroes the first 32 bytes of `para`, but only if they contain exactly
  `boot-recovery` (feature 1);
- writes log folders under `QQRecovery/logs/` on the SD card (or internal
  storage fallback) and deletes its own session folders beyond the newest
  30 (feature 2);
- creates `/mnt/vendor/persist` and `/data/vendor/mcRegistry` directories
  during init if they do not exist, and enables USB-OTG power
  (`/sys/class/power_supply/usb/otg_switch`);
- mounts `vendor`/`system` read-write, runs `fstrim`, or checks the SD
  card **only when you press the corresponding button** (feature 5).

**It does not:** modify the boot image, system, vendor, or any other
partition on its own; back anything up automatically before flashing;
install root or any module; fix fingerprint/gatekeeper data (that is a
separate flashable ZIP in the
[qq-gatekeeper-tee](https://github.com/onlywos/qq-gatekeeper-tee) repo);
decrypt data; or send any data off the device.

## Requirements

- The exact device/setup in [Tested device and setup](#tested-device-and-setup)
  — in practice that means an Oppo A12 (CPH2083) whose bootloader already
  accepts a custom recovery image, running an unencrypted-data setup.
- A backup of your current recovery image (and ideally `boot`, `dtbo`,
  `vbmeta`, and `para`) stored somewhere other than the phone, plus a
  known-good recovery image you can flash back. This repository does not
  provide your stock/previous recovery.
- A way to flash the image: either an existing custom recovery with
  "Install Image", or a computer with `fastboot` and a USB cable.
- An SD card if you want crash logs saved to removable storage (FAT32, so
  the VFAT mount in feature 2 succeeds); otherwise logs fall back to
  internal storage.
- Enough battery charge to flash safely.

## Install and use

1. Download `recovery-qq11.img` from the
   [qq11 release](https://github.com/onlywos/qq-recovery-oppo-a12/releases/tag/qq11)
   (or build it yourself, below) and verify its MD5:
   `500cd5c48f42d94613814d9eb007f0b8`. If the checksum differs, do not flash
   it. Remember QQ11 is not yet phone-tested; the last phone-tested build is
   QQ10.
2. Back up your current recovery (and `boot`/`para`) from your existing
   recovery, and copy the backup off the phone.
3. Flash the image to the **recovery** partition only, either:
   - from your current recovery: Install → Install Image → select
     `recovery-qq11.img` → target partition **Recovery** → swipe to flash, or
   - from a computer with the phone in fastboot mode:
     `fastboot flash recovery recovery-qq11.img`
4. Reboot into recovery once (from Android: `adb reboot recovery` or
   `su -c 'reboot recovery'`; this phone's GSI power menu has no
   reboot-to-recovery entry).
5. Verify the basics before relying on it:
   - TWRP starts, touch works, and the version string shows the QQ build
     number (QQ11 for the current build).
   - Internal storage and the SD card are readable (Install / file manager).
   - A `QQRecovery/logs/<date-time>/` folder was created on the SD card.
   - In Advanced, the four QQ buttons are present and show output.
   - In the terminal, `busybox` and `magiskboot` run without permission
     errors.
   - "Reboot System" boots into Android — not back into recovery. (This is
     the `para` flag handling doing its job.)
6. Day-to-day use is standard TWRP, plus the features above. Before
   flashing anything to a `[SENSITIF …]` partition, stop and re-check:
   those hold IMEI/calibration data, and restoring another phone's backup
   of them can permanently break radio/IMEI on yours.

## Rollback and rescue

- **Go back to your previous recovery:** flash your backed-up recovery
  image to the `recovery` partition the same way you installed this one
  (Install Image from a working recovery, or
  `fastboot flash recovery <your-backup>.img`).
- **Phone keeps booting into recovery:** this is the `para` flag. This
  recovery clears it automatically on entry, but if you are on a recovery
  that does not (or the flag was set again afterwards), clear it manually
  from the recovery terminal or `adb shell`. Back up `para` first if you
  have not already, then run exactly:

  ```
  dd if=/dev/zero of=/dev/block/by-name/para bs=32 count=1
  ```

  This zeroes only the first 32 bytes, which is where the `boot-recovery`
  text lives. Then reboot; the phone should boot into Android.
- **A flash went wrong:** if recovery still starts, restore your `boot`
  (and `dtbo`/`vbmeta` if you changed them) from backup. If recovery does
  not start, use fastboot from a computer to flash back the known-good
  recovery/boot images. Keep those images on the computer, not only on the
  phone.
- **Checking what happened:** look in `QQRecovery/logs/` on the SD card —
  the newest folder holds the previous boot's `pstore` logs and the last
  recovery session's log.

## Building from source

Builds run on GitHub Actions; there is no local build script in this repo
(the author's own machine cannot compile a recovery). The workflow is
[`.github/workflows/build.yml`](.github/workflows/build.yml), named
**"Build QQ Recovery"**. It runs on every push to `main` and can also be
started manually with **workflow_dispatch** (it takes no inputs). In order,
it:

1. Checks out this repository (device tree, patches, prebuilt kernel) into
   `qq-recovery/` on an `ubuntu-22.04` runner and frees disk space.
2. Installs the Android build dependencies and the `repo` tool.
3. Syncs the TWRP minimal manifest
   (`minimal-manifest-twrp/platform_manifest_twrp_aosp`, branch `twrp-12.1`,
   shallow clone), then deletes the sync metadata to save space.
4. Copies `device/oppo/CPH2083` into the TWRP tree and marks the `sbin`
   tools/scripts executable.
5. Applies the QQ patches: `patches/qq-gui.py` (Advanced-menu buttons) to
   TWRP's `gui/theme/common/portrait.xml`, and `patches/qq-flash.py`
   (flash info/size guard/verification) to `partitionmanager.cpp`. Both
   patch scripts assert their anchor text exists, so an upstream change
   fails the build loudly instead of silently dropping a feature.
6. Builds with `lunch twrp_CPH2083-eng` and `mka recoveryimage -j2`
   (`ALLOW_MISSING_DEPENDENCIES=true`).
7. Packages the result as `recovery-qq11.img` plus an `.md5` file and
   uploads them as the **`qq-recovery`** workflow artifact.

To reproduce: fork the repo, push to `main` (or run the workflow manually
from the Actions tab), then download the `qq-recovery` artifact from the
finished run. Note the artifact file name and `TW_DEVICE_VERSION` are set
per build (currently QQ11) in the workflow and `BoardConfig.mk`; bump both
together for a new build number.

Repository layout:

```
device/oppo/CPH2083/
  BoardConfig.mk          board, kernel, partition sizes, TWRP options
  twrp_CPH2083.mk         product definition (twrp_CPH2083)
  recovery.fstab          partition list incl. sensitive labels
  system.prop             product properties
  prebuilt/Image.gz-dtb   stock kernel extracted from the phone's recovery
  recovery/root/
    init.recovery.mt6765.rc   tool permissions, para script, pstore service
    init.recovery.usb.rc      USB gadget (ADB/MTP) setup
    sbin/                     busybox, magiskboot, qq-*.sh scripts
patches/
  qq-gui.py               adds the Advanced-menu buttons to the TWRP theme
  qq-flash.py             adds flash info, size guard, MD5 verification
.github/workflows/build.yml
```

## Known limitations

- **QQ11 is untested on the phone** (feature 6). Everything up to QQ10 is
  phone-tested as described; QQ11 is not, yet.
- **No data decryption.** The tested setup has unencrypted data, so no
  decryption support was built or tested. Encrypted setups will not have
  readable internal storage.
- **Crash-log capture is bounded** by the ~29-second ramoops window, and
  log saving to SD requires a VFAT/FAT32 card (exFAT cards fall back to
  internal storage).
- **No extra confirmation before restoring** sensitive partitions; only
  labels and the QQ11 flash-time warning exist.
- The recovery kernel is the **stock extracted kernel**, not the custom
  daily-use kernel, and SELinux runs permissive in recovery.
- Minor stock-TWRP quirks remain, e.g. the on-screen keyboard's delete key
  lags on fast taps.
- This is a single-device, single-setup build. Other variants, vendor
  versions, or ROMs are untested even if the image happens to boot.

## Deliberately not included

These were considered and explicitly decided against for this recovery, so
their absence is intentional, not an oversight:

- Automatic backup of `boot` before flashing / restore-last-good
  (backups are done manually).
- A one-swipe kernel-test menu.
- A built-in fingerprint gatekeeper fix button (kept as a separate
  flashable ZIP in the
  [qq-gatekeeper-tee](https://github.com/onlywos/qq-gatekeeper-tee) repo).
- A custom theme, splash screen, or Indonesian UI translation (the few
  Indonesian words that remain are the partition labels and script output
  noted above).
- Screen-comfort extras such as double-tap-to-wake in recovery (stock TWRP
  brightness/timeout/vibration/screenshot settings are enough here).
- An OrangeFox (or other fork) base — plain TWRP was chosen on purpose.
- Wi-Fi in recovery (the connectivity driver stack is too heavy for the
  recovery ramdisk; MTP, ADB sideload, and SD card cover file transfer).
- F2FS support in recovery (data is ext4 on this setup; converting would
  require a wipe and is unproven here).
- A custom "tame" recovery kernel (no overclocking, no root hooks): the
  stock recovery kernel already supports exFAT/NTFS for the SD card, so a
  custom kernel would add risk without a matching benefit.

## Credits and licenses

- [TWRP](https://twrp.me/) and the
  [minimal-manifest-twrp](https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp)
  project — the recovery itself and the `twrp-12.1` source manifest.
- Device tree adapted from KAGA-KOKO's `android-recovery-OP4BFB` and
  NeonzDump's `twrp_oppo_OP4BFB-test`, corrected against a dump of the
  target phone (partition sizes, fstab, kernel command line, kernel).
- [BusyBox](https://busybox.net/) and `magiskboot` from
  [Magisk](https://github.com/topjohnwu/Magisk), included as prebuilt
  binaries in the ramdisk.

This repository does not add a license of its own. TWRP, BusyBox, Magisk,
the device-tree sources, and all other upstream components remain under
their own respective licenses; check those projects for terms before
redistributing anything built from this tree.

## Related repositories

The other pieces of this phone's setup, each with the same
personalized-use warning:

- [onlywos/qq-kernel-oppo-a12](https://github.com/onlywos/qq-kernel-oppo-a12)
  — the custom daily-use kernel (CPU/GPU frequency limits, scheduler and
  memory settings, KernelSU root hooks) for the same phone.
- [onlywos/qq-connsys-ready](https://github.com/onlywos/qq-connsys-ready)
  — a small module that signals the MediaTek connectivity driver as ready
  so Wi-Fi/hotspot/Bluetooth start on kernels that need it.
- [onlywos/qq-gatekeeper-tee](https://github.com/onlywos/qq-gatekeeper-tee)
  — fingerprint gatekeeper/TEE (Trusted Execution Environment) fix:
  recovery ZIP and module that restore fingerprint enrolment/unlock on the
  GSI setup.
- [onlywos/qq-tuning](https://github.com/onlywos/qq-tuning)
  — a boot-time module that applies this phone's chosen CPU scheduler,
  memory (zram), and storage settings on every boot.
