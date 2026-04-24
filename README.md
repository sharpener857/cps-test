# cps-test

A CPS (clicks per second) tester experiment.

## Zig implementation

This branch starts the Zig rewrite with the measurement code first:

- `src/core.zig` contains the timing and click-counting state machine.
- `src/main.zig` is a small terminal runner for manually exercising the core.
- `build.zig` wires the executable and unit tests.

The core uses a fixed deadline for each run. Inputs received after the deadline
are rejected, and final CPS is calculated from accepted inputs divided by the
configured duration.

### Test

```sh
zig test src/core.zig
```

### Run

```sh
zig build run
```

The terminal runner counts Enter presses. It is useful for validating the
measurement behavior, but it is not a replacement for a real mouse GUI.

## GUI plan

The original plan mentioned [Capy](https://github.com/capy-ui/capy). Capy
currently targets Zig 0.14.1 and its README says it is not ready for production
because breaking changes are still happening. The GUI should be added after the
measurement core is stable and the UI dependency is pinned.

Until then, avoid claiming this accurately handles high CPS without a repeatable
test harness that proves it.
