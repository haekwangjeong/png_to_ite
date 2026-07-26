#!/bin/bash
#
# setup_env.sh - Linux 빌드 환경 설정 (원본 파일 수정 없음)
#
# 이 스크립트는 원본 파일을 수정하지 않고 Linux에서 빌드할 수 있도록
# 환경 변수를 설정합니다.
#

# Native Linux용 환경 변수 설정
export CC="${CC:-gcc}"
export CROSS_COMPILE=""
export AR="${AR:-ar}"
export RANLIB="${RANLIB:-ranlib}"

# 디버그 정보
echo "=== Build Environment ==="
echo "CC: $CC"
echo "CROSS_COMPILE: $CROSS_COMPILE"
echo "AR: $AR"
echo "RANLIB: $RANLIB"
echo "========================"

# Yocto SDK 환경 변수 제거 (원본 파일 영향 방지)
unset SDKTARGETSYSROOT 2>/dev/null
unset OECORE_TARGET_ARCH 2>/dev/null
unset OECORE_TARGET_OS 2>/dev/null
unset OECORE_TARGET_SYSROOT 2>/dev/null
unset OECORE_DISTRO_VERSION 2>/dev/null
unset OECORE_SDK_VERSION 2>/dev/null

# UCL 다운로드 및 빌드 함수 (build_ucl.sh에서 사용)
download_ucl() {
    UCL_VERSION="1.03"
    UCL_TAR="ucl-${UCL_VERSION}.tar.gz"
    UCL_URL="https://www.oberhumer.com/opensource/ucl/download/${UCL_TAR}"
    
    if [ ! -d "ucl-${UCL_VERSION}" ]; then
        echo "Downloading UCL..."
        if [ -f "/tmp/${UCL_TAR}" ]; then
            cp "/tmp/${UCL_TAR}" .
        else
            wget -O "${UCL_TAR}" "${UCL_URL}" || curl -L -o "${UCL_TAR}" "${UCL_URL}"
        fi
        tar -xzf "${UCL_TAR}"
    fi
}

# libpng/zlib 경로 설정
PNG_FOUND=0
Z_FOUND=0

# pkg-config로 찾기
if command -v pkg-config &>/dev/null; then
    if pkg-config --exists libpng 2>/dev/null; then
        export PNG_CFLAGS=$(pkg-config --cflags libpng)
        export PNG_LIBS=$(pkg-config --libs libpng)
        PNG_FOUND=1
        echo "Found libpng via pkg-config"
    fi
    if pkg-config --exists zlib 2>/dev/null; then
        export Z_LIBS=$(pkg-config --libs zlib)
        Z_FOUND=1
        echo "Found zlib via pkg-config"
    fi
fi

# 직접 경로 찾기
if [ $PNG_FOUND -eq 0 ]; then
    for path in \
        "/usr/lib/x86_64-linux-gnu/libpng.a" \
        "/usr/lib/aarch64-linux-gnu/libpng.a" \
        "/usr/lib/libpng.a" \
        "/usr/lib64/libpng.a" \
        "/usr/local/lib/libpng.a"; do
        if [ -f "$path" ]; then
            export PNG_LIB="$path"
            PNG_FOUND=1
            echo "Found libpng: $path"
            break
        fi
    done
    if [ $PNG_FOUND -eq 0 ]; then
        export PNG_LIB="-lpng"
        echo "Using -lpng (may need libpng-dev installed)"
    fi
fi

if [ $Z_FOUND -eq 0 ]; then
    for path in \
        "/usr/lib/x86_64-linux-gnu/libz.a" \
        "/usr/lib/aarch64-linux-gnu/libz.a" \
        "/usr/lib/libz.a" \
        "/usr/lib64/libz.a" \
        "/usr/local/lib/libz.a"; do
        if [ -f "$path" ]; then
            export Z_LIB="$path"
            Z_FOUND=1
            echo "Found zlib: $path"
            break
        fi
    done
    if [ $Z_FOUND -eq 0 ]; then
        export Z_LIB="-lz"
        echo "Using -lz (may need zlib1g-dev installed)"
    fi
fi

echo "PNG_LIB: ${PNG_LIB:-$PNG_LIBS}"
echo "Z_LIB: ${Z_LIB:-$Z_LIBS}"

export -p 2>/dev/null