---
title: Choosing a UUID Version
section: Guides
order: 2
summary: Decision guide for RFC 9562 UUID versions v1, v3, v4, v5, v6, v7, v8, Nil, and Max, including database B-Tree locality and sub-millisecond monotonicity.
---

# Choosing a UUID version

RFC 9562 defines seven active UUID versions plus two sentinels (`Nil` and `Max`). The right version depends on whether you need time ordering, unpredictability, determinism, or custom bit packing.

![Choosing an RFC 9562 UUID version](diagrams/rfc9562-version-picker.excalidraw.svg)

## Version comparison

| Version | Function / Generator | Time-ordered | Deterministic | Entropy / Source | Best used for |
|---|---|---:|---:|---|---|
| v7 | `uuid7()`, `V7Generator`, `uuid7_batch[N]` | Yes (Unix ms) | No | 48-bit Unix ms + 74-bit CSPRNG/counter | Default for database primary keys, event logs, distributed traces |
| v4 | `uuid4()`, `V4Generator`, `uuid4_batch[N]` | No | No | 122-bit CSPRNG | Session tokens, opaque API keys, non-enumerable resource IDs |
| v5 | `uuid5(ns, name)` | No | Yes | SHA-1(namespace \|\| name) | Default for deterministic IDs (content addressing, idempotency keys) |
| v3 | `uuid3(ns, name)` | No | Yes | MD5(namespace \|\| name) | Interop with legacy MD5 systems |
| v6 | `uuid6()`, `V6Generator`, `uuid6_from_v1` | Yes (Gregorian) | No | 60-bit 100-ns Gregorian + clock seq + node | Drop-in sortable replacement for existing v1 schemas |
| v1 | `uuid1()`, `V1Generator`, `uuid1_from_v6` | No (low bits first) | No | 60-bit 100-ns Gregorian + clock seq + node | Legacy RFC 4122 interoperability |
| v8 | `uuid8(a, b, c)`, `uuid8_from_bytes` | Optional | Optional | 122 custom application bits | Embedded tenant/shard IDs, custom timestamp epochs |
| Nil | `UUID.nil()` / `UUID()` | n/a | Yes | All zeros (`0000...0000`) | Sentinel empty value, lower range bound |
| Max | `UUID.max()` | n/a | Yes | All ones (`ffff...ffff`) | Upper range bound, prefix scan ceiling |

## UUID v7: database indexing and strict monotonicity

Random v4 UUIDs scatter inserts uniformly across database B-Tree leaf pages, causing write amplification and page splits. UUID v7 puts a 48-bit big-endian Unix millisecond timestamp in the top 6 bytes, so both raw 16-byte values and canonical strings sort in chronological order.

When you generate thousands of IDs inside one millisecond, or when NTP steps the system clock backward, use `V7Generator`. It implements RFC 9562 §6.2 Method 1:

![UUID v7 monotonic generation flow](diagrams/v7-monotonic-flow.excalidraw.svg)

```mojo
from uuid import V7Generator, uuid7_extract_ms

def main() raises:
    var gen = V7Generator()
    var prev = gen.generate()
    for _ in range(10_000):
        var curr = gen.generate()
        # Holds strictly even across > 4,096 draws in the same millisecond
        # and even if the OS wall clock steps backward!
        debug_assert(prev < curr)
        prev = curr
    print("latest ms:", uuid7_extract_ms(prev))
```

## UUID v6 and v1: Gregorian timestamps and lossless migration

UUID v6 rearranges v1's 60-bit Gregorian 100-nanosecond timestamp into big-endian order so it sorts chronologically like v7 while preserving 1:1 round-trip conversion with legacy v1 databases:

```mojo
from uuid import uuid1, uuid6, uuid6_from_v1, uuid1_from_v6, uuid6_extract_unix_ms

def main() raises:
    var legacy_v1 = uuid1()
    var sortable_v6 = uuid6_from_v1(legacy_v1)
    var back_to_v1 = uuid1_from_v6(sortable_v6)
    print("lossless round-trip:", legacy_v1 == back_to_v1)  # True
    print("unix ms:", uuid6_extract_unix_ms(sortable_v6))
```

Both `uuid1()` and `uuid6()` generate a cryptographically random 48-bit node ID with the RFC 9562 §6.10 multicast bit set (`byte[10] |= 0x01`), so host MAC addresses are never exposed.

## Unified `Generator`

If a worker thread needs several UUID versions without tracking separate generators, `Generator` shares one 8-wide SIMD ChaCha20 `EntropyPool` alongside independent monotonic states for v1, v6, and v7:

```mojo
from uuid import Generator, NAMESPACE_DNS

def main() raises:
    var gen = Generator()
    var id_v4 = gen.v4()
    var id_v7 = gen.v7()
    var id_v6 = gen.v6()
    var id_v5 = gen.v5(NAMESPACE_DNS, "api.example.com")
    var id_v8 = gen.v8(0x112233445566, 0x0ABC, 0x123456789ABCDEF0)
    print(id_v4, id_v7, id_v6, id_v5, id_v8)
```
