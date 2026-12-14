#
# Copyright (C) 2024 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

# Inherit some common Lineage stuff.
$(call inherit-product, vendor/infinity/config/common.mk)

# Inherit from X6837 device
$(call inherit-product, device/infinix/X6837/device.mk)

BOARD_VENDOR := Infinix
PRODUCT_NAME := infinity_X6837
PRODUCT_DEVICE := X6837
PRODUCT_MANUFACTURER := INFINIX
PRODUCT_BRAND := Infinix
PRODUCT_MODEL := Infinix HOT 40 Pro

PRODUCT_GMS_CLIENTID_BASE := android-transsion
PRODUCT_SYSTEM_NAME := X6837-OP
PRODUCT_SYSTEM_DEVICE := X6837
    
# ---------------------------------------------------------------------------
# Build fingerprint
#
# The tree shipped a stale Android-13 fingerprint string while the build is
# actually Android 17 / CP2A.260605.016, and AOSP's auto-generated system
# fingerprint embedded the build variant ("userdebug") plus the build-user
# placeholder ("eng.androi") as its incremental. Both make the device look
# tampered with to Play Integrity and to attestation checks.
#
# We pin one fingerprint for every partition (system, product, vendor, odm).
# The incremental comes from BUILD_NUMBER (exported by the build script and
# written to out/soong/build_number.txt by Soong), so it always matches
# ro.build.version.incremental.
#
# The "=" (lazy) assignment matters: BUILD_ID, PLATFORM_VERSION and
# BUILD_NUMBER_FROM_FILE are only known when config.mk expands the
# fingerprint, which happens after this product file is parsed.
# ---------------------------------------------------------------------------
INFINITY_BUILD_FINGERPRINT = Infinix/$(TARGET_PRODUCT)/$(TARGET_DEVICE):$(PLATFORM_VERSION)/$(BUILD_ID)/$(BUILD_NUMBER_FROM_FILE):user/release-keys
BUILD_FINGERPRINT = $(INFINITY_BUILD_FINGERPRINT)
BUILD_SYSTEM_FINGERPRINT = $(INFINITY_BUILD_FINGERPRINT)

# ro.product.build.fingerprint is missing on this device (the product partition
# is merged into system), so the system and product partitions disagree.
PRODUCT_PROPERTIES += ro.product.build.fingerprint=$(INFINITY_BUILD_FINGERPRINT)

# Time
LINEAGE_VERSION_APPEND_TIME_OF_DAY := true

# Maintainer
INFINITY_MAINTAINER := Night_Stalker

# Performance fix
PERF_ANIM_OVERRIDE := true

# Camera Apps
PRODUCT_PACKAGES += Aperture

# Dolby Audio
PRODUCT_PACKAGES += \
    LunarisDolby \
    vendor.dolby.hardware.dms@2.0-service \
    vendor.dolby.hardware.dms@2.0 \
    vendor.dolby.hardware.dms@2.0-impl \
    libdlbdsservice \
    libdapparamstorage \
    libdeccfg \
    libdlbpreg \
    libdlbvol \
    libswdap \
    libswgamedap \
    libswvqe

# APN fix
PRODUCT_COPY_FILES += \
    vendor/infinix/X6837/proprietary/etc/apns-conf.xml:$(TARGET_COPY_OUT_SYSTEM)/etc/apns-conf.xml \
    vendor/infinix/X6837/proprietary/etc/apns-conf.xml:$(TARGET_COPY_OUT_VENDOR)/etc/apns-conf.xml
