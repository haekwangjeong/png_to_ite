#!/bin/bash
#
# build_native.sh - 원본 build_yocto.sh를 Linux용으로 래핑
#
# 원본 파일을 수정하지 않고 환경 변수만 설정하여 빌드합니다.
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

# 환경 설정 로드
echo "Loading environment..."
if [ -f "./setup_env.sh" ]; then
    source ./setup_env.sh
else
    echo "ERROR: setup_env.sh not found"
    exit 1
fi

echo "=== Building for Native Linux (원본 파일 수정 없음) ==="

# UCL 다운로드 및 빌드 (build_ucl.sh가 없으면 여기서 처리)
echo ""
echo "=== Step 1: Build UCL library ==="

if [ -f "./build_ucl.sh" ]; then
    # build_ucl.sh가 있으면 사용
    echo "Using build_ucl.sh..."
    chmod +x ./build_ucl.sh
    ./build_ucl.sh
else
    # build_ucl.sh가 없으면 직접 빌드
    echo "build_ucl.sh not found, building UCL directly..."
    
    UCL_VERSION="1.03"
    UCL_TAR="ucl-${UCL_VERSION}.tar.gz"
    UCL_URL="https://www.oberhumer.com/opensource/ucl/download/${UCL_TAR}"
    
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
    echo "Building UCL..."
    ./configure --disable-shared --enable-static
    make clean
    make libucl.a
    
    # Resource 디렉토리로 복사
    cd ..
    mkdir -p Resource/lib Resource/include
    cp "ucl-${UCL_VERSION}/libucl.a" Resource/lib/
    cp -r "ucl-${UCL_VERSION}/include/ucl" Resource/include/ 2>/dev/null || true
    echo "UCL library built and copied to Resource/"
fi

# png_to_ite 빌드
echo ""
echo "=== Step 2: Build png_to_ite ==="

PNG_CFLAGS=""
PNG_LIBS=""

# pkg-config 사용
if command -v pkg-config &>/dev/null && pkg-config --exists libpng 2>/dev/null; then
    PNG_CFLAGS=$(pkg-config --cflags libpng)
    PNG_LIBS=$(pkg-config --libs libpng)
else
    PNG_CFLAGS=""
    PNG_LIBS="-lpng -lz"
fi

echo "Compiling png_to_ite..."
gcc -O2 -Wall ${PNG_CFLAGS} -o png_to_ite png_to_ite.c ${PNG_LIBS} -lm

if [ $? -eq 0 ]; then
    echo "png_to_ite built successfully"
else
    echo "ERROR: png_to_ite build failed"
    exit 1
fi

# itgconv_compat 빌드
echo ""
echo "=== Step 3: Build itgconv (compat) ==="

UCL_LIB=""
if [ -f "Resource/lib/libucl.a" ]; then
    UCL_LIB="Resource/lib/libucl.a"
elif [ -f "ucl-1.03/libucl.a" ]; then
    UCL_LIB="ucl-1.03/libucl.a"
fi

if [ -z "$UCL_LIB" ]; then
    echo "WARNING: UCL library not found, trying to build..."
    if [ -d "ucl-1.03" ]; then
        cd ucl-1.03
        make libucl.a
        cd ..
        UCL_LIB="ucl-1.03/libucl.a"
    fi
fi

if [ -n "$UCL_LIB" ] && [ -f "$UCL_LIB" ]; then
    echo "Compiling itgconv with UCL..."
    gcc -O2 -Wall ${PNG_CFLAGS} -Iucl-1.03/include -o itgconv itgconv_compat.c ${UCL_LIB} ${PNG_LIBS} -lm
    
    if [ $? -eq 0 ]; then
        echo "itgconv built successfully"
        # Resource 디렉토리로 복사
        mkdir -p Resource
        cp itgconv Resource/
    else
        echo "WARNING: itgconv build failed (UCL compatibility issue)"
        echo "         itgconv will not be available"
    fi
else
    echo "WARNING: UCL library not found, itgconv will not be built"
fi

# build_yocto.sh 실행 (있는 경우)
if [ -f "./build_yocto.sh" ]; then
    echo ""
    echo "=== Step 4: Run build_yocto.sh (original) ==="
    echo "Note: This may fail if it expects Yocto environment"
    echo "      png_to_ite and itgconv are already built above"
    
    export CROSS_COMPILE=""
    export CC="gcc"
    
    # build_yocto.sh 실행 시도 (실패해도 계속)
    ./build_yocto.sh || echo "build_yocto.sh failed (expected on non-Yocto system)"
fi

echo ""
echo "=== Build complete ==="
echo ""
echo "Binaries:"
ls -lh png_to_ite itgconv Resource/itgconv 2>/dev/null || echo "  (binaries may be in current directory)"
echo ""
echo "Usage:"
echo "  ./png_to_ite image.png --target ite"
echo "  ./png_to_ite image.png --target ite_itg --rgb565"