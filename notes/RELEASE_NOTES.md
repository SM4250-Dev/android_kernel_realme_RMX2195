# Realme C15 (SM6115) — LineageOS kernel build (Lineage only, debug)

This repo builds the **LineageOS defconfig only** (lineage). It is a kernel-only
build for the Realme C15 (SM6115, Qualcomm) platform, cleaned of non-essential
OPlus code and configured with boot diagnostics, persistent logs, and on-boot
log output for debugging bootloops, fastboot, and TWRP recovery.

## What this build contains

### OPlus cleanup
Non-essential OPlus-only features are disabled; essential SM6115/QCOM
charger and safety features are kept:

Disabled (example): NFC, ZRAM_OPT, RF_CABLE_MONITOR, BT_BUG_STABILITY,
ION_BOOSTPOOL, POWERINFO_FTM, plus earlier cleanup (UBOOT_LOG/PHOENIX/
DEATH_HEALER removed in the very first pass — re-enabled below for debug).

Enabled (essential + diagnostic):
- OPLUS_SYSTEM_KERNEL_QCOM, SM6115R_CHARGER, QPNP_QG
- SHORT_C/HW/IC_BATT check (safety)
- DETAILHEAD, UBOOT_LOG, HUNG_TASK_ENHANCE, DEATH_HEALER, PANIC_FLUSH

### Log output / persistence
- LOG_BUF_SHIFT=19 (2MB) + QCOM_INITIAL_LOGBUF (256KB)
- PRINTK_TIME, console loglevel 7, QUIET=0 (logs print during boot)
- PSTORE RAM/CONSOLE/PMSG for persistent logs
- PANIC_ON_OOPS + PANIC_TIMEOUT=5

## Building locally

Requirements: `git`, `make`, `clang` (android13-release prebuilt), `gcc` aarch64 toolchain,
`ccache`, `device-tree-compiler`, `bc`, `cpio`, `zstd`.

Quick start:
    ./build.sh lineage

This builds only the lineage defconfig into `out/`, then packages
`AnyKernel/RMX2195-lineage.zip`.

Debug build (detailed logs + out/debug-info.txt):
    DEBUG_BUILD=1 ./build.sh lineage

The debug build prints:
  - Kernel version, defconfig, commit (short+subject), branch, builder
  - Writes `out/debug-info.txt` with the exact config/feature list
  - Enables DEBUG_FS, DYNAMIC_DEBUG, PSTORE, DETECT_HUNG_TASK, etc.

## Manual defconfig-only build
    make O=out ARCH=arm64 RMX2195_lineage_defconfig
    make O=out ARCH=arm64 CC=clang CROSS_COMPILE=aarch64-linux-gnu- olddefconfig
    make -j$(nproc) O=out ARCH=arm64 CC=clang CROSS_COMPILE=aarch64-linux-gnu- Image dtbs

## Verifying the config
    grep -E "CONFIG_(LOG_BUF_SHIFT|CONSOLE_LOGLEVEL|PANIC_ON_OOPS|QCOM_INITIAL_LOGBUF|PSTORE_RAM|OPLUS_FEATURE_UBOOT_LOG)=" out/.config

## After a bootloop / fastboot / TWRP
1. Enter TWRP.
2. View immediate logs: `dmesg` or `cat /proc/boot_dmesg`
3. Persistent logs (survived reboot): `ls /proc/pstore/` then
   `cat /proc/pstore/dmesg-ramoops-*`
4. Look for the last "OOPS"/"BUG"/"hung task" entry — that is your boot
   failure point. hung_task traces show the exact blocked task.

## Workflow
- GitHub Actions `.github/workflows/build.yml` builds **lineage only**,
  names artifacts/releases with `-debug` when the debug input is on,
  and uploads `debug-info.txt` + vmlinux/System.map.
- Push to `aosp` branch to trigger builds (debug input defaults to true on
  manual dispatch).

## Branch
- `aosp`: this branch (debug-ready lineage kernel)
- `13.0`: upstream baseline

## Author notes
- Panics flush with PANIC_ON_OOPS; set PANIC_TIMEOUT higher if you need
  time to read output before auto-reboot.

## Build fixes (undefined references)

If the build fails with undefined references to vendor helpers, two known
fixes live in this branch:

- `is_fulldump_enable`: `kernel/panic_flush.c` only calls it when
  `CONFIG_OPLUS_FEATURE_QCOM_MINIDUMP_ENHANCE` is enabled (already guarded),
  so `PANIC_FLUSH` works without the vendor minidump object.
- `is_support_chip`: the OPlus-modified NFC drivers (`NFC_NQ`, `NFC_PN553_DEVICES`)
  call a helper from `oplus_nfc.c`, which is only built with `CONFIG_OPLUS_NFC`.
  For devices without NFC (Realme C15 has none), those drivers are disabled in
  the lineage defconfig.

Verify with:
    nm out/kernel/panic_flush.o | grep -i is_fulldump   # should be empty
    ls out/drivers/nfc/nq-nci.o out/drivers/nfc/pn553-i2c/pn553.o  # should be absent
