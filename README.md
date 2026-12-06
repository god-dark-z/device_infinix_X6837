# Device tree for the Infinix HOT 40 Pro (X6837)

## Device specifications

| Basic                   | Spec                                                        |
| ----------------------- | :---------------------------------------------------------- |
| SoC                     | MediaTek Helio G99 (6nm)                                    |
| CPU                     | Octa-core (2x2.2 GHz Cortex-A76 & 6x2.0 GHz Cortex-A55)     |
| GPU                     | Mali-G57 MC2                                                |
| Memory                  | 8GB / 12GB                                                  |
| Shipped Android version | 13                                                          |
| Storage                 | 128GB / 256GB                                               |
| MicroSD                 | MicroSDXC                                                   |
| Battery                 | Non-removable Li-Po 5000 mAh                                |
| Dimensions              | 168.6 x 76.6 x 8.3 mm                                       |
| Display                 | 1080 x 2460 pixels, 6.78 inches                             |
| Rear Camera 1           | 108 MP, f/1.8, (wide), 0.64µm, AF                           |
| Rear Camera 2           | 2 MP, f/2.4, (macro)                                        |
| Rear Camera 3           | QVGA                                                        |
| Front Camera            | 32 MP, f/2.2, (wide)                                        |


## Device Picture

![Infinix HOT 40 Pro](https://fdn2.gsmarena.com/vv/pics/infinix/infinix-hot-40-pro-1.jpg)

## Building for Android 17 (lineage-24.0)

`lineage-24.0` is the LineageOS branch for Android 17. The port of this tree from
`lineage-23.0` (Android 16) consisted of four changes:

1. **`BoardConfig.mk`** – include `device/lineage/sepolicy/libion/sepolicy.mk`
   and add `hardware/mediatek/vintf/mediatek_framework_compatibility_matrix_aidl.xml`
   to `DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE`. `BOARD_VNDK_VERSION` is
   deliberately left unset: `build/make/core/config.mk` clears it on Android 16+.
2. **`device.mk`** – `PRODUCT_ENFORCE_SELINUX_TREBLE_LABELING := false` downgrades
   the Android 17 Treble labeling check to warnings (MTK/Transsion blobs are not
   labeled to that standard); `soong_config_set_bool(libion, legacy_impl, true)`
   selects the legacy ION ABI that MT6789's gralloc needs. `fastbootd` is shipped
   by `vendor/lineage/config/common.mk`, so it is not repeated here.
3. **`rootdir/etc/init/hw/init.mt6789.rc`** – the codec2 service is now restarted
   as `android-hardware-media-c2-hal` (the AIDL name from `hardware/mediatek`
   `aidl/codec2`); the old HIDL `-1-2` suffixed name no longer exists.
4. **`vendorsetup.sh`** – re-applies the fenrir bootloader compatibility patches.
   On Android 17 `libfs_avb` moved from `system/core/fs_mgr/` to its own
   `system/fs/fs_mgr/` repo, so the old `git am` from MillenniumOSS/patches no
   longer applies; the three hunks are now applied in place and are idempotent.

### Repos this tree needs that are not in the LineageOS manifest

Neither `hardware/mediatek` nor `device/mediatek` is synced by the LineageOS
manifest, so they must come from a local manifest or your own fork. The following
are required and have `lineage-24.0` branches:

| Path | Repo | Branch | Notes |
| ---- | ---- | ------ | ----- |
| `hardware/mediatek` | [halcyonproject/hardware_mediatek](https://github.com/halcyonproject/hardware_mediatek) | `17.0` | **Must be a tree that still carries `aidl/codec2`.** `LineageOS/android_hardware_mediatek@lineage-24.0` dropped `aidl/codec2` entirely, but `device.mk` still packages `android.hardware.media.c2-mtk-service` and sets the `android_hardware_mediatek_codec2` soong config, so the build fails against the upstream tree. `halcyonproject/hardware_mediatek` is otherwise byte-identical to `LineageOS/android_hardware_mediatek@lineage-24.0` for all 763 shared files and adds exactly the 7 `aidl/codec2` files. |
| `device/mediatek` | [LineageOS/android_device_mediatek](https://github.com/LineageOS/android_device_mediatek) | `lineage-24.0` | BoardConfig includes `device/mediatek/sepolicy_vndr/SEPolicy.mk`, so `device/mediatek` is needed too |
| `device/infinix/X6837-kernel` | your kernel repo | — | must provide `ramdisk/modules.load` and `vendor_dlkm/modules.load` |

The init action

```
on property:sys.boot_completed=1
    restart android-hardware-media-c2-hal
```

in `rootdir/etc/init/hw/init.mt6789.rc` refers to the service name declared by
`aidl/codec2/android.hardware.media.c2-mtk-service.rc`:

```
service android-hardware-media-c2-hal /vendor/bin/hw/android.hardware.media.c2-mtk-service
```

That name is identical to the AOSP default service in `frameworks/av`
(`android.hardware.media.c2-default-service.rc`), but the AOSP module is
`enabled: false` and is not built unless a device tree enables it. Do not enable
it here: both would declare the same init service name *and* both would declare
the same AIDL `android.hardware.media.c2` VINTF instance, so init would keep
only the first definition parsed and the VINTF manifests would conflict.

### VINTF `target-level` — do not bump it

`configs/vintf/manifest.xml` declares `target-level="7"`. That is the FCM level of
the **vendor image** (Android 13), not of the Android 17 you are compiling. See
the comment at the top of that file before touching it.

## Boot-failure triage notes (verified against AOSP/LineageOS sources)

These notes record what has already been checked, so the same dead ends are not
re-walked. They were verified by reading the upstream sources directly.

* **`rootdir/etc/fstab.mt6789` is unchanged from `lineage-23.0`.** The only
  Android 16 → 17 difference in the mount table is the file-system-type of
  `system`/`product`/`system_ext` in `BoardConfig.mk`; the two
  `vendor_dlkm`/`odm_dlkm` rows are byte-identical to the working Android 16
  fstab. Do not "clean up" the duplicate rows: `fs_mgr` treats consecutive
  entries with the same mount point as ordered alternatives
  (`system/fs/fs_mgr/fs_mgr.cpp` on Android 17,
  `system/core/fs_mgr/fs_mgr.cpp` on Android 16, `mount_with_alternatives()`),
  and the fallback entry is retried on the *same* dm device with the other
  filesystem type. A `erofs: cannot find valid erofs superblock` followed by
  `EXT4-fs: Can't find ext4 filesystem` on one `dm-N` therefore means *both*
  types failed on that device, not that the second row is broken. In first
  stage the device hand-off is unconditional
  (`system/core/init/first_stage_mount.cpp`, `MountPartition()`), so the second
  row always re-probes the same `dm-N`.
* **`BOARD_USES_ODM_DLKMIMAGE` is derived, not an input.**
  `build/make/core/board_config.mk` clears it and re-derives it from
  `BOARD_ODM_DLKMIMAGE_FILE_SYSTEM_TYPE`, so setting it in this tree is
  redundant (the earlier `BOARD_USES_ODM_DLKIMAGE` typo was harmless for the
  same reason: the name appears nowhere else in the tree).
* **Android 17 removed the legacy Virtual-A/B fallback.** Android 16 fell back
  to kernel dm-snapshot when userspace snapshots were unavailable; Android 17
  rejects the legacy backend outright
  (`system/fs/fs_mgr/libsnapshot/snapshot.cpp`) and
  `libsnapshot/utility.cpp` reports `CanUseUserspaceSnapshots() == true`
  unconditionally. `ublk` is additionally gated on kernel ≥ 6.6
  (`libsnapshot/capabilities.cpp`, `KernelSupportsUblk()`), so on the
  `5.10 ... android12-9` kernel snapshots run through **dm-user**
  (`CONFIG_DM_USER` is present in `android12-5.10`). A `/data` that still
  carries Android 16 snapshot metadata cannot be resumed by Android 17, and
  the resulting first-stage failure is fatal (`init/first_stage_init.cpp`:
  `"Failed to mount required partitions early ..."`). **Format `/data` when
  moving from an Android 16 build to this one.**

* **The `restart android-hardware-media-c2-hal` action cannot reboot the
  device.** `SVC_CRITICAL` is only set by an explicit `critical` option in a
  service definition (`system/core/init/service_parser.cpp`), and the codec2
  service is not declared critical. A crash loop there restarts the service but
  does not abort init.
* **A missing `ublk`/`dm-snapshot` kernel is not fatal on Android 17.** The
  first-stage init only starts `snapuserd` when a snapshot merge is pending
  (`fs_mgr/libsnapshot/snapshot.cpp`, `SnapshotManager::IsSnapuserdRequired()`),
  and `init/snapuserd_transition.cpp` has an explicit `-noublk` (dm-user)
  fallback path. The `5.10 ... android12-9` GKI kernel has no ublk and no
  dm-snapshot support; that is expected for this tree.
* **init's reboot-on-crash path is what lands the device in recovery.**
  `system/core/init/service.cpp` aborts init when a *critical* service has died
  more than four times within four minutes, and
  `system/core/init/reboot_utils.cpp` then reboots to
  `androidboot.init_fatal_reboot_target`, which this tree sets to `recovery` in
  `BoardConfig.mk`. A `console-ramoops` capture taken after such a reboot
  therefore shows the *recovery* boot, not the ROM boot, and its `init` is the
  recovery's own init rather than AOSP init.
