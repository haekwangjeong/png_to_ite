#
# Makefile for png_to_ite (Yocto / DQ1 aarch64 build)
#
# Usage (with Yocto SDK environment sourced):
#   source /path/to/sdk/environment-setup-aarch64-poky-linux
#   make
#   make install DESTDIR=/path/to/rootfs
#
# Usage (standalone cross-compile without Yocto SDK):
#   make CROSS_COMPILE=aarch64-linux-gnu-
#
# Usage (host build for testing):
#   make CROSS_COMPILE= CFLAGS=-O2
#
# Dependencies:
#   - libpng (static or dynamic)
#   - libz
#   - UCL library (built from source, see build_ucl.sh)
#

# -------------------------------------------------------
# Toolchain
# -------------------------------------------------------
ifndef WORKSPACE
  CROSS_COMPILE ?= aarch64-linux-gnu-
endif
CC  := $(CROSS_COMPILE)gcc
AR  := $(CROSS_COMPILE)ar
STRIP := $(CROSS_COMPILE)strip

# -------------------------------------------------------
# UCL library paths (set via env or override)
# -------------------------------------------------------
UCL_SRC_DIR  ?= /tmp/ucl-1.03
UCL_LIB      ?= /tmp/ucl_obj/libucl.a
UCL_INCLUDES := -I$(UCL_SRC_DIR)/include -I$(UCL_SRC_DIR)

# -------------------------------------------------------
# libpng / zlib paths
# -------------------------------------------------------
# On Yocto SDK these come from the sysroot automatically.
# For manual cross-compile, point to arm64 sysroot:
ifeq ($(CROSS_COMPILE),aarch64-linux-gnu-)
  PNG_LIB ?= /usr/lib/aarch64-linux-gnu/libpng.a
  Z_LIB   ?= /usr/lib/aarch64-linux-gnu/libz.a
else
  PNG_LIB ?= $(shell pkg-config --libs libpng 2>/dev/null || echo "-lpng")
  Z_LIB   ?= -lz
endif

# -------------------------------------------------------
# Flags
# -------------------------------------------------------
CFLAGS   ?= -O2 -Wall -Wextra
ALL_CFLAGS := $(CFLAGS) $(UCL_INCLUDES)

# -------------------------------------------------------
# Targets
# -------------------------------------------------------
BINDIR   := .
RESDIR   := Resource

.PHONY: all clean install strip_bins

all: $(BINDIR)/png_to_ite $(RESDIR)/itgconv $(RESDIR)/uclpack

# ---- png_to_ite (main binary) ----
$(BINDIR)/png_to_ite: png_to_ite.c
	$(CC) $(ALL_CFLAGS) -o $@ $< $(PNG_LIB) $(Z_LIB) -lm

# ---- itgconv (ITE ITG format converter, aarch64-native replacement) ----
$(RESDIR)/itgconv: itgconv_compat.c $(UCL_LIB) | $(RESDIR)
	$(CC) $(ALL_CFLAGS) -o $@ $< $(UCL_LIB) $(PNG_LIB) $(Z_LIB) -lm

# ---- uclpack (UCL NRV2E packer for ITE lossless format) ----
$(RESDIR)/uclpack: $(UCL_SRC_DIR)/examples/uclpack.c $(UCL_LIB) | $(RESDIR)
	$(CC) $(ALL_CFLAGS) \
	  -I$(UCL_SRC_DIR) -I$(UCL_SRC_DIR)/include -I$(UCL_SRC_DIR)/src \
	  -DWITH_TIMER=0 \
	  -o $@ \
	  <(sed 's/if (ucl_init() != UCL_E_OK)/if (0)/' $<) \
	  $(UCL_LIB) -lm

$(RESDIR):
	mkdir -p $(RESDIR)

# ---- UCL library (build from source if not present) ----
$(UCL_LIB): build_ucl.sh
	bash build_ucl.sh

# ---- Strip binaries ----
strip_bins:
	$(STRIP) $(BINDIR)/png_to_ite $(RESDIR)/itgconv $(RESDIR)/uclpack

# ---- Install ----
DESTDIR ?=
PREFIX  ?= /usr

install: all
	install -d $(DESTDIR)$(PREFIX)/bin
	install -d $(DESTDIR)$(PREFIX)/lib/png_to_ite/Resource
	install -m 755 $(BINDIR)/png_to_ite    $(DESTDIR)$(PREFIX)/bin/
	install -m 755 $(RESDIR)/itgconv       $(DESTDIR)$(PREFIX)/lib/png_to_ite/Resource/
	install -m 755 $(RESDIR)/uclpack       $(DESTDIR)$(PREFIX)/lib/png_to_ite/Resource/

clean:
	rm -f $(BINDIR)/png_to_ite $(RESDIR)/itgconv $(RESDIR)/uclpack
