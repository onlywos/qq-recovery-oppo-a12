#!/system/bin/sh
echo "QQ: mount vendor+system rw"
mkdir -p /vendor /system_root
mount -o rw /dev/block/platform/bootdevice/by-name/vendor /vendor 2>/dev/null || mount -o remount,rw /vendor
mount -o rw /dev/block/platform/bootdevice/by-name/system /system_root 2>/dev/null || mount -o remount,rw /system_root
mount | grep -E " /vendor | /system_root "
echo "QQ: selesai"
