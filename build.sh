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

# LineageOS/AOSP build: stock hardware support with the Oplus
# userspace-only features removed (see the defconfig header).
if [[ $1 == "lineage" || $1 == "-l" ]]; then
        DEFCONFIG="RMX2195_lineage_defconfig"
        KERNELNAME="RMX2195-lineage"
fi
clear
echo -e " "
echo -e "${txtbld}Config:${txtrst} $DEFCONFIG"
echo -e "${txtbld}ARCH:${txtrst} arm64"
echo -e "${txtbld}Username:${txtrst} $KBUILD_BUILD_USER"
echo -e "$(make kernelversion)"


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
make O=out ARCH=arm64 HOSTCC="${HOSTCC:-cc}" $DEFCONFIG
grep CONFIG_LOCALVERSION out/.config

sleep 2
# Build start
echo -e "$blue    \nStarting kernel compilation...\n $nocol"
make -j$(nproc --all) O=out ARCH=arm64 HOSTCC="${HOSTCC:-cc}" CC="ccache clang" CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu-
make -j$(nproc --all) O=out ARCH=arm64 HOSTCC="${HOSTCC:-cc}" CC="ccache clang" CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu- dtbs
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
if [[ $1 == "gas" || $1 == "build" || $1 == "lineage" || $1 == "-l" ]]; then
compile
echo -e "Compressing to Anykernel.zip"
cd AnyKernel
zip -r9 "${KERNELNAME}.zip" * -x .git README.md *placeholder "${KERNELNAME}.zip"
echo -e "$blue    \nKernel Builded check Anykernel Folder...\n $nocol"
fi
