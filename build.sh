#Set Color
blue='\033[0;34m'
grn='\033[0;32m'
yellow='\033[0;33m'
red='\033[0;31m'
nocol='\033[0m'
txtbld=$(tput bold)
txtrst=$(tput sgr0)
export KBUILD_BUILD_USER=mnrdnn
export KBUILD_BUILD_HOST=udyneosprjkt-ubuntu
GAS="$(pwd)/../gas"
TC_DIR="$(pwd)/../clang"
# AOSP prebuilts nest the selected clang under clang-rXXXXXXX/; resolve it.
if [ ! -x "$TC_DIR/bin/clang" ]; then
        for cand in "$TC_DIR"/clang-r*; do
                [ -x "$cand/bin/clang" ] && TC_DIR="$cand" && break
        done
fi
export PATH="$TC_DIR/bin:$PATH"
export PATH="$TC_DIR/:$PATH"
export PATH="$GAS/bin:$PATH"
export PATH="$GAS/:$PATH"
DEFCONFIG="RMX2195_defconfig"
KERNELNAME="RMX2195-RUI"

# Debug/logging build: set DEBUG_BUILD=1 (or use the workflow "debug" toggle)
# to enable dynamic debug, debugfs, debug info and persistent kernel logs.
DEBUG_BUILD="${DEBUG_BUILD:-0}"

# Old vendor code trips warnings that this kernel promotes to errors with
# Clang 12. Keep them visible but non-fatal; set WARN_SUPPRESS=0 to make them
# fatal again.
WARN_SUPPRESS="${WARN_SUPPRESS:-1}"
# Only keep warnings the compiler actually knows: clang rejects (and with
# -Werror aborts on) options such as -Werror=unused-but-set-variable, which
# only GCC implements. Each flag is probed before it is added.
LEGACY_WARNINGS="strict-prototypes implicit-int implicit-function-declaration
incompatible-pointer-types return-type int-conversion enum-conversion
deprecated-declarations address-of-packed-member unused-variable format
unused-but-set-variable"
if [ "$WARN_SUPPRESS" = "0" ]; then
        KCFLAGS_EXTRA=""
else
        KCFLAGS_EXTRA=""
        for warn in $LEGACY_WARNINGS; do
                if clang -Werror=unknown-warning-option -Wno-error="$warn" -x c -c /dev/null -o /dev/null >/dev/null 2>&1; then
                        KCFLAGS_EXTRA="$KCFLAGS_EXTRA -Wno-error=$warn"
                fi
        done
fi
# Use clang's integrated assembler: the external GNU as from the GAS prebuilts cannot
# parse the debug directives clang emits for the vdso (vgettimeofday.o), which
# otherwise aborts the build with "junk at end of line".
export KCFLAGS="${KCFLAGS:-} $KCFLAGS_EXTRA -integrated-as"
export HOSTCC="${HOSTCC:-cc}"

clean() {
echo -e " "
        rm -rf  ./out/
        make O=out clean
        make O=out mrproper
echo -e "Cleared"
sleep 2

}
if [[ $1 == "-mr" || $1 == "clean" ]]; then
clean
exit
fi
update() {
echo -e " "
        sudo apt-get update
        sudo apt-get install -y cpio ccache build-essential bc curl git zip ftp gcc-aarch64-linux-gnu gcc-arm-linux-gnueabi libssl-dev lftp zstd wget libfl-dev python3 libarchive-tools device-tree-compiler zsh
echo -e "Dependencies installed"
sleep 2
}

if [[ $1 == "up" || $1 == "update" ]]; then
update
exit
fi

clang() {
echo -e " "
        git clone https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86 -b android13-release ../clang --depth=1
        git clone https://android.googlesource.com/platform/prebuilts/gas/linux-x86 -b master ../gas --depth=1
echo -e "Clone clang Compiler"
sleep 2
}
if [[ $1 == "clang" || $1 == "--clang" ]]; then
clang
fi

