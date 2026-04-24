CC ?= cc
CFLAGS ?= -std=c11 -Wall -Wextra -Wpedantic -O2
GTK_CFLAGS := $(shell pkg-config --cflags gtk+-3.0 2>/dev/null)
GTK_LIBS := $(shell pkg-config --libs gtk+-3.0 2>/dev/null)

.PHONY: all test check clean

all: cps-test

cps-test: cps-test.c cps_core.c cps_core.h
	@if ! command -v pkg-config >/dev/null 2>&1; then \
		echo "pkg-config is required to build the GTK app"; exit 1; \
	fi
	@if ! pkg-config --exists gtk+-3.0; then \
		echo "GTK3 development files are required to build the app"; exit 1; \
	fi
	$(CC) $(CFLAGS) $(GTK_CFLAGS) cps-test.c cps_core.c -o $@ $(GTK_LIBS)

test_cps_core: test_cps_core.c cps_core.c cps_core.h
	$(CC) $(CFLAGS) test_cps_core.c cps_core.c -o $@

test: test_cps_core
	./test_cps_core

check: test

clean:
	rm -f cps-test test_cps_core
