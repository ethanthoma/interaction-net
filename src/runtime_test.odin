package main

import "core:testing"

// Golden normal forms for the small, fast-terminating examples. These lock in
// observable reduction behavior so the Lafont -> SIC change shows up as a
// reviewable diff. Omitted: loop.inio (non-terminating, overflows the node
// arena) and the heavy perf examples stress.inio / rec.inio (slow under the
// single-threaded evaluate used here).
@(private = "file")
GOLDEN :: [?]struct {
	name: string,
	src:  string,
	want: string,
} {
	{"anni", #load("../examples/anni.inio", string), "ERA()"},
	{"comm", #load("../examples/comm.inio", string), "CON(v1, v1)"},
	{"div", #load("../examples/div.inio", string), "0.5"},
	{"eras", #load("../examples/eras.inio", string), "ERA()"},
	{"math", #load("../examples/math.inio", string), "CON(CON(1, CON(1, 0)), CON(1, 0))"},
	{"nums", #load("../examples/nums.inio", string), "14"},
	{"ope", #load("../examples/ope.inio", string), "-1.76999998"},
	{"switch", #load("../examples/switch.inio", string), "CON(3, 5)"},
	{"void", #load("../examples/void.inio", string), "ERA()"},
}

@(test)
test_runtime_golden :: proc(t: ^testing.T) {
	for g in GOLDEN {
		book, ok := compile(g.src)
		if !testing.expectf(t, ok, "compile failed: %s", g.name) do continue
		defer delete_book(&book)

		got := evaluate(&book)
		defer delete(got)

		testing.expectf(t, got == g.want, "%s: got %q want %q", g.name, got, g.want)
	}
}

@(private = "file")
CLOSED :: []string {
	"@root = 14.",
	"@root = a & -5 ~ +(3.23, a)",
	"@root = a & 5. ~ /(10, a)",
	"@root = ERA() & ERA() ~ ERA()",
	`@root = CON(a, b)
		& CON(0, c) ~ @succ & CON(c, DUP(a, d)) ~ @succ
		& CON(d, b) ~ @decr
	@decr = CON(CON(ERA(), a), a)
	@succ = CON(a, CON(1, a))`,
	`@root = CON(a, b)
		& @cond ~ CON(0, a)
		& @cond ~ CON(1, b)
	@cond = CON(SWI(CON(5, 3), a), a)`,
}

@(test)
test_runtime_determinism :: proc(t: ^testing.T) {
	for src in CLOSED {
		book, ok := compile(src)
		if !testing.expectf(t, ok, "compile failed: %q", src) do continue
		defer delete_book(&book)

		a := evaluate(&book)
		defer delete(a)
		b := evaluate(&book)
		defer delete(b)

		testing.expectf(t, a == b, "non-deterministic: %q -> %q vs %q", src, a, b)
	}
}

@(test)
test_runtime_confluence :: proc(t: ^testing.T) {
	for src in CLOSED {
		book, ok := compile(src)
		if !testing.expectf(t, ok, "compile failed: %q", src) do continue
		defer delete_book(&book)

		serial := evaluate(&book, 1)
		defer delete(serial)

		WORKER_COUNTS :: [?]int{2, 4, 8}
		for workers in WORKER_COUNTS {
			for trial in 0 ..< 16 {
				parallel := evaluate(&book, workers)
				defer delete(parallel)
				testing.expectf(
					t,
					serial == parallel,
					"non-confluent %q: serial=%q workers=%d -> %q",
					src,
					serial,
					workers,
					parallel,
				)
			}
		}
	}
}