compile() {

# rm -rf out && mkdir -p out
echo -e "$blue    \nMake DefConfig\n $nocol"
mkdir -p out
make O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" $DEFCONFIG || exit 1
# Resolve symbols that only become visible once the compiler is probed (JUMP_LABEL,
# SHADOW_CALL_STACK, the branch profiling choice, ...). Without this, syncconfig
# restarts during the build, asks the questions on a non-interactive stdin and
# prints "Error in reading or end of file".
make O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" CC=clang \
        CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
        CLANG_TRIPLE=aarch64-linux-gnu- olddefconfig || exit 1
grep -E "CONFIG_LOCALVERSION|CONFIG_BRANCH_PROFILE|CONFIG_PROFILE_ALL_BRANCHES" out/.config

# Debug/logging options are layered on top of either the Realme UI or the
# LineageOS defconfig so a single toggle enables kernel logging.
if [[ "$DEBUG_BUILD" == "1" || "$DEBUG_BUILD" == "true" ]]; then
echo -e "$blue    \nEnabling kernel debug logging (detailed)...\n $nocol"
./scripts/config --file out/.config \
        -e DEBUG_KERNEL -e DEBUG_FS -e DYNAMIC_DEBUG -e DEBUG_INFO \
        -e DEBUG_INFO_DWARF4 -e MAGIC_SYSRQ -e MAGIC_SYSRQ_SERIAL \
        -e PRINTK_TIME -e KALLSYMS -e KALLSYMS_ALL -e PSTORE \
        -e PSTORE_CONSOLE -e PSTORE_PMSG -e PSTORE_RAM \
        -e DETECT_HUNG_TASK -e DEBUG_MUTEXES -e DEBUG_SPINLOCK
make O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" CC=clang \
        CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
        CLANG_TRIPLE=aarch64-linux-gnu- olddefconfig || exit 1

# Detailed commit + debug information for the release notes / artifact naming
echo -e "$txtbld[DEBUG] Kernel: $(make kernelversion)$nocol"
echo -e "$txtbld[DEBUG] Defconfig: $DEFCONFIG$nocol"
echo -e "$txtbld[DEBUG] Commit: $(git rev-parse --short HEAD 2>/dev/null || echo unknown) ($(git log -1 --pretty=%s 2>/dev/null))$nocol"
echo -e "$txtbld[DEBUG] Branch: $(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)$nocol"
echo -e "$txtbld[DEBUG] Build user: ${KBUILD_BUILD_USER} ($KBUILD_BUILD_HOST)$nocol"
echo -e "$txtbld[DEBUG] Log buffer: $(grep CONFIG_LOG_BUF_SHIFT= out/.config | cut -d= -f2) bits"

# Persist detailed debug info for the release/artifact
DEBUG_INFO_FILE="out/debug-info.txt"
{
  echo "Build timestamp: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  echo "Kernel version: $(make kernelversion 2>/dev/null || echo unknown)"
  echo "Defconfig: $DEFCONFIG"
  echo "Commit: $(git rev-parse HEAD 2>/dev/null || echo unknown)"
  echo "Short commit: $(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
  echo "Commit subject: $(git log -1 --pretty=%s 2>/dev/null || echo unknown)"
  echo "Branch: $(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  echo "Builder: ${KBUILD_BUILD_USER} @ ${KBUILD_BUILD_HOST}"
  echo "Debug: $DEBUG_BUILD (WARN_SUPPRESS=$WARN_SUPPRESS)"
  echo "Architecture: arm64"
  echo "Compiler: ${HOSTCC:-cc} + clang"
  echo
  echo "== OPlus / diagnostic features enabled =="
  grep -E "CONFIG_OPLUS_FEATURE_(DETAILHEAD|UBOOT_LOG|HUNG_TASK_ENHANCE|DEATH_HEALER|PANIC_FLUSH)=y" out/.config || echo "  (none)"
  echo
  echo "== Log/console settings =="
  grep -E "CONFIG_(LOG_BUF_SHIFT|CONSOLE_LOGLEVEL_DEFAULT|CONSOLE_LOGLEVEL_QUIET|PRINTK_TIME|PANIC_TIMEOUT|PANIC_ON_OOPS)=" out/.config || true
  echo
  echo "== PSTORE / persistent logs =="
  grep -E "CONFIG_PSTORE(_RAM|_CONSOLE|_PMSG|_RAM_ALIGN)?=" out/.config || true
} > "$DEBUG_INFO_FILE" 2>/dev/null || true
echo -e "$txtbld[DEBUG] Debug info written to $DEBUG_INFO_FILE$nocol"
fi

sleep 2
# Build start
echo -e "$blue    \nStarting kernel compilation...\n $nocol"
make -j$(nproc --all) O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" CC="ccache clang" CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu-
if [ $? -ne 0 ]; then
        echo -e "${red}Kernel build failed${nocol}"
        exit 1
fi
make -j$(nproc --all) O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" CC="ccache clang" CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu- dtbs
if [ $? -ne 0 ]; then
        echo -e "${red}DTB build failed${nocol}"
        exit 1
fi
# Pack device-tree blobs for AnyKernel/Flashing
touch out/arch/arm64/boot/dtb.img out/arch/arm64/boot/dtbo.img
find out/arch/arm64/boot/dts -type f -name '*.dtb' -print0 | sort -z | xargs -0 cat > out/arch/arm64/boot/dtb.img
if find out/arch/arm64/boot/dts -type f -name '*.dtbo' | grep -q .; then
	find out/arch/arm64/boot/dts -type f -name '*.dtbo' -print0 | sort -z | xargs -0 cat > out/arch/arm64/boot/dtbo.img
else
	: > out/arch/arm64/boot/dtbo.img
fi
IMAGE=$(pwd)/out/arch/arm64/boot/Image.gz
if ! [ -a "$IMAGE" ]; then
        echo -e "Error"
        exit 1
else
git clone --depth=1 -b RMX2195 https://github.com/SM4250-Dev/Anykernel3.git AnyKernel
cp out/arch/arm64/boot/Image.gz AnyKernel
cp out/arch/arm64/boot/dtb.img AnyKernel
if [ -s out/arch/arm64/boot/dtbo.img ]; then cp out/arch/arm64/boot/dtbo.img AnyKernel; fi
echo -e "Copying to Anykernel"
sleep 10

fi
}

