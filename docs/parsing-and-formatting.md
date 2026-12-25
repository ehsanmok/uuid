---
title: Parsing & Formatting
section: Guides
order: 3
summary: Parse all four UUID string forms, validate without raising, evaluate UUIDs at compile time, format into zero-allocation buffers, and convert to/from bytes, bytes_le, UInt128, and fields.
---

# Parsing and formatting

`uuid` uses a branchless 32-lane SIMD codec to parse and format every standard textual and binary UUID representation.

## Supported string formats

`UUID.parse(s)` and `UUID.parse_bytes(span)` accept all four standard forms, case-insensitively for both hex digits and the `urn:uuid:` prefix:

| Format | Length | Example | Measured latency |
|---|---:|---|---:|
| Canonical hyphenated | 36 | `550e8400-e29b-41d4-a716-446655440000` | 5.34 ns (`parse_canonical`: 4.38 ns) |
| Compact hex (no dashes) | 32 | `550e8400e29b41d4a716446655440000` | 4.20 ns |
| Microsoft braced | 38 | `{550e8400-e29b-41d4-a716-446655440000}` | 5.49 ns |
| RFC 9562 URN | 45 | `urn:uuid:550e8400-e29b-41d4-a716-446655440000` | 5.63 ns |

```mojo
from uuid import UUID

def main() raises:
    # Multi-format parser
    var u = UUID.parse("urn:uuid:550E8400-E29B-41D4-A716-446655440000")

    # Strict 36-char canonical fast path (4.38 ns)
    var strict = UUID.parse_canonical("550e8400-e29b-41d4-a716-446655440000")

    # Non-raising validation & optional parse
    if UUID.is_valid("550e8400e29b41d4a716446655440000"):
        var opt = UUID.try_parse("550e8400e29b41d4a716446655440000")
        if opt:
            print("parsed:", opt.value())
```

## Compile-time UUID literals (`parse_comptime`)

Parse known UUID string literals (service namespaces, protocol constants) at compile time with zero runtime cost:

```mojo
from uuid import UUID

comptime MY_SERVICE_NS = UUID.parse_comptime[
    "6ba7b810-9dad-11d1-80b4-00c04fd430c8"
]()
```

An invalid literal fails the build only when assertions are enabled for compile-time evaluation (`mojo build -D ASSERT=all`). A default build accepts it and yields the Nil UUID, so check literals with a test.

## Formatting: `String` and zero-allocation buffers

Each string formatter allocates once with `String(unsafe_uninit_length=N)` and writes straight into the buffer with SIMD vector stores:

```mojo
from std.collections import Array
from uuid import UUID

def main() raises:
    var u = UUID.parse("550e8400-e29b-41d4-a716-446655440000")

    # Heap-allocated String helpers (~44-51 ns)
    var canonical = String(u)       # "550e8400-e29b-41d4-a716-446655440000"
    var upper = u.to_upper()        # "550E8400-E29B-41D4-A716-446655440000"
    var hex = u.to_hex()            # "550e8400e29b41d4a716446655440000"
    var hex_u = u.to_hex_upper()    # "550E8400E29B41D4A716446655440000"
    var braced = u.to_braced()      # "{550e8400-e29b-41d4-a716-446655440000}"
    var urn = u.to_urn()            # "urn:uuid:550e8400-e29b-41d4-a716-446655440000"

    # Zero-allocation stack buffers (1.65-1.88 ns)
    var ascii_36 = u.to_ascii_bytes()        # Array[UInt8, 36]
    var ascii_36_u = u.to_ascii_bytes_upper()
    var hex_32 = u.to_hex_bytes()            # Array[UInt8, 32]
    var hex_32_u = u.to_hex_bytes_upper()

    # Write directly into an existing I/O, JSON, or log buffer (0 allocs)
    var scratch = Array[UInt8, 64](fill=0)
    var span = Span(scratch)
    u.format_into(span)
```

> In structured loggers, HTTP headers, or JSON serializers, use `u.format_into(buf)` or `u.to_ascii_bytes()` instead of `String(u)`. Skipping `malloc` and `free` drops formatting time from 50.6 ns to 1.65 ns (30x faster).

## Binary, Microsoft GUID (`bytes_le`), `UInt128`, and RFC fields

`UUID` converts to and from every binary layout:

```mojo
from uuid import UUID

def main() raises:
    var u = UUID.parse("00112233-4455-6677-8899-aabbccddeeff")

    # Big-endian (RFC 9562 network byte order)
    var be = u.to_bytes()
    var u_be = UUID.from_bytes(Span(be))

    # Microsoft mixed-endian GUID layout (single 16-byte SIMD shuffle, 0.32 ns!)
    var le = u.to_bytes_le()
    var u_le = UUID.from_bytes_le(Span(le))

    # Unsigned 128-bit integer
    var n: UInt128 = u.to_uint128()
    var u_int = UUID.from_uint128(n)

    # RFC 9562 6-tuple fields:
    # (time_low, time_mid, time_hi_version, clock_seq_hi_variant, clock_seq_low, node)
    var fields = u.to_fields()
    var u_fields = UUID.from_fields(
        fields[0], fields[1], fields[2], fields[3], fields[4], fields[5]
    )
    print(u == u_be and u == u_le and u == u_int and u == u_fields)  # True
```
