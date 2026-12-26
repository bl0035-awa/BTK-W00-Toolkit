#!/system/bin/sh
# Install one staged .hwt into Huawei Themes' local theme directory as root.
# Usage: sh hwt_install_helper.sh <staged-hwt> <target-name.hwt>
set -e
SRC="$1"
NAME="$2"
DIR="/sdcard/Huawei/Themes"

if [ -z "$SRC" ] || [ -z "$NAME" ]; then
  echo "usage: hwt_install_helper.sh <staged.hwt> <target.hwt>" >&2
  exit 2
fi

# Create/repair the local theme directory, then stop Theme Manager before
# changing its scan directory and cache.
mkdir -p "$DIR" || exit 11
chmod 2775 "$DIR" 2>/dev/null || true
input keyevent KEYCODE_WAKEUP >/dev/null 2>&1 || true
wm dismiss-keyguard >/dev/null 2>&1 || true
am force-stop com.huawei.android.thememanager >/dev/null 2>&1 || true
rm -rf "$DIR/.cache/$NAME" 2>/dev/null || true

cp "$SRC" "$DIR/$NAME" || exit 12
chown media_rw:media_rw "$DIR/$NAME" 2>/dev/null || true
chmod 0664 "$DIR/$NAME" 2>/dev/null || true
sync
[ -s "$DIR/$NAME" ] || exit 13
[ -f "$DIR/$NAME" ] || exit 13

# Start the MAIN Theme Manager activity: its cold start triggers the local
# HWT scan that populates .cache/<name>.hwt.
am start -n com.huawei.android.thememanager/.HwThemeManagerActivity >/dev/null 2>&1 || true
exit 0
