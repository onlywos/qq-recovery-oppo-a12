#!/system/bin/sh
# QQ Recovery: para flag handling.
# MediaTek lk reads the first bytes of para; "boot-recovery" sends every
# boot back to recovery. On recovery entry, clear that flag (only if it
# really reads boot-recovery) so Reboot System / Power Off go to system.
PARA=/dev/block/platform/bootdevice/by-name/para
LOG=/tmp/recovery.log

# Wait briefly for the by-name symlink (ueventd creates it early).
i=0
while [ ! -e "$PARA" ] && [ $i -lt 50 ]; do
    sleep 0.1
    i=$((i + 1))
done

if [ ! -e "$PARA" ]; then
    echo "QQ para: para partition not found, skipped" >> "$LOG"
    echo "QQ para: para partition not found, skipped" > /dev/kmsg
    echo "not-found" > /tmp/qq-para-status
    exit 0
fi

FLAG=$(dd if="$PARA" bs=32 count=1 2>/dev/null | tr -d '\000')
if [ "$FLAG" = "boot-recovery" ]; then
    dd if=/dev/zero of="$PARA" bs=32 count=1 conv=notrunc 2>/dev/null
    sync
    echo "QQ para: boot-recovery flag found and cleared" >> "$LOG"
    echo "QQ para: boot-recovery flag found and cleared" > /dev/kmsg
    echo "cleared" > /tmp/qq-para-status
else
    echo "QQ para: no boot-recovery flag (para starts with: $FLAG)" >> "$LOG"
    echo "QQ para: no boot-recovery flag" > /dev/kmsg
    echo "clean" > /tmp/qq-para-status
fi
exit 0
