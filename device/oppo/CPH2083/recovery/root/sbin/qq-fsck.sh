#!/system/bin/sh
echo "QQ: fsck SD card (lapor saja, tidak memperbaiki)"
umount /external_sd 2>/dev/null
if [ -x /sbin/fsck.fat ]; then /sbin/fsck.fat -n /dev/block/mmcblk1p1;
elif /sbin/busybox --list | grep -qx fsck; then /sbin/busybox fsck -n /dev/block/mmcblk1p1;
else echo "fsck tidak tersedia di recovery ini"; fi
echo "QQ: selesai"
