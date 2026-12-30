# SPDX-License-Identifier: GPL-2.0-only
#
# ZTE ZXHN G7615-XE (China Telecom, ZX279132 quad-core A53, vid=105, HW V1.3,
# OEM SW V2.0.0P1N15A, OEM DT compatible = "zte,132s" / model = "ZTE 132S"):
#  - 512 MiB DDR (32 MiB Wi-Fi WOE offload @ 0x93000000, EL3 patch=9ef80000)
#  - 256 MiB SPI-NAND (Winbond W25N02KVZEIR)
#  - 1x 2.5G RTL8221B (C45 @ MDIO0 PHY1 -> XMAC1/XPCS1/UNI-SerDes1) + 3x 1G (SMAC1..3)
#  - Upstream PON BOSA GN28L95 on SoC i2c0 (p0-7 SCL / p0-8 SDA)
#  - MediaTek MT7916 DBDC Wi-Fi 6 (PCIe0/1 + WOE, caldata in "wlan_ext" @ 0x900000)
#  - 12x active-low GPIO LEDs + 3x GPIO keys
#
# This profile was missing from zwrt-fcm `main` (only zte_g7615a / zte_g7615av5 /
# zte_g7615v2 exist). It is reconstructed from zte_g7615a.mk, which is the other
# canonical ZX279132 Syzygy prod-single-104 board.
#
# ── Why downstream FTTR is NOT enabled here ──────────────────────────────────
# The upstream FTTR stack (kmod-zte-zx279201 + zte-fttrd + luci-app-zte-fttr +
# zte-miniolt) targets the ZX279201A companion switch reached over SSP0/SPI, as
# used by the ZX279133 boards g7615av5 / g7615v2. It does NOT apply to this board:
#
#   * OEM SSP0/SSP1 (ssp@0x14f05000 / ssp@0x14f06000) carry a child node with
#     compatible = "rohm,dh2228fv" (ROHM PMIC). There is no ZX279201 on SPI.
#   * OEM implements FTTR entirely with closed-source modules that do not exist
#     upstream: UX3326, peripheral, optical, switch, netdriver, oamkernel.
#     "mini-olt" has no device link and its uevent carries only INTERFACE/IFINDEX
#     (a driver-created virtual netdev, not a DT-backed platform device).
#   * zte-fttrd requires /dev/peripheral plus the zx201_* register interface; on
#     this board /dev/peripheral (char 106:0) is created by the OEM `peripheral`
#     module over a different transport, so the register interface differs.
#   * Upstream pinctrl hard-locks p0-9/p0-10 on ZX279132 (returns -EPERM) and
#     registers i2c1 with zero pin groups, so the UX3326 I2C bus (i2c-1 @ 0x60)
#     cannot be muxed without patching 110-pinctrl-zx279133.patch.
#
# Adding the av5 FTTR nodes here would only produce a driver that probes and
# then fails, so they are deliberately omitted. See the DTS header for details.

define Device/zte_g7615
  $(Device/zte-zx279132-onu-syzygy)
  DEVICE_VENDOR := ZTE
  DEVICE_MODEL := ZXHN G7615-XE
  DEVICE_DTS := zx279132-zte-g7615
  DEVICE_PACKAGES += \
	kmod-leds-zx279133-sr \
	kmod-mt7915e \
	kmod-mt7916-firmware \
	wpad-openssl \
	zte-wlan-caldata \
	$(ZTE_WIFI_MESH_PACKAGES)
  # OEM /proc/device-tree/compatible reports "zte,132s"; zte,g7615 is what the
  # OpenWrt DTS declares. Both must be listed or sysupgrade / platform_check_image
  # rejects the image on this unit.
  SUPPORTED_DEVICES := zte,132s zte,g7615 zte,zxhn-g7615
endef
TARGET_DEVICES += zte_g7615
