> **Warning:** This repository contains personalized fixes and tuning made specifically for my own Oppo A12 and my own setup. It is not a general release. Using it on another device or setup may break things, including boot failures. Use at your own risk; no support or guarantee is provided.

# QQ Recovery — Oppo A12 (CPH2083 / OP4BFB)

Custom recovery based on plain TWRP (twrp-12.1 minimal manifest),
built on GitHub Actions.

Build 1 is plain TWRP only, using the proven stock kernel extracted
from the phone's current recovery, to phone-test boot, touch,
mounting, and backup. QQ features are added one variable at a time
after that:

1. MediaTek `para` boot-recovery flag handling
2. Auto-save pstore logs to SD card
3. Tame QQ kernel variant (exFAT/NTFS, no OC, no KernelSU)
4. Complete critical-partition backup/flash list incl. nvram
5. Flash-image confirmation + read-back md5 verification
6. Complete busybox + magiskboot
7. Mount rw / fstrim / SD fsck buttons
8. One-screen diagnostics page
9. Data readability parity (data is currently unencrypted)

Device tree adapted from KAGA-KOKO/android-recovery-OP4BFB and
NeonzDump/twrp_oppo_OP4BFB-test, corrected against a dump of the
target phone (partition sizes, fstab, cmdline, kernel).
