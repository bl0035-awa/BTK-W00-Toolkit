#!/system/bin/sh
# BTK-W00 single-run root handoff: W4 already cleared sig_enforce.
# The first external command must be insmod, before the vendor daemon re-enables
# signature checking.  Start RTD/rootd immediately afterwards for host access.
LOG=/data/local/tmp/btk_late/root_script.log
exec >>"$LOG" 2>&1
echo "=== root script start ==="

/data/local/tmp/btk_late/libksud.so insmod /data/local/tmp/btk_late/btk_kernelsu_shim_v3.ko allow_shell=1
INSMOD_RC=$?
echo "insmod_rc=$INSMOD_RC"
echo "sig_after=$(cat /sys/module/module/parameters/sig_enforce 2>/dev/null)"
grep -i kernelsu /proc/modules 2>/dev/null

/data/local/tmp/btk_rootd
echo "rootd_rc=$?"

if [ "$INSMOD_RC" -eq 0 ]; then
    /data/local/tmp/btk_late/libksud.so late-load --allow-shell --kmi android12-5.10 --package-name com.resukisu.resukisu
    echo "late_rc=$?"
    grep -i kernelsu /proc/modules 2>/dev/null
fi

# Keep SELinux permissive so the root shell and BakaSU module setup remain usable.
echo 0 > /sys/fs/selinux/enforce 2>/dev/null
echo "enforce_rc=$?"
id
exit 0
