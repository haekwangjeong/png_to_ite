#!/bin/bash
#
# build_yocto.sh - One-step build for png_to_ite on DQ1 Yocto (aarch64)
#
# Prerequisites:
#   - aarch64-linux-gnu-gcc  (apt install gcc-aarch64-linux-gnu)
#   - libpng-dev:arm64, zlib1g-dev:arm64  (or via Yocto SDK sysroot)
#   - Internet access (to download UCL source)
#
# Usage:
#   bash build_yocto.sh
#
# Output:
#   ./png_to_ite               (aarch64 ELF, main binary)
#   ./Resource/itgconv         (aarch64 ELF, ITG format converter)
#   ./Resource/uclpack         (aarch64 ELF, UCL packer for ITE format)
#

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

CROSS_COMPILE="${CROSS_COMPILE:-aarch64-linux-gnu-}"
CC="${CROSS_COMPILE}gcc"
STRIP="${CROSS_COMPILE}strip"

UCL_DIR="/tmp/ucl-1.03"
UCL_LIB="/tmp/ucl_obj/libucl.a"
UCL_INCLUDES="-I${UCL_DIR}/include -I${UCL_DIR}"

# Detect libpng/zlib (prefer static libs for portability)
if [ -f "/usr/lib/aarch64-linux-gnu/libpng.a" ]; then
    PNG_LINK="/usr/lib/aarch64-linux-gnu/libpng.a"
    Z_LINK="/usr/lib/aarch64-linux-gnu/libz.a"
elif [ -n "${SDKTARGETSYSROOT}" ]; then
    PNG_LINK="${SDKTARGETSYSROOT}/usr/lib/libpng.a"
    Z_LINK="${SDKTARGETSYSROOT}/usr/lib/libz.a"
else
    PNG_LINK="-lpng"
    Z_LINK="-lz"
fi

CFLAGS="-O2 -Wall"

echo "=== Step 1: Build UCL library ==="
CROSS_COMPILE="${CROSS_COMPILE}" bash build_ucl.sh

echo ""
echo "=== Step 2: Build png_to_ite ==="
${CC} ${CFLAGS} -o png_to_ite png_to_ite.c ${PNG_LINK} ${Z_LINK} -lm
echo "  Built: png_to_ite"
file png_to_ite

echo ""
echo "=== Step 3: Build Resource/itgconv ==="
mkdir -p Resource
${CC} ${CFLAGS} ${UCL_INCLUDES} \
    -o Resource/itgconv \
    itgconv_compat.c \
    ${UCL_LIB} ${PNG_LINK} ${Z_LINK} -lm
echo "  Built: Resource/itgconv"
file Resource/itgconv

echo ""
echo "=== Step 4: Build Resource/uclpack ==="
UCLPACK_SRC="$(mktemp /tmp/uclpack_XXXXXX.c)"
sed 's/if (ucl_init() != UCL_E_OK)/if (0)/' "${UCL_DIR}/examples/uclpack.c" > "${UCLPACK_SRC}"
${CC} ${CFLAGS} \
    -I"${UCL_DIR}" -I"${UCL_DIR}/include" -I"${UCL_DIR}/src" \
    -DWITH_TIMER=0 \
    -o Resource/uclpack \
    "${UCLPACK_SRC}" \
    ${UCL_LIB} -lm
rm -f "${UCLPACK_SRC}"
echo "  Built: Resource/uclpack"
file Resource/uclpack

echo ""
echo "=== Step 5: Strip binaries ==="
${STRIP} png_to_ite Resource/itgconv Resource/uclpack
ls -lh png_to_ite Resource/itgconv Resource/uclpack

echo ""
echo "=== Build complete ==="
echo ""
echo "Deploy to DQ1 device:"
echo "  scp png_to_ite root@<device>:/usr/bin/"
echo "  scp -r Resource root@<device>:/usr/bin/"
echo ""
echo "Run on device:"
echo "  /usr/bin/png_to_ite <input.png> [--target ite_itg] [--out output.dat]"
