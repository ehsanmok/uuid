---
title: 2. Time, randomness and versions
section: Tutorial
order: 2
summary: What the version number means, how v7 lays out its bits, and how to build time-based and custom UUIDs from known inputs.
---

# 2. Time, randomness and versions

Two UUIDs can look alike and be built very differently. The version tells you where the bits came from, and that decides whether IDs sort by creation time.

![Choosing an RFC 9562 UUID version](../diagrams/rfc9562-version-picker.excalidraw.svg)

Start at the top of the diagram. If the same input must always give the same ID, you want v5 (chapter 4). If you want IDs that sort by creation time, you want v7, or v6 when you already have v1 data. If you only need an unpredictable ID, use v4. v8 is for a layout of your own.

## Inside a v7

![The fields of a UUID v7, from the timestamp in bits 0 to 47 to rand_b in bits 66 to 127](../diagrams/v7-layout.excalidraw.svg)

Read the top row, then the bottom row. The timestamp comes first, so comparing two v7 values compares their milliseconds before anything else. `rand_a` is random in a single call and a counter inside a generator (chapter 5).

## Build from known inputs

The `_from_parts` and `_from_timestamp` constructors take the fields from you, which makes the output repeatable. That is handy in tests.

```mojo
from uuid import (
    UUID,
    uuid1_from_parts,
    uuid6_extract_timestamp_100ns,
    uuid6_from_v1,
    uuid1_from_v6,
    uuid7_extract_ms,
    uuid7_from_timestamp,
    uuid8,
)


def main() raises:
    # Fixed inputs, so this prints the same thing every run.
    var timed = uuid7_from_timestamp(1_700_000_000_000, 0, 0)
    print("v7:", timed, "ms =", uuid7_extract_ms(timed))

    var old = uuid1_from_parts(0x1EE_8000_0000_0000, 1, 0x010203040506)
    var sortable = uuid6_from_v1(old)
    print("v1:", old)
    print("v6:", sortable)
    print("round trip:", uuid1_from_v6(sortable) == old)

    var custom = uuid8(0x112233445566, 0x0ABC, 0x1234)
    print("v8:", custom)

    print("nil:", UUID.nil())
    print("max:", UUID.max())
```

<!-- output -->
```text
v7: 018bcfe5-6800-7000-8000-000000000000 ms = 1700000000000
v1: 00000000-8000-11ee-8001-010203040506
v6: 1ee80000-0000-6000-8001-010203040506
round trip: True
v8: 11223344-5566-8abc-8000-000000001234
nil: 00000000-0000-0000-0000-000000000000
max: ffffffff-ffff-ffff-ffff-ffffffffffff
```

## Why it works

v1 and v6 store the same timestamp (100-nanosecond ticks since 1582), clock sequence and node. v1 puts the low bits of the time first, so its text does not sort by time. v6 puts the high bits first, and `uuid6_from_v1` and `uuid1_from_v6` move between the two without losing anything. v8 only fixes the version and variant bits and leaves the other 122 to you. Nil and Max are the all-zero and all-one values, useful as range bounds.

For everyday use, call `uuid1()`, `uuid6()` or `uuid7()` and let the library read the clock. The full comparison table is in [Choosing a UUID Version](../versions.md).

## Common mistakes

`uuid7_extract_ms` returns the first 48 bits of whatever you give it. On a v4 those bits are random, so check the version first.

```mojo
from uuid import uuid4, uuid7_extract_ms


def main() raises:
    var u = uuid4()
    # uuid7_extract_ms does not check the version: this is random bits.
    if u.version() == 7:
        print("created at", uuid7_extract_ms(u))
    else:
        print("not a v7, no timestamp: version", u.version())
```

<!-- output -->
```text
not a v7, no timestamp: version 4
```

Next: [3. Parsing and formatting](03-parsing-and-formatting.md)
