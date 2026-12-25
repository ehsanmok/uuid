---
title: 5. Generators and batches
section: Tutorial
order: 5
summary: Create many IDs, keep v7 values in order, and choose between single calls, batches and generators.
---

# 5. Generators and batches

Each `uuid4()` or `uuid7()` call asks the operating system for random bytes. That is fine for a few IDs, but in a loop you pay for it every time, and two v7 values made in the same millisecond have no defined order.

![Choosing between single calls, compile-time batches and generators](../diagrams/how-to-generate.excalidraw.svg)

The diagram splits on how you create IDs: one at a time, a fixed count at once, or a stream. The bottom row is what each choice promises about v7 order.

## Keep a generator

A generator holds its own pool of random bytes, seeded from the operating system. `V7Generator` also remembers the last millisecond and a counter.

```mojo
from uuid import V4Generator, V7Generator


def main() raises:
    var random_ids = V4Generator()
    var last = random_ids.generate()
    var repeats = 0
    for _ in range(1000):
        var next = random_ids.generate()
        if next == last:
            repeats += 1
        last = next
    print("adjacent repeats:", repeats)

    var rows = V7Generator()
    var previous = rows.generate()
    var out_of_order = 0
    for _ in range(10_000):
        var current = rows.generate()
        if not previous < current:
            out_of_order += 1
        previous = current
    print("out of order:", out_of_order)

    # A clock that steps backwards cannot break the order.
    var a = rows.generate_at(2_000_000_000_000)
    var b = rows.generate_at(1_000_000_000_000)
    print("after rollback still increasing:", a < b)
```

<!-- output -->
```text
adjacent repeats: 0
out of order: 0
after rollback still increasing: True
```

## Why the order holds

![V7Generator takes a new millisecond or increments a counter, and moves the timestamp forward when the counter is full](../diagrams/v7-monotonic-flow.excalidraw.svg)

On a new millisecond the generator takes the upper path and picks a fresh starting counter. When the clock shows the same millisecond, or an earlier one, it takes the lower path: keep the stored time and add one to the counter. If the 12-bit counter overflows, it moves the stored time forward by one millisecond. The timestamp inside an ID can then be slightly ahead of the clock.

## Batches and the unified generator

`uuid4_batch[N]` and `uuid7_batch[N]` return an array of `N` IDs, where `N` is fixed at compile time. `Generator` produces every version from one object.

```mojo
from uuid import Generator, NAMESPACE_DNS, uuid4_batch, uuid7_batch


def main() raises:
    var batch = uuid7_batch[100]()
    var ordered = True
    for i in range(1, 100):
        if not batch[i - 1] < batch[i]:
            ordered = False
    print("v7 batch of 100 ordered:", ordered)

    var randoms = uuid4_batch[8]()
    print("v4 batch size:", len(randoms), "version:", randoms[7].version())

    var gen = Generator()
    print("versions:", gen.v4().version(), gen.v7().version(), gen.v6().version())
    print("v5:", gen.v5(NAMESPACE_DNS, "www.example.com"))
```

<!-- output -->
```text
v7 batch of 100 ordered: True
v4 batch size: 8 version: 4
versions: 4 7 6
v5: 2ed6657d-e927-568b-95e1-2665a8aea6a2
```

## Common mistakes

- Comparing two `uuid7()` results and expecting the second to be larger. Inside one millisecond their `rand_a` bits are random. Use a `V7Generator` or one batch.
- Creating a generator inside the loop. Each new one seeds itself from the operating system again, and a new `V7Generator` knows nothing about earlier IDs.
- Sharing one generator between workers. Its methods take `mut self`, so give each worker its own. Order is guaranteed only among the IDs of one generator.

Timings for each of these are on the [Benchmarks](../benchmarks.md) page.

Next: [6. UUIDs as keys](06-keys.md)
