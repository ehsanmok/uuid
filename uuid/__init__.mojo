"""Complete, RFC 9562-compliant, SIMD-accelerated UUID library for Mojo.

`uuid` is a zero-dependency Mojo package supporting all RFC 9562 UUID versions
(v1, v3, v4, v5, v6, v7, v8), special forms (Nil and Max), standard namespaces,
multi-format SIMD parsing and formatting, total ordering (`Comparable`), and
standard library hashing (`Hashable`).

All 16 UUID bytes live in a single `SIMD[DType.uint8, 16]` register. Hex
encoding, dashed formatting, and multi-format parsing run branchlessly across
32 SIMD lanes with zero per-character allocations, while generation uses
cross-platform OS CSPRNG (`getrandom` on Linux, `arc4random_buf` on macOS) and
caller-owned 4 KiB entropy pools for multi-hundred-million UUID/s throughput.

## Quick Start

```mojo
from uuid import (
    UUID,
    NAMESPACE_DNS,
    V7Generator,
    uuid4,
    uuid4_batch,
    uuid5,
    uuid7,
    uuid7_extract_ms,
)

# Random UUID v4 and time-ordered UUID v7
var id4 = uuid4()
var id7 = uuid7()
print(id4, id7, uuid7_extract_ms(id7))

# Deterministic name-based UUID v5 (pure-Mojo SHA-1, zero external deps)
var site = uuid5(NAMESPACE_DNS, "www.example.com")

# Parse canonical, compact hex, {braced}, or urn:uuid:...
var parsed = UUID.parse("urn:uuid:550e8400-e29b-41d4-a716-446655440000")
print(parsed.to_hex(), parsed.to_urn(), parsed.to_braced())

# Strict monotonic v7 sequence & single-syscall batch generation
var gen = V7Generator()
var a = gen.generate()
var b = gen.generate()
assert_true(a < b)
var batch = uuid4_batch[100]()
```

## Modules

| Module | Responsibility |
|---|---|
| `uuid.core` | `UUID`, `Version`, `Variant`, RFC 9562 namespaces, SIMD parse/format/compare/hash |
| `uuid.simd_hex` | 32-lane branchless SIMD hex encode, decode, and 36-byte dashed formatter |
| `uuid.v1_v6` | Gregorian time-based v1 and sortable v6, `V1Generator`, `V6Generator`, v1<->v6 conversion |
| `uuid.v3_v5` | Deterministic name-based v3 (MD5) and v5 (SHA-1) |
| `uuid.v4` | Random v4: `uuid4()`, `uuid4_batch[N]()`, `V4Generator` |
| `uuid.v7` | Unix-ms time-ordered v7: `uuid7()`, `uuid7_batch[N]()`, `V7Generator`, `uuid7_extract_ms()` |
| `uuid.v8` | Custom 122-bit v8: `uuid8()`, `uuid8_from_bytes()` |
| `uuid.generator` | Unified `Generator` owning one `EntropyPool` and monotonic v1/v6/v7 state |
"""

from .core import (
    NAMESPACE_DNS,
    NAMESPACE_OID,
    NAMESPACE_URL,
    NAMESPACE_X500,
    UUID,
    Variant,
    Version,
)
from .generator import Generator
from .simd_hex import (
    hex_decode_32,
    hex_decode_32_simd,
    hex_encode_16,
    hex_encode_16_upper,
    hex_encode_36_dashed,
    nibble_to_hex,
    parse_canonical_36_simd,
    write_dashed_36,
)
from .v1_v6 import (
    V1Generator,
    V6Generator,
    uuid1,
    uuid1_extract_timestamp_100ns,
    uuid1_extract_unix_ms,
    uuid1_from_parts,
    uuid1_from_v6,
    uuid6,
    uuid6_extract_timestamp_100ns,
    uuid6_extract_unix_ms,
    uuid6_from_parts,
    uuid6_from_v1,
)
from .v3_v5 import uuid3, uuid3_bytes, uuid5, uuid5_bytes
from .v4 import V4Generator, uuid4, uuid4_batch
from .v7 import (
    V7Generator,
    uuid7,
    uuid7_batch,
    uuid7_extract_ms,
    uuid7_from_timestamp,
)
from .v8 import uuid8, uuid8_from_bytes
