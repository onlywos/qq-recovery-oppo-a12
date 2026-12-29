#!/system/bin/sh
# QQ Recovery: auto-save pstore logs.
# On entry, copy /sys/fs/pstore/* (previous boot/crash logs) to
# QQRecovery/logs/<date-time>/ on SD card, internal storage fallback.
# Then keep copying this session's recovery.log there every 60s so the
# session log survives even without an exit hook. Keep last 30 sessions.
LOG=/tmp/recovery.log
MNT=/tmp/qqmnt
mkdir -p "$MNT"

mount_target() {
    # Sets BASE to the QQRecovery/logs parent, mounts at $MNT.
    if [ -e /dev/block/mmcblk1p1 ]; then
        if mount -t vfat /dev/block/mmcblk1p1 "$MNT" 2>/dev/null; then
            BASE="$MNT/QQRecovery/logs"
            return 0
        fi
    fi
    if mount -t ext4 /dev/block/platform/bootdevice/by-name/userdata "$MNT" 2>/dev/null; then
        BASE="$MNT/media/0/QQRecovery/logs"
        return 0
    fi
    return 1
}

# Wait for block devices.
i=0
while [ ! -e /dev/block/platform/bootdevice/by-name/userdata ] && [ $i -lt 50 ]; do
    sleep 0.1
    i=$((i + 1))
done

STAMP=$(date +%Y%m%d-%H%M%S)
SESSION=""
if mount_target; then
    SESSION="$BASE/$STAMP"
    mkdir -p "$SESSION"
    for f in /sys/fs/pstore/*; do
        [ -f "$f" ] && cp "$f" "$SESSION/" 2>/dev/null
    done
    cp "$LOG" "$SESSION/recovery-session.log" 2>/dev/null
    echo "QQ pstore: logs saved to QQRecovery/logs/$STAMP" >> "$LOG"
    echo "QQ pstore: logs saved to QQRecovery/logs/$STAMP" > /dev/kmsg
    # Prune to last 30 session folders (only ours, name-sorted).
    COUNT=$(ls -1 "$BASE" 2>/dev/null | wc -l)
    EXTRA=$((COUNT - 30))
    if [ "$EXTRA" -gt 0 ]; then
    ls -1 "$BASE" 2>/dev/null | sort | head -n "$EXTRA" | while read -r old; do
        case "$old" in
            [0-9]*-[0-9]*) rm -rf "$BASE/$old" ;;
        esac
    done
    fi
    sync
    umount "$MNT" 2>/dev/null
else
    echo "QQ pstore: no SD/internal mount, skipped" >> "$LOG"
    exit 0
fi

# Watcher: refresh this session's recovery.log every 60 seconds.
while true; do
    sleep 60
    if mount_target; then
        mkdir -p "$SESSION"
        cp "$LOG" "$SESSION/recovery-session.log" 2>/dev/null
        sync
        umount "$MNT" 2>/dev/null
    fi
done
