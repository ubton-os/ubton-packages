VERSION ?= 1.0.0
DIST ?= dist

.PHONY: all build local lint clean

all: build

build:
	scripts/build-debs.sh --output $(DIST) --version $(VERSION)

local:
	scripts/build-debs.sh --output $(DIST) --version $(VERSION) --no-components

lint:
	shellcheck scripts/*.sh
	shellcheck packages/*/debian/preinst packages/*/debian/postinst packages/*/debian/postrm 2>/dev/null || true
	shellcheck packages/ubton-tweaks/files/usr/lib/ubton/selftest \
	           packages/ubton-tweaks/files/usr/lib/ubton/postinstall

clean:
	rm -rf $(DIST)
