#!/bin/bash
#
# build_ucl.sh - UCL 라이브러리 빌드 (원본)
#

set -e

UCL_VERSION="1.03"
UCL_TAR="ucl-${UCL_VERSION}.tar.gz"
UCL_URL="https://www.oberhumer.com/opensource/ucl/download/${UCL_TAR}"

echo "Building UCL v${UCL_VERSION}..."

if [ ! -d "ucl-${UCL_VERSION}" ]; then
    echo "Downloading UCL..."
    if [ -f "/tmp/${UCL_TAR}" ]; then
        cp "/tmp/${UCL_TAR}" .
    else
        wget -O "${UCL_TAR}" "${UCL_URL}" 2>/dev/null || curl -L -o "${UCL_TAR}" "${UCL_URL}"
    fi
    tar -xzf "${UCL_TAR}"
fi

cd "ucl-${UCL_VERSION}"

echo "Configuring UCL..."
./configure --disable-shared --enable-static

echo "Building UCL..."
make clean
make libucl.a

echo "UCL built successfully."
cd ..

# Resource 디렉토리에 복사
mkdir -p Resource/lib Resource/include
cp "ucl-${UCL_VERSION}/libucl.a" Resource/lib/
cp -r "ucl-${UCL_VERSION}/include/ucl" Resource/include/ 2>/dev/null || true

echo "UCL installed to Resource/"