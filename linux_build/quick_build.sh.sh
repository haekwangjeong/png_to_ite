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

# 의존성 확인
echo "Checking dependencies..."
DEPS_OK=1
for cmd in gcc wget make; do
    if ! command -v $cmd &> /dev/null; then
        echo "  Missing: $cmd"
        DEPS_OK=0
    fi
done

for lib in libpng zlib; do
    if ! pkg-config --exists $lib 2>/dev/null; then
        echo "  Missing: $lib-dev"
        DEPS_OK=0
    fi
done

if [ $DEPS_OK -eq 0 ]; then
    echo ""
    echo "Please install missing dependencies:"
    echo "  sudo apt update"
    echo "  sudo apt install build-essential wget curl libpng-dev zlib1g-dev"
    exit 1
fi

echo "  All dependencies found ✓"
echo ""

# 빌드 실행
chmod +x *.sh
./build_native.sh

echo ""
echo "✅ Build successful!"
echo ""
echo "Usage examples:"
echo "  ./png_to_ite image.png --target ite"
echo "  ./png_to_ite image.png --target ite_itg --rgb565"
echo ""
echo "For help:"
echo "  ./png_to_ite --help"