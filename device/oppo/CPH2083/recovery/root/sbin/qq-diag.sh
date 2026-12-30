#!/system/bin/sh
echo "=== QQ Diagnostik ==="
echo -n "para: "; head -c 32 /dev/block/platform/bootdevice/by-name/para | tr -d '\0'; echo "(kosong=bersih)"
echo -n "baterai: "; cat /sys/class/power_supply/battery/capacity 2>/dev/null; echo -n "status: "; cat /sys/class/power_supply/battery/status 2>/dev/null
echo -n "kernel: "; uname -r
echo -n "boot md5: "; /sbin/busybox md5sum /dev/block/platform/bootdevice/by-name/boot | cut -d' ' -f1
df -h /data /external_sd 2>/dev/null
mount | grep -E " /vendor | /system_root " || echo "vendor/system belum mount"
ls -dt /external_sd/QQRecovery/logs/*/ 2>/dev/null | head -1
echo "=== selesai ==="
