---
title: 6. UUIDs as keys
section: Tutorial
order: 6
summary: Use UUID in Dict and Set, sort by it, and select a range of v7 values.
---

# 6. UUIDs as keys

An ID is mostly used to find something again. `UUID` implements hashing and ordering, so it goes into `Dict`, `Set` and sorted lists without converting to text.

## Dict and Set

```mojo
from std.collections import Dict, Set
from uuid import NAMESPACE_DNS, UUID, uuid5


def main() raises:
    var alice = uuid5(NAMESPACE_DNS, "alice.example.com")
    var bob = uuid5(NAMESPACE_DNS, "bob.example.com")

    var names = Dict[UUID, String]()
    names[alice] = "alice"
    names[bob] = "bob"

    var seen = Set[UUID]()
    seen.add(alice)
    seen.add(alice)

    print("lookup:", names[alice])
    print("set size:", len(seen))
    print("bob seen:", bob in seen)
```

<!-- output -->
```text
lookup: alice
set size: 1
bob seen: False
```

Adding `alice` twice leaves one element, and `bob` was never added to the set.

## Key by the value, not the text

```mojo
from std.collections import Set
from uuid import UUID


def main() raises:
    var incoming: List[String] = [
        "550e8400-e29b-41d4-a716-446655440000",
        "550E8400-E29B-41D4-A716-446655440000",
        "urn:uuid:550e8400-e29b-41d4-a716-446655440000",
    ]
    var as_text = Set[String]()
    var as_uuid = Set[UUID]()
    for text in incoming:
        as_text.add(text)
        as_uuid.add(UUID.parse(text))
    print("distinct strings:", len(as_text))
    print("distinct UUIDs:  ", len(as_uuid))
```

<!-- output -->
```text
distinct strings: 3
distinct UUIDs:   1
```

The same ID in three spellings is three different strings and one `UUID`. Parse at the boundary of your program and pass `UUID` values around inside it.

## Sort and select ranges

UUIDs compare as unsigned 128-bit numbers, which is the same order as their lowercase text. Because v7 puts time first, sorting v7 values sorts them by millisecond.

```mojo
from uuid import UUID, uuid7_from_timestamp


def main() raises:
    var events: List[UUID] = [
        uuid7_from_timestamp(3000, 0, 0),
        uuid7_from_timestamp(1000, 0, 0),
        uuid7_from_timestamp(2000, 0, 0),
    ]
    sort(events)
    for id in events:
        print(id)

    var low = uuid7_from_timestamp(1500, 0, 0)
    var high = uuid7_from_timestamp(2500, 0, 0)
    for id in events:
        if low <= id <= high:
            print("in range:", id)
    print("nil below all:", UUID.nil() < events[0])
```

<!-- output -->
```text
00000000-03e8-7000-8000-000000000000
00000000-07d0-7000-8000-000000000000
00000000-0bb8-7000-8000-000000000000
in range: 00000000-07d0-7000-8000-000000000000
nil below all: True
```

For a time window on real data, build the bounds with `uuid7_from_timestamp`: `rand_a` and `rand_b` of zero give the lowest v7 of a millisecond.

## Where to go next

- [Choosing a UUID Version](../versions.md) has the comparison table.
- [Parsing & Formatting](../parsing-and-formatting.md) covers every conversion.
- [Architecture & SIMD Internals](../architecture.md) explains the codec and the random generator.
