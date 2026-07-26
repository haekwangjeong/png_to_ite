#!/bin/bash
#
# build.sh - 간단한 빌드 스크립트
#

set -e

echo "=== Building PNG to ITE Converter ==="

# 의존성 설치 확인
if ! command -v gcc &> /dev/null; then
    echo "ERROR: gcc not found"
    echo "Install: sudo apt install build-essential"
    exit 1
fi

if ! command -v pkg-config &> /dev/null; then
    echo "WARNING: pkg-config not found, trying direct include paths"
fi

# libpng 확인
if ! pkg-config --exists libpng 2>/dev/null && [ ! -f /usr/include/png.h ]; then
    echo "ERROR: libpng not found"
    echo "Install: sudo apt install libpng-dev"
    exit 1
fi

# 빌드
echo "Building png_to_ite..."
gcc -O2 -Wall $(pkg-config --cflags libpng 2>/dev/null) -o png_to_ite png_to_ite.c $(pkg-config --libs libpng 2>/dev/null) -lm

echo "Building itgconv (UCL)..."
# UCL 다운로드 및 빌드
if [ ! -d "ucl-1.03" ]; then
    echo "Downloading UCL..."
    wget -O ucl-1.03.tar.gz https://www.oberhumer.com/opensource/ucl/download/ucl-1.03.tar.gz 2>/dev/null || \
    curl -L -o ucl-1.03.tar.gz https://www.oberhumer.com/opensource/ucl/download/ucl-1.03.tar.gz
    tar -xzf ucl-1.03.tar.gz
fi

cd ucl-1.03
./configure --disable-shared --enable-static
make libucl.a
cd ..

gcc -O2 -Wall -Iucl-1.03/include $(pkg-config --cflags libpng 2>/dev/null) -o itgconv itgconv_compat.c ucl-1.03/libucl.a $(pkg-config --libs libpng 2>/dev/null) -lm

echo ""
echo "Build complete!"
echo "  ./png_to_ite - PNG to ITE converter"
echo "  ./itgconv - ITG image converter"