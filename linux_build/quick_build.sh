#!/bin/bash
#
# quick_build.sh - 원클릭 빌드 스크립트
#
# 모든 파일을 수정하지 않고 한 번에 빌드합니다.
#

set -e

echo "PNG to ITE Converter - Quick Build"
echo "==================================="
echo ""

# 스크립트 디렉토리로 이동
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

# 의존성 확인
echo "Checking dependencies..."
DEPS_OK=1

for cmd in gcc wget make; do
    if ! command -v $cmd &> /dev/null; then
        echo "  Missing: $cmd"
        DEPS_OK=0
    fi
done

# curl도 확인 (wget 대체)
if ! command -v wget &> /dev/null && ! command -v curl &> /dev/null; then
    echo "  Missing: wget or curl (required for downloading)"
    DEPS_OK=0
fi

# libpng 확인
if command -v pkg-config &> /dev/null; then
    if ! pkg-config --exists libpng 2>/dev/null; then
        echo "  Missing: libpng-dev (pkg-config check failed)"
        DEPS_OK=0
    fi
else
    # pkg-config가 없으면 헤더 파일 확인
    if [ ! -f "/usr/include/png.h" ] && [ ! -f "/usr/local/include/png.h" ]; then
        echo "  Missing: libpng-dev (header not found)"
        DEPS_OK=0
    fi
fi

# zlib 확인
if [ ! -f "/usr/include/zlib.h" ] && [ ! -f "/usr/local/include/zlib.h" ]; then
    if command -v pkg-config &>/dev/null && pkg-config --exists zlib 2>/dev/null; then
        : # zlib found via pkg-config
    else
        echo "  Missing: zlib1g-dev"
        DEPS_OK=0
    fi
fi

if [ $DEPS_OK -eq 0 ]; then
    echo ""
    echo "Please install missing dependencies:"
    echo "  sudo apt update"
    echo "  sudo apt install build-essential wget curl libpng-dev zlib1g-dev"
    echo ""
    echo "For Fedora/RHEL:"
    echo "  sudo dnf install gcc make wget curl libpng-devel zlib-devel"
    echo ""
    echo "For Arch Linux:"
    echo "  sudo pacman -S gcc make wget curl libpng zlib"
    exit 1
fi

echo "  All dependencies found ✓"
echo ""

# 실행 권한 설정
echo "Setting execute permissions..."
chmod +x *.sh 2>/dev/null || true
chmod +x build_native.sh setup_env.sh 2>/dev/null || true

# 빌드 실행
echo "Running build..."
./build_native.sh

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ Build successful!"
    echo ""
    echo "Usage examples:"
    echo "  ./png_to_ite image.png --target ite"
    echo "  ./png_to_ite image.png --target ite_itg --rgb565"
    echo ""
    echo "For help:"
    echo "  ./png_to_ite --help"
else
    echo ""
    echo "❌ Build failed!"
    echo "Please check the error messages above."
    exit 1
fi