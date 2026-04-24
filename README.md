# cps-test

A native CPS (clicks per second) tester.

## Current implementation

- `cps-test.c` — GTK3 UI, Linux only.
- `cps_core.c` — testable timing and click-counting logic.
- `test_cps_core.c` — unit tests for the measurement rules.

The core uses a fixed deadline for each run. Clicks received after the deadline
are not counted, even if the GTK timeout callback runs late.

## Prerequisites

On Debian/Ubuntu:

```sh
sudo apt install build-essential pkg-config libgtk-3-dev
```

On Fedora:

```sh
sudo dnf install gcc make pkgconf-pkg-config gtk3-devel
```

## Build and test

Run the tests:

```sh
make test
```

Build and run the GTK app:

```sh
make
./cps-test
```

## Planned: Zig + Capy rewrite

The goal is a cross-platform rewrite in [Zig](https://ziglang.org/) using
[Capy](https://github.com/capy-ui/capy) for native GUI on Linux and Windows
(macOS planned). Cross-compile to all targets from a single machine with
`zig build`.