# Helper commands end here.
if [[ $1 == "-mr" || $1 == "clean" || $1 == "up" || $1 == "update" || $1 == "clang" || $1 == "--clang" ]]; then
exit 0
fi

# Resolve the defconfig: no argument (or "gas"/"build") builds the Realme UI
# config, "lineage" builds the LineageOS config and anything else is treated
# as a custom defconfig name (with or without the _defconfig suffix). The
# kernel name - and therefore the zip/release name - follows the defconfig.
case "$1" in
        ""|gas|build|rmx2195|RMX2195|RMX2195_defconfig)
                DEFCONFIG="RMX2195_defconfig"
                KERNELNAME="RMX2195-RUI"
                ;;
        lineage|-l)
                DEFCONFIG="RMX2195_lineage_defconfig"
                KERNELNAME="RMX2195-lineage"
                ;;
        *)
                CUSTOM="$(basename "$1")"
                [[ "$CUSTOM" == *_defconfig ]] || CUSTOM="${CUSTOM}_defconfig"
                if [ ! -f "arch/arm64/configs/$CUSTOM" ]; then
                        echo -e "${red}Defconfig not found:${nocol} arch/arm64/configs/$CUSTOM"
                        exit 1
                fi
                DEFCONFIG="$CUSTOM"
                KERNELNAME="${CUSTOM%_defconfig}"
                ;;
esac

echo -e " "
echo -e "${txtbld}Config:${txtrst} $DEFCONFIG"
echo -e "${txtbld}Kernel:${txtrst} $KERNELNAME"
echo -e "${txtbld}Debug:${txtrst} $DEBUG_BUILD (warning suppression: $WARN_SUPPRESS)"
echo -e "${txtbld}ARCH:${txtrst} arm64"
echo -e "${txtbld}Username:${txtrst} $KBUILD_BUILD_USER"
echo -e "$(make kernelversion)"

compile
echo -e "Compressing to Anykernel.zip"
cd AnyKernel
zip -r9 "${KERNELNAME}.zip" * -x .git README.md *placeholder "${KERNELNAME}.zip"
echo -e "$blue    \nKernel Builded check Anykernel Folder...\n $nocol"
