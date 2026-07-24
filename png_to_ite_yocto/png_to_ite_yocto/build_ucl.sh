#!/bin/bash
#
# build_ucl.sh - Build UCL library from source for the target platform
#
# Run this script BEFORE running make.
# The cross-compiler must be in PATH (either via Yocto SDK or manually set).
#
# Usage:
#   CROSS_COMPILE=aarch64-linux-gnu- bash build_ucl.sh
#   source /path/to/sdk/environment-setup-... && bash build_ucl.sh
#

set -e

UCL_VERSION="1.03"
UCL_TARBALL="ucl-${UCL_VERSION}.tar.gz"
UCL_DIR="/tmp/ucl-${UCL_VERSION}"
UCL_OBJ_DIR="/tmp/ucl_obj"
UCL_LIB="${UCL_OBJ_DIR}/libucl.a"

CROSS_COMPILE="${CROSS_COMPILE:-}"
CC="${CC:-${CROSS_COMPILE}gcc}"
AR="${AR:-${CROSS_COMPILE}ar}"
RANLIB="${RANLIB:-${CROSS_COMPILE}ranlib}"

echo "Building UCL ${UCL_VERSION} for target (CC=${CC})"

# Download if not present
if [ ! -d "${UCL_DIR}" ]; then
    if [ ! -f "/tmp/${UCL_TARBALL}" ]; then
        echo "Downloading UCL ${UCL_VERSION}..."
        wget -q -P /tmp "https://www.oberhumer.com/opensource/ucl/download/${UCL_TARBALL}"
    fi
    tar xzf "/tmp/${UCL_TARBALL}" -C /tmp
fi

# Build object files
mkdir -p "${UCL_OBJ_DIR}"
echo "Compiling UCL source files..."

UCL_SRCS=(
    alloc.c
    n2b_99.c n2b_d.c n2b_ds.c
    n2d_99.c n2d_d.c n2d_ds.c
    n2e_99.c n2e_d.c n2e_ds.c
    ucl_crc.c ucl_ptr.c ucl_str.c ucl_util.c
)

OBJS=()
for src in "${UCL_SRCS[@]}"; do
    obj="${UCL_OBJ_DIR}/${src%.c}.o"
    echo "  CC ${src}"
    "${CC}" -O2 \
        -I"${UCL_DIR}" \
        -I"${UCL_DIR}/include" \
        -I"${UCL_DIR}/src" \
        -c "${UCL_DIR}/src/${src}" \
        -o "${obj}"
    OBJS+=("${obj}")
done

# Build static library
echo "  AR ${UCL_LIB}"
"${AR}" rcs "${UCL_LIB}" "${OBJS[@]}"
"${RANLIB}" "${UCL_LIB}" 2>/dev/null || true

echo "UCL library built: ${UCL_LIB}"
file "${UCL_LIB}"
