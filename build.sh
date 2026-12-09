#!/bin/bash
set -e

# Core Config
KERNELNAME="StrombreakerX"
VARIANT="Stable"
DEVICE="RMX2195"
DEFCONFIG="RMX2195_defconfig"
FILES="Image.gz"
KSU_VER="SukiSU-Nova v3.0.0"

# Telegram
CHATID="${TG_CHAT_ID:-}"
BOT_MSG="https://api.telegram.org/bot${TG_TOKEN:-}/sendMessage"
BOT_DOC="https://api.telegram.org/bot${TG_TOKEN:-}/sendDocument"

# Build behavior (incremental by default; pass -c/--clean or INCREMENTAL=0 for clean build)
INCREMENTAL="${INCREMENTAL:-1}"
DIFF=0

for arg in "$@"; do
    case "$arg" in
        -c|--clean) INCREMENTAL=0 ;;
    esac
done

# Functions
msg() { echo -e "[*] $1"; }
status() { echo -e "[⏳] $1"; }
tg() {
    [ -n "$CHATID" ] && [ -n "${TG_TOKEN:-}" ] || return 0
    curl -s -X POST "$BOT_MSG" -d chat_id="$CHATID" -d parse_mode=html -d text="$1" >/dev/null 2>&1 || true
}
tg_file() {
    [ -n "$CHATID" ] && [ -n "${TG_TOKEN:-}" ] || return 0
    local resp
    resp=$(curl -sS -F document=@"$1" "$BOT_DOC" -F chat_id="$CHATID" -F caption="$2" 2>&1) || {
        msg "Telegram upload failed: $resp"
        return 1
    }
    if ! echo "$resp" | grep -q '"ok":true'; then
        msg "Telegram upload failed: $resp"
        return 1
    fi
    msg "Uploaded to Telegram successfully."
}

clone() {
    if [ ! -x "$PWD/clang/bin/clang" ]; then
        status "Cloning Clang..."
        rm -rf "$PWD/clang"
        git clone --depth=1 --single-branch --no-tags \
            https://github.com/techyminati/android_prebuilts_clang_host_linux-x86_clang-6443078 clang \
            || { msg "Failed to clone Clang"; exit 1; }
    else
        msg "Using cached Clang toolchain."
    fi

    export PATH="$PWD/clang/bin:$PATH"

    if ! command -v clang &> /dev/null; then
        msg "Clang not found in PATH"
        exit 1
    fi
}

setup() {
    export KBUILD_BUILD_USER="mnrdnn"
    PROCS=$(nproc --all)
    KERVER=$(make kernelversion 2>/dev/null || echo "unknown")

    local CC_BIN="clang"
    if command -v ccache &> /dev/null; then
        export USE_CCACHE=1
        export CCACHE_EXEC
        CCACHE_EXEC=$(command -v ccache)
        CC_BIN="ccache clang"
        msg "ccache enabled ($CCACHE_EXEC)"
    fi

    MAKE_CMD=(
        ARCH=arm64
        CC="$CC_BIN"
        LD=ld.lld
        AR=llvm-ar
        NM=llvm-nm
        STRIP=llvm-strip
        OBJCOPY=llvm-objcopy
        CLANG_TRIPLE=aarch64-linux-gnu-
        CROSS_COMPILE=aarch64-linux-gnu-
        CROSS_COMPILE_ARM32=arm-linux-gnueabi-
    )
}

build() {
    if [ "$INCREMENTAL" = "0" ]; then
        [ -f .config ] && make mrproper >/dev/null 2>&1 || true
        rm -rf out 2>/dev/null || true
    fi

    mkdir -p out

    if [ ! -f out/.config ] || [ "$INCREMENTAL" = "0" ]; then
        status "Configuring ($DEFCONFIG)..."
        if ! make -j"$PROCS" O=out "${MAKE_CMD[@]}" "$DEFCONFIG" </dev/null >/dev/null 2>&1; then
            msg "Failed to configure kernel"
            exit 1
        fi
        make -j"$PROCS" O=out "${MAKE_CMD[@]}" olddefconfig </dev/null >/dev/null 2>&1 || true
    else
        msg "Incremental build: reusing existing out/.config"
    fi

    # KernelSU is built in-tree from drivers/kernelsu
    if ! grep -q "^CONFIG_KSU=y" out/.config; then
        msg "KernelSU is not enabled in $DEFCONFIG"
        exit 1
    fi
    msg "KernelSU: $KSU_VER enabled"
    
    # Get clang version safely
    CLANG_VER=$(clang --version 2>/dev/null | head -n1 | cut -d'(' -f1 || echo "clang")
    
    tg "🔨 <b>Building $KERNELNAME $VARIANT</b>%0A📱 $DEVICE%0A🔧 $CLANG_VER%0A📦 $KERVER%0A🧩 $KSU_VER"
    
    START=$(date +%s)
    status "Compiling with $PROCS threads..."

    if ! make -j"$PROCS" O=out "${MAKE_CMD[@]}" "$FILES" </dev/null; then
        END=$(date +%s)
        DIFF=$((END-START))
        msg "Build failed!"
        tg "❌ <b>Build Failed</b>%0A⏱️ $((DIFF/60))m $((DIFF%60))s"
        exit 1
    fi

    END=$(date +%s)
    DIFF=$((END-START))

    if [ -f "out/arch/arm64/boot/$FILES" ]; then
        SIZE=$(du -h "out/arch/arm64/boot/$FILES" | cut -f1)
        msg "Success! $((DIFF/60))m $((DIFF%60))s | $SIZE"
        tg "✅ <b>Build Success</b>%0A⏱️ $((DIFF/60))m $((DIFF%60))s%0A📦 $SIZE%0A🧩 $KSU_VER"
        upload
    else
        msg "Build failed - output file not found!"
        tg "❌ <b>Build Failed</b>%0A⏱️ $((DIFF/60))m $((DIFF%60))s%0A❌ Output file missing"
        exit 1
    fi
}

upload() {
    ZIP="$KERNELNAME-$VARIANT-$(date +%Y%m%d-%H%M).zip"
    AK="https://github.com/UdyneO2/Anykernel"
    AK_B="RMX2195"
    AKN="RMX2195-AnyKernel"

    rm -rf "$AKN" 2>/dev/null || true
    if ! git clone --depth=1 --single-branch --no-tags "$AK" -b "$AK_B" "$AKN"; then
        msg "Failed to clone AnyKernel"
        exit 1
    fi

    rm -rf "$AKN/.git" "$AKN/.github" 2>/dev/null || true

    if [[ -f "out/arch/arm64/boot/$FILES" ]]; then
        cp "out/arch/arm64/boot/$FILES" "$AKN/$FILES"
        msg "$FILES found and copied"
    else
        msg "$FILES not found"
        exit 1
    fi
    
    cd "$AKN" || exit 1
    
    # Create zip
    if ! zip -r9 "/tmp/$ZIP" * 2>/dev/null; then
        msg "Failed to create zip"
        exit 1
    fi
    
    # Upload with caption
    tg_file "/tmp/$ZIP" "✅ <b>$KERNELNAME $VARIANT</b>%0A📱 $DEVICE%0A⏱️ $((DIFF/60))m $((DIFF%60))s%0A🧩 $KSU_VER"
    
    msg "Done!"
    rm -f "/tmp/$ZIP" 2>/dev/null || true
    rm -rf "$AKN" 2>/dev/null || true
}

# Main execution
main() {
    if [ -z "$CHATID" ] || [ -z "${TG_TOKEN:-}" ]; then
        msg "Warning: TG_CHAT_ID or TG_TOKEN not set. Telegram notifications disabled."
    fi

    clone
    setup
    build
}

# Run main function
main
