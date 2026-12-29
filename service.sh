#!/system/bin/sh
# MicShare (concurrent mic) v1.0 — service.sh
# Injects libmicshare.so into audioserver after boot so two apps can capture the mic at once.
# Payload derived from COPG (Apache-2.0).

MODDIR=${0%/*}
PAYLOAD="$MODDIR/payload"
INJECTOR="$PAYLOAD/mapinject"
LIB="$PAYLOAD/libmicshare.so"

TOGGLE=/data/system/micshare        # user-facing switch: 1 = on, 0 = off
LIVE=/data/system/copg_micshare     # path compiled into libmicshare.so; mirror of TOGGLE

[ -x "$INJECTOR" ] && [ -f "$LIB" ] || exit 0

until [ "$(getprop sys.boot_completed)" = "1" ]; do
    sleep 2
done
sleep 5

if [ ! -f "$TOGGLE" ]; then
    echo 1 > "$TOGGLE" 2>/dev/null
    chmod 0644 "$TOGGLE" 2>/dev/null
fi

(
    LAST=""; LAST_T=0; CRASH=0; MAX=3

    while true; do
        EN=$(cat "$TOGGLE" 2>/dev/null)
        [ -z "$EN" ] && EN=0

        # The payload reads LIVE on every capture; keep it mirrored to the toggle.
        echo "$EN" > "$LIVE" 2>/dev/null
        chmod 0644 "$LIVE" 2>/dev/null

        if [ "$EN" = "1" ] && [ "$CRASH" -lt "$MAX" ]; then
            PID=$(pidof audioserver 2>/dev/null | tr ' ' '\n' | head -n 1)
            if [ -n "$PID" ] && [ "$PID" != "$LAST" ]; then
                NOW=$(date +%s 2>/dev/null)
                [ -n "$NOW" ] || NOW=0
                # Crash guard: rapid audioserver restarts after an injection count as crashes.
                if [ -n "$LAST" ] && [ "$((NOW - LAST_T))" -lt 15 ]; then
                    CRASH=$((CRASH + 1))
                fi
                if [ "$CRASH" -lt "$MAX" ] && "$INJECTOR" "$PID" "$LIB" >/dev/null 2>&1; then
                    LAST="$PID"
                    LAST_T="$NOW"
                fi
            fi
        fi

        sleep 5
    done
) &

exit 0
