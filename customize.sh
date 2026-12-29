#!/system/bin/sh
# MicShare (concurrent mic) installer — Magisk / KernelSU / APatch.
# Picks the payload matching the device ABI and cleans the unused variants.

command -v ui_print >/dev/null 2>&1 || ui_print() { echo "$1"; }
command -v abort    >/dev/null 2>&1 || abort()    { ui_print "$1"; exit 1; }
command -v set_perm >/dev/null 2>&1 || set_perm() {
    chown "$2:$3" "$1" 2>/dev/null
    chmod "$4" "$1" 2>/dev/null
}

ui_print "- MicShare (concurrent mic) v1.0"

SDK=$(getprop ro.build.version.sdk 2>/dev/null)
if [ -n "$SDK" ] && [ "$SDK" -lt 29 ]; then
    abort "! Android 10+ (SDK 29) required; found SDK $SDK"
fi

ABI=""
case "${ARCH:-}" in
    arm64) ABI=arm64 ;;
    arm)   ABI=armv7 ;;
esac
if [ -z "$ABI" ]; then
    case "$(getprop ro.product.cpu.abi 2>/dev/null)" in
        arm64*)   ABI=arm64 ;;
        armeabi*) ABI=armv7 ;;
    esac
fi
[ -z "$ABI" ] && abort "! Unsupported ABI (${ARCH:-unknown}); needs arm64-v8a or armeabi-v7a"

ui_print "- Target ABI: $ABI"

mv "$MODPATH/payload/libmicshare_${ABI}.so" "$MODPATH/payload/libmicshare.so" || abort "! libmicshare_${ABI}.so missing"
mv "$MODPATH/payload/mapinject_${ABI}"       "$MODPATH/payload/mapinject"       || abort "! mapinject_${ABI} missing"

rm -f "$MODPATH/payload/libmicshare_arm64.so" "$MODPATH/payload/libmicshare_armv7.so" \
      "$MODPATH/payload/mapinject_arm64"      "$MODPATH/payload/mapinject_armv7"

set_perm "$MODPATH/payload/mapinject"       0 0 0755
set_perm "$MODPATH/payload/libmicshare.so"  0 0 0644
set_perm "$MODPATH/service.sh"              0 0 0755
set_perm "$MODPATH/sepolicy.rule"           0 0 0644

ui_print "- Installed. Reboot the device to load (Zygisk is not required)."
