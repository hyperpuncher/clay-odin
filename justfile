set shell := ["bash", "-euo", "pipefail", "-c"]
set script-interpreter := ["bash", "-euo", "pipefail"]
set default-list

clay_h := env("CLAY_H", home_directory() / "docs/clay/clay.h")
vet_flags := "-vet -vet-cast -vet-style -vet-semicolon -vet-tabs"

# format all odin source files
[group('dev')]
fmt:
	odinfmt -w .

# type-check and vet all packages
[group('dev')]
check:
	odin check . -no-entry-point {{vet_flags}} -vet-packages:clay
	odin check diff_test -no-entry-point {{vet_flags}} -vet-packages:diff_test,clay
	odin check bench {{vet_flags}} -vet-packages:bench,clay

# run pure odin unit tests
[group('test')]
test: _dirs
	odin test . {{vet_flags}} -vet-packages:clay -out:build/clay_test -define:ODIN_TEST_THREADS=1 -define:ODIN_TEST_FANCY=false -define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true

# run differential tests comparing odin clay against C clay.h
[group('test')]
diff-test: _build-c-ref
	odin test diff_test {{vet_flags}} -vet-packages:diff_test,clay -out:build/diff_test -define:ODIN_TEST_THREADS=1 -define:ODIN_TEST_FANCY=false -define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true

# run all tests
[group('test')]
test-all: test diff-test

# build and run benchmarks comparing odin clay vs C clay.h (-O3)
[group('bench')]
bench iters="2000": _build-c-ref
	odin build bench -o:speed -out:build/bench
	./build/bench {{iters}}

# build the C reference static library for diff tests and benchmarks
[private]
_build-c-ref: _dirs
	@if [[ ! -f build/clay_c.a || {{quote(clay_h)}} -nt build/clay_c.a ]]; then \
		cc -std=c99 -O3 -fPIC -DCLAY_IMPLEMENTATION -x c -c {{quote(clay_h)}} -o build/clay_c.o; \
		ar rcs build/clay_c.a build/clay_c.o; \
	fi

# ensure build directory exists
[private]
_dirs:
	@mkdir -p build

# clean build artifacts
[group('dev')]
clean:
	rm -rf build
