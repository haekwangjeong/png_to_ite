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
unset SDKTARGETSYSROOT
unset OECORE_TARGET_ARCH
unset OECORE_TARGET_OS
unset OECORE_TARGET_SYSROOT
unset OECORE_DISTRO_VERSION
unset OECORE_SDK_VERSION

# libpng/zlib 경로 설정
if [ -f "/usr/lib/x86_64-linux-gnu/libpng.a" ]; then
    export PNG_LIB="/usr/lib/x86_64-linux-gnu/libpng.a"
    export Z_LIB="/usr/lib/x86_64-linux-gnu/libz.a"
elif [ -f "/usr/lib/aarch64-linux-gnu/libpng.a" ]; then
    export PNG_LIB="/usr/lib/aarch64-linux-gnu/libpng.a"
    export Z_LIB="/usr/lib/aarch64-linux-gnu/libz.a"
elif [ -f "/usr/lib/libpng.a" ]; then
    export PNG_LIB="/usr/lib/libpng.a"
    export Z_LIB="/usr/lib/libz.a"
else
    export PNG_LIB="-lpng"
    export Z_LIB="-lz"
fi

echo "PNG_LIB: $PNG_LIB"
echo "Z_LIB: $Z_LIB"

# build_ucl.sh에서 사용할 환경 변수 내보내기
export -p