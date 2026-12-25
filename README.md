# clay-odin

pure odin rewrite of [clay](https://github.com/nicbarker/clay), a high-performance 2D UI layout library.

- drop-in API replacement for upstream `clay-odin` bindings
- zero C compiler, zero `.a` / `.lib` / `.o` archives, zero `core:c` imports
- works across linux (x86-64, arm64, arm32), macos, windows, android, webos, and `wasi_wasm32`
- full parity with `clay.h`: sizing (fit, grow, fixed, percent), text wrapping and measurement cache, floating elements, clipping, scrolling with drag momentum, borders, aspect ratio, transitions (`EaseOut`, enter/exit cloning), pointer hit-testing, and debug inspector view
- same fixed arena memory footprint (5.52 MiB default, zero heap allocations per frame)

## usage

copy the 8 library files (`types.odin`, `arena.odin`, `hash.odin`, `text.odin`, `layout.odin`, `transitions.odin`, `debug.odin`, `clay.odin`) and `LICENSE` into `vendor/clay/`, or add this repo as a git submodule at `vendor/clay/`.

```odin
import clay "vendor/clay"

measure_text :: proc "c" (text: clay.StringSlice, config: ^clay.TextElementConfig, _: rawptr) -> clay.Dimensions {
	return {width = f32(text.length) * f32(config.fontSize) * 0.5, height = f32(config.fontSize)}
}

main :: proc() {
	mem := make([]u8, clay.MinMemorySize())
	defer delete(mem)

	arena := clay.CreateArenaWithCapacityAndMemory(uint(len(mem)), raw_data(mem))
	clay.Initialize(arena, {1280, 720}, {})
	clay.SetMeasureTextFunction(measure_text, nil)

	clay.BeginLayout()
	if clay.UI(clay.ID("Outer"))({
		layout = {sizing = {clay.SizingGrow({}), clay.SizingGrow({})}, padding = clay.PaddingAll(16)},
		backgroundColor = {24, 24, 28, 255},
	}) {
		clay.Text("hello clay-odin", {fontSize = 18, textColor = {255, 255, 255, 255}})
	}
	commands := clay.EndLayout(0)
	_ = commands
}
```

## benchmarks

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./bench/benchmarks-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="./bench/benchmarks-light.svg" />
  <img alt="clay-odin benchmarks vs C clay.h (-O3)" src="./bench/benchmarks-dark.svg" />
</picture>

> odin `-o:speed` vs C `clay.h` (`-O3` static archive): exact render command parity verified by `just diff-test` across linux x86-64 and LG B9 webOS TV (ARM32 Cortex-A9 softfp + NEON).

## development

```sh
just check       # type-check and vet all packages
just test        # run pure odin unit tests
just diff-test   # run differential tests against C clay.h
just test-all    # run unit + differential tests
just bench 2000  # benchmark odin clay vs C clay.h (-O3)
just fmt         # format all odin files
```

## license

zlib/libpng (see [LICENSE](LICENSE)).
