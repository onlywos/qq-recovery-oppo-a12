#!/system/bin/sh
echo "QQ: fstrim data+cache"
mkdir -p /data /cache
mount /dev/block/platform/bootdevice/by-name/userdata /data 2>/dev/null
mount /dev/block/platform/bootdevice/by-name/cache /cache 2>/dev/null
/sbin/busybox fstrim -v /data
/sbin/busybox fstrim -v /cache
echo "QQ: selesai"
