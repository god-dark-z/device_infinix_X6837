#!/bin/bash
#
# SPDX-FileCopyrightText: 2024-2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# Applies the fenrir bootloader compatibility patches needed to boot AOSP on an
# LK that spoofs verifiedbootstate=green.
#
# These were previously pulled from MillenniumOSS/patches with "git am". That no
# longer works on lineage-24.0 for three reasons:
#
#   1. libfs_avb moved out of system/core into its own repo. On lineage-23.2 it
#      was system/core/fs_mgr/libfs_avb; on lineage-24.0 the whole fs_mgr/ tree
#      is gone from system/core and lives in system/fs/fs_mgr
#      (LineageOS/android_system_fs_fs_mgr).
#   2. fastbootd's GetDeviceLockStatus() was rewritten upstream. It now reads
#      `!= "orange"` instead of `== "green"`, so the old patch context no longer
#      matches.
#   3. MillenniumOSS/patches only has a "sixteen" branch; there is no
#      "seventeen" equivalent to fetch.
#
# The edits are applied in place and are idempotent, so re-sourcing this file
# (or re-running envsetup.sh) is safe and will not create duplicate hunks.

_fenrir_patch() {
    python3 - "$@" <<'PYEOF'
import sys, os

path, marker = sys.argv[1], sys.argv[2]
old, new = sys.argv[3], sys.argv[4]

if not os.path.isfile(path):
    print("  SKIP  %s (not found)" % path)
    sys.exit(2)

with open(path, 'r', newline='', encoding='utf-8') as f:
    data = f.read()

if marker in data:
    print("  OK    %s (already patched)" % path)
    sys.exit(0)

if old not in data:
    print("  FAIL  %s (expected code not found - upstream changed?)" % path)
    sys.exit(1)

if data.count(old) != 1:
    print("  FAIL  %s (expected code matched %d times, want 1)"
          % (path, data.count(old)))
    sys.exit(1)

with open(path, 'w', newline='', encoding='utf-8') as f:
    f.write(data.replace(old, new))

print("  PATCH %s" % path)
PYEOF
}

# Locate the root of the Android source tree.
#
# ANDROID_BUILD_TOP is exported by build/envsetup.sh only *after* it sources
# the vendor setup scripts, so it is normally still unset while this file
# runs, and $(pwd) is only correct when envsetup.sh was sourced from the tree
# root. Anchor the lookup on this script's own location instead: vendorsetup.sh
# always lives inside the source tree, so walking up from it finds the tree
# root even when build/envsetup.sh was sourced from a subdirectory.
_fenrir_find_top() {
    local dir

    dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
    while [ -n "$dir" ] && [ "$dir" != "/" ]; do
        if [ -f "$dir/build/make/core/envsetup.mk" ]; then
            echo "$dir"
            return 0
        fi
        dir="$(dirname "$dir")"
    done

    # Fall back to the environment and the current directory.
    if [ -n "${ANDROID_BUILD_TOP:-}" ] &&
            [ -f "${ANDROID_BUILD_TOP}/build/make/core/envsetup.mk" ]; then
        echo "${ANDROID_BUILD_TOP}"
        return 0
    fi
    if [ -f "build/make/core/envsetup.mk" ]; then
        pwd
        return 0
    fi

    return 1
}

_fenrir_apply() {
    local ret=0
    local top

    top="$(_fenrir_find_top)"
    if [ -z "$top" ]; then
        {
            echo ""
            echo "ERROR: could not locate the Android source tree root."
            echo "       The fenrir compatibility patches were NOT applied."
            echo "       Source build/envsetup.sh from the root of the tree"
            echo "       and re-run before building."
            echo ""
        } >&2
        export FENRIR_PATCHES_FAILED=1
        return 1
    fi

    echo "- Applying fenrir compatibility patches for lineage-24.0 (tree: ${top})"

    # 1/3  libfs_avb: treat a spoofed green state as unlocked so AVB does not
    #      fail verification on fenrir-patched LKs.
    _fenrir_patch \
        "${top}/system/fs/fs_mgr/libfs_avb/util.cpp" \
        'verified_boot_state == "green"' \
        '        return verified_boot_state == "orange";' \
        '        return (verified_boot_state == "orange" || verified_boot_state == "green");' \
        || ret=1

    # 2/3  fastbootd: make the lock check compile-time overridable. Gated by
    #      soong_config_set_bool(fastbootd, bypass_lock_state, true) in device.mk.
    _fenrir_patch \
        "${top}/system/core/fastboot/Android.bp" \
        'FASTBOOT_BYPASS_LOCK_STATE' \
        '    cflags: select(soong_config_variable("fastbootd", "zero_packet"), {
        true: ["-DZERO_PACKET"],
        default: [],
    }),
' \
        '    cflags: select(soong_config_variable("fastbootd", "zero_packet"), {
        true: ["-DZERO_PACKET"],
        default: [],
    }),

    cppflags: select(soong_config_variable("fastbootd", "bypass_lock_state"), {
        true: ["-DFASTBOOT_BYPASS_LOCK_STATE"],
        default: [],
    }),
' \
        || ret=1

    # 3/3  fastbootd: fenrir LKs can still flash through bootloader/fastboot, so
    #      always report unlocked when the bypass flag is set.
    _fenrir_patch \
        "${top}/system/core/fastboot/device/utility.cpp" \
        'FASTBOOT_BYPASS_LOCK_STATE' \
        'bool GetDeviceLockStatus() {
    return android::base::GetProperty("ro.boot.verifiedbootstate", "") != "orange";
}' \
        'bool GetDeviceLockStatus() {
#ifdef FASTBOOT_BYPASS_LOCK_STATE
    return false;
#else
    return android::base::GetProperty("ro.boot.verifiedbootstate", "") != "orange";
#endif
}' \
        || ret=1

    if [ $ret -ne 0 ]; then
        # NOTE: this file is *sourced* by build/envsetup.sh, so `exit` would
        # kill the user's shell and cannot be used here. `return 1` propagates
        # the failure out of the sourcing instead. The messages below go to
        # stderr so they cannot be missed in the "including vendorsetup.sh"
        # output. Do NOT build or ship OTA updates until every patch reports
        # OK: an unpatched tree will fail AVB verification on fenrir-patched
        # LKs and OTA-written slots will not boot (update_verifier then marks
        # the update as failed).
        #
        # FENRIR_PATCHES_FAILED is exported so that BoardConfig.mk can turn
        # this into a hard build error: source_vendorsetup() in
        # build/envsetup.sh ignores the return value of the sourced file, so
        # on its own the build would continue with an unpatched tree.
        {
            echo ""
            echo "ERROR: one or more fenrir patches could not be applied."
            echo "       Inspect the FAIL lines above and rebase them by hand."
            echo "       Building without these patches WILL break boot/OTA"
            echo "       verification on fenrir-patched bootloaders."
            echo ""
        } >&2
        export FENRIR_PATCHES_FAILED=1
        return 1
    else
        echo "OK: fenrir patches in place"
        export FENRIR_PATCHES_FAILED=
    fi

    unset -f _fenrir_patch
    unset -f _fenrir_find_top
    unset -f _fenrir_apply
}

_fenrir_apply