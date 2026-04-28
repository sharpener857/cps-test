# cps-tester

High-precision CPS (clicks per second) tester — handles 1000+ CPS accurately.
Written in [Zig](https://ziglang.org/) with [Capy](https://github.com/capy-ui/capy) for native cross-platform GUI.

## Download

Grab a pre-built binary from [Releases](https://github.com/sharpener857/cps-tester/releases/latest):

| Platform | File |
|----------|------|
| Linux (x86_64) | `cps-tester` |
| Windows (x86_64) | `cps-tester.exe` ⚠️ |

> **Windows note:** The exe compiles and launches but renders a blank window — Capy's Win32 drawing backend is pre-alpha. Linux is fully functional.

## How it works

1. Click anywhere in the click zone to start a 10-second countdown
2. Click as fast as you can
3. See your final CPS and how it compares to your session best
4. Click **RESET** (or anywhere in the zone after the test ends) to go again

## Features

- Mousedown detection — registers on press, not release, for maximum accuracy
- Atomic click counter — no clicks lost under extreme load
- Nanosecond-precision timing via `std.time.Timer`
- 60 fps tick loop for live CPS readout during the test
- Dark theme, single-canvas UI (no toolkit theming surprises)
- Session best tracking

## Build from source

Requires [Zig 0.14.x](https://ziglang.org/download/) and GTK4 dev libraries on Linux.

```sh
zig build -Doptimize=ReleaseSafe                                              # Linux
zig build -Dtarget=x86_64-windows-gnu -Doptimize=ReleaseSafe                 # Windows cross-compile
```

The Capy dependency is fetched automatically via `build.zig.zon`.
