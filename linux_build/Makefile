# Makefile - 원본 파일을 수정하지 않고 빌드

.PHONY: all clean distclean help

all:
	@./build_native.sh

clean:
	rm -f png_to_ite
	rm -f Resource/itgconv Resource/uclpack
	rm -rf /tmp/ucl-*
	rm -rf /tmp/ucl_obj

distclean: clean
	@echo "Cleaned all"

help:
	@echo "Available targets:"
	@echo "  all        - Build everything"
	@echo "  clean      - Remove built files"
	@echo "  distclean  - Remove all (including UCL)"
	@echo "  help       - Show this help"

install:
	@echo "Installing to /usr/local/bin..."
	sudo cp png_to_ite /usr/local/bin/
	sudo cp -r Resource /usr/local/bin/
	@echo "Done!"

uninstall:
	@echo "Removing from /usr/local/bin..."
	sudo rm -f /usr/local/bin/png_to_ite
	sudo rm -rf /usr/local/bin/Resource
	@echo "Done!"