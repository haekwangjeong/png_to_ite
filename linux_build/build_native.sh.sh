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
source ./setup_env.sh

echo "=== Building for Native Linux (원본 파일 수정 없음) ==="

# build_ucl.sh 실행 (수정되지 않은 원본)
echo ""
echo "=== Step 1: Build UCL library ==="
bash build_ucl.sh

# build_yocto.sh를 래핑하여 실행
echo ""
echo "=== Step 2: Build png_to_ite (via build_yocto.sh) ==="

# build_yocto.sh에서 사용할 환경 변수 설정
export CROSS_COMPILE=""  # 크로스 컴파일러 사용 안함
export CC="gcc"

# build_yocto.sh를 수정하지 않고 실행
bash build_yocto.sh

echo ""
echo "=== Build complete ==="
echo "Binaries:"
ls -lh png_to_ite Resource/itgconv Resource/uclpack 2>/dev/null || echo "  (binaries may be in current directory)"