---
title: Getting Started
section: Getting Started
order: 1
summary: Install uuid from mojo-forge and generate v4, v7, v5, and batch UUIDs, parse all 4 string formats, and use UUIDs as Dict and Set keys.
---

# Getting Started

This guide takes you from installation to generating, parsing, formatting, and storing RFC 9562 UUIDs in Mojo.

## Installation

Add `uuid` from the `mojo-forge` community channel using [Pixi](https://pixi.sh):

```toml
# pixi.toml
[workspace]
channels = [
  "https://conda.modular.com/max",
  "https://repo.prefix.dev/mojo-forge",
  "conda-forge",
]
platforms = ["linux-64", "linux-aarch64", "osx-arm64"]

[dependencies]
mojo = ">=1.3.0"
uuid = ">=1.0.0"
```

Or run directly from a local checkout:

```bash
git clone https://github.com/ehsanmok/uuid.git
cd uuid
pixi run tests    # runs all 9 test suites (56 tests, including RFC 9562 vectors)
pixi run example  # runs the end-to-end showcase
pixi run bench    # runs the throughput benchmark suite
```

## Quickstart: v4 (random) and v7 (time-ordered)

Import everything directly from `uuid`:

```mojo
from uuid import UUID, uuid4, uuid7, uuid7_extract_ms

def main() raises:
    # Random UUID v4 (direct OS CSPRNG: getrandom / arc4random_buf)
    var session_id = uuid4()
    print("v4:", session_id)           # e.g. 9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d
    print("version:", session_id.version())  # 4

    # Time-ordered UUID v7 (Unix ms prefix — ideal for database primary keys)
    var row_id = uuid7()
    print("v7:", row_id)               # e.g. 0195a6f2-c1b0-7a12-8b3d-9f4c2a1e0d7b
    print("unix ms:", uuid7_extract_ms(row_id))
```

## High-throughput generators & batches

Stateless `uuid4()` and `uuid7()` invoke the OS CSPRNG on every call (~260 ns). For hot loops, reuse a caller-owned generator or call a compile-time batch helper:

```mojo
from uuid import V4Generator, V7Generator, uuid4_batch, uuid7_batch

def main() raises:
    # Caller-owned ChaCha20 CSPRNG seeded from OS entropy (~4.5 ns per UUID!)
    var v4 = V4Generator()
    for _ in range(1_000):
        var id = v4.generate()

    # Strictly monotonic UUID v7 generator (RFC 9562 §6.2 Method 1, ~29 ns/UUID)
    var v7 = V7Generator()
    var first = v7.generate()
    var second = v7.generate()
    print("strictly ordered:", first < second)  # True (even within the same ms!)

    # Single-syscall compile-time batches
    var batch4 = uuid4_batch[100]()   # ~9.4 ns/UUID
    var batch7 = uuid7_batch[100]()   # ~8.5 ns/UUID, strictly increasing
```

> **Fork & thread safety**: Every generator is caller-owned with zero global mutable state. Copying a generator resets its internal CSPRNG seed flag so copies automatically re-seed from the OS CSPRNG and never replay random bytes.

## Deterministic name-based UUIDs (v5 & v3)

Generate identical UUIDs across machines and languages for the same `(namespace, name)` pair using built-in pure-Mojo SHA-1 (`uuid5`) or MD5 (`uuid3`):

```mojo
from uuid import NAMESPACE_DNS, NAMESPACE_URL, uuid3, uuid5

def main():
    var dns_id = uuid5(NAMESPACE_DNS, "www.example.com")
    # RFC 9562 Appendix A.4 exact vector:
    print(dns_id)  # 2ed6657d-e927-568b-95e1-2665a8aea6a2

    var legacy_id = uuid3(NAMESPACE_DNS, "www.example.com")
    # RFC 9562 Appendix A.2 exact vector:
    print(legacy_id)  # 5df41881-3aed-3515-88a7-2f4a814cf09e

    var page_id = uuid5(NAMESPACE_URL, "https://github.com/ehsanmok/uuid")
    print(page_id)
```

## Parsing & formatting all four standard forms

`UUID.parse()` automatically handles canonical hyphenated, compact 32-char hex, `{braced}`, and case-insensitive `urn:uuid:` strings via the 32-lane SIMD decoder:

```mojo
from uuid import UUID

def main() raises:
    var a = UUID.parse("550e8400-e29b-41d4-a716-446655440000")
    var b = UUID.parse("550e8400e29b41d4a716446655440000")
    var c = UUID.parse("{550E8400-E29B-41D4-A716-446655440000}")
    var d = UUID.parse("URN:UUID:550e8400-e29b-41d4-a716-446655440000")
    print(a == b and b == c and c == d)  # True

    # Non-raising parsing
    var maybe = UUID.try_parse("not-a-uuid")
    if not maybe:
        print("invalid UUID safely rejected")

    # Formatting
    print("canonical:", a)               # 550e8400-e29b-41d4-a716-446655440000
    print("upper:    ", a.to_upper())    # 550E8400-E29B-41D4-A716-446655440000
    print("hex:      ", a.to_hex())      # 550e8400e29b41d4a716446655440000
    print("braced:   ", a.to_braced())   # {550e8400-e29b-41d4-a716-446655440000}
    print("urn:      ", a.to_urn())      # urn:uuid:550e8400-e29b-41d4-a716-446655440000

    # Zero-allocation stack buffer (1.65 ns!)
    var ascii_36 = a.to_ascii_bytes()
    print("stack bytes:", len(ascii_36)) # 36
```

## Using `UUID` in `Dict` and `Set`

`UUID` implements standard Mojo `Hashable` (feeding both 64-bit halves directly into `Hasher` in ~1.95 ns) and `Comparable` (big-endian unsigned 128-bit ordering in ~0.73 ns):

```mojo
from std.collections import Dict, Set
from uuid import UUID, uuid7

def main() raises:
    var seen = Set[UUID]()
    var labels = Dict[UUID, String]()

    var id = uuid7()
    seen.add(id)
    labels[id] = "order-42"

    print("in set:", id in seen)         # True
    print("label: ", labels[id])         # order-42
```

## Next steps

- Not sure whether to use **v7**, **v4**, **v5**, or **v6**? Read [Choosing a UUID Version](versions.md).
- Need binary `bytes_le` (Microsoft GUID), `UInt128`, or `comptime` UUID constants? See [Parsing & Formatting](parsing-and-formatting.md).
- Want to see how `uuid` hits 4.5 ns generation and 1.65 ns formatting? Dive into [Architecture & SIMD Internals](architecture.md) and [Benchmarks](benchmarks.md).
