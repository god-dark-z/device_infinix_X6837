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
    
# Build fingerprint
#
# As shipped by the device tree (reverted to the original hardcoded value).
# Fingerprint (build / system / product / vendor)
#
# Every partition must report the SAME certified stock Infinix build string.
# Play Integrity only grants MEETS_DEVICE_INTEGRITY when the device
# fingerprint matches a build in Google certified-device list, so this value
# must stay identical to the original stock one:
#   Infinix/X6837-OP/Infinix-X6837:13/TP1A.220624.014/240929V1624:user/release-keys
# A custom fingerprint (e.g. Infinix/infinity_X6837/X6837:17/...) makes Play
# Store report "device not certified" and downgrades the verdict to basic.
INFINITY_BUILD_FINGERPRINT = Infinix/X6837-OP/Infinix-X6837:13/TP1A.220624.014/240929V1624:user/release-keys
BUILD_FINGERPRINT = $(INFINITY_BUILD_FINGERPRINT)
BUILD_SYSTEM_FINGERPRINT = $(INFINITY_BUILD_FINGERPRINT)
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
