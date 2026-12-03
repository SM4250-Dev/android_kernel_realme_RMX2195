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
LEGACY_WARNINGS="-Wno-error=strict-prototypes -Wno-error=implicit-int \
-Wno-error=implicit-function-declaration -Wno-error=incompatible-pointer-types \
-Wno-error=return-type -Wno-error=int-conversion -Wno-error=enum-conversion \
-Wno-error=deprecated-declarations -Wno-error=address-of-packed-member \
-Wno-error=unused-but-set-variable -Wno-error=unused-variable -Wno-error=format"
if [ "$WARN_SUPPRESS" = "0" ]; then
        KCFLAGS_EXTRA=""
else
        KCFLAGS_EXTRA="$LEGACY_WARNINGS"
fi
export KCFLAGS="${KCFLAGS:-} $KCFLAGS_EXTRA"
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
        git clone https://github.com/LineageOS/android_prebuilts_clang_kernel_linux-x86_clang-r416183b -b lineage-20.0 ../clang --depth=1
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
make O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" $DEFCONFIG
grep CONFIG_LOCALVERSION out/.config

# Debug/logging options are layered on top of either the Realme UI or the
# LineageOS defconfig so a single toggle enables kernel logging.
if [[ "$DEBUG_BUILD" == "1" || "$DEBUG_BUILD" == "true" ]]; then
echo -e "$blue    \nEnabling kernel debug logging...\n $nocol"
./scripts/config --file out/.config \
        -e DEBUG_KERNEL -e DEBUG_FS -e DYNAMIC_DEBUG -e DEBUG_INFO \
        -e DEBUG_INFO_DWARF4 -e MAGIC_SYSRQ -e MAGIC_SYSRQ_SERIAL \
        -e PRINTK_TIME -e KALLSYMS -e KALLSYMS_ALL -e PSTORE \
        -e PSTORE_CONSOLE -e PSTORE_PMSG -e PSTORE_RAM \
        -e DETECT_HUNG_TASK -e DEBUG_MUTEXES -e DEBUG_SPINLOCK
make O=out ARCH=arm64 HOSTCC="$HOSTCC" olddefconfig
fi

sleep 2
# Build start
echo -e "$blue    \nStarting kernel compilation...\n $nocol"
make -j$(nproc --all) O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" CC="ccache clang" CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu-
make -j$(nproc --all) O=out ARCH=arm64 HOSTCC="$HOSTCC" KCFLAGS="$KCFLAGS" CC="ccache clang" CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu- dtbs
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
