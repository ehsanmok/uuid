<p align="center">
  <img src="docs/logo.svg" alt="uuid logo" width="96" height="96">
</p>

<h1 align="center">uuid</h1>

<p align="center">
  <a href="https://github.com/ehsanmok/uuid/actions/workflows/ci.yml"><img src="https://github.com/ehsanmok/uuid/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://ehsanmok.github.io/uuid/"><img src="https://github.com/ehsanmok/uuid/actions/workflows/docs.yaml/badge.svg?branch=main" alt="Docs"></a>
  <a href="https://prefix.dev/channels/mojo-forge/packages/uuid"><img src="https://img.shields.io/badge/mojo--forge-uuid-f97316" alt="mojo-forge"></a>
  <a href="https://www.rfc-editor.org/rfc/rfc9562.html"><img src="https://img.shields.io/badge/RFC%209562-v1%E2%80%93v8%20%C2%B7%20Nil%20%C2%B7%20Max-6366f1" alt="RFC 9562"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow.svg" alt="License: MIT"></a>
</p>

<p align="center">
  Zero-dependency RFC 9562 UUID library for Mojo. Supports v1, v3, v4, v5, v6, v7, v8, Nil, and Max with 32-lane SIMD hex codecs, pure-Mojo MD5 and SHA-1, and an OS-seeded ChaCha20 CSPRNG.<br>
  Full docs and API reference at <a href="https://ehsanmok.github.io/uuid/">ehsanmok.github.io/uuid</a>.
</p>

```mojo
from uuid import NAMESPACE_DNS, UUID, V4Generator, V7Generator, uuid4, uuid5, uuid7

def main() raises:
    var id4 = uuid4()                                      # random v4 (OS CSPRNG)
    var id7 = uuid7()                                      # time-ordered v7 (Unix ms)
    var id5 = uuid5(NAMESPACE_DNS, "www.example.com")      # deterministic v5 (pure-Mojo SHA-1)

    var gen = V4Generator()                                # 4.53 ns/UUID (~221M/s, ChaCha20 CSPRNG)
    var fast_v4 = gen.generate()

    var mono = V7Generator()                               # strictly monotonic v7 (RFC 9562 §6.2)
    print(mono.generate() < mono.generate())               # True, even within the same ms

    var parsed = UUID.parse("urn:uuid:550e8400-e29b-41d4-a716-446655440000")
    var ascii_36 = parsed.to_ascii_bytes()                 # 1.65 ns zero-allocation format
```

## What it includes

`uuid` implements RFC 9562 in pure Mojo with direct POSIX `libc` calls (`getrandom(2)` on Linux with `/dev/urandom` fallback, `arc4random_buf` on macOS, and `clock_gettime(CLOCK_REALTIME)`). It has no external runtime dependencies and runs CI on both Linux and macOS.

- All RFC 9562 versions and sentinels: v1, v3 (MD5), v4 (CSPRNG), v5 (SHA-1), v6 (sortable Gregorian with lossless v1/v6 conversion), v7 (Unix milliseconds with rollover-safe §6.2 Method 1 monotonicity), v8 (custom), `UUID.nil()`, `UUID.max()`, and the four §6.6 namespaces (`NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500`).
- Register-resident 16-byte value: `UUID` wraps a single `SIMD[DType.uint8, 16]` and implements `Comparable`, `Equatable`, `Hashable` (usable directly in `Dict[UUID, V]` and `Set[UUID]`), `Writable`, `Defaultable`, `Copyable`, `ImplicitlyCopyable`, and `Movable`.
- 32-lane branchless SIMD hex codec: parses canonical (36-byte), compact hex (32-byte), `{braced}` (38-byte), and case-insensitive `urn:uuid:` (45-byte) strings in 4.2 to 5.6 ns, evaluates literals at compile time with `UUID.parse_comptime["..."]()`, and formats 36-byte dashed ASCII with zero heap allocations in 1.65 ns.
- Caller-owned high-throughput generators: `V4Generator`, `V7Generator`, `V6Generator`, `V1Generator`, and unified `Generator` use an OS-seeded RFC 8439 8-wide SIMD ChaCha20 CSPRNG with DJB fast-key-erasure forward secrecy. There is no global mutable state, and copying a generator forces a fresh OS seed.
- Verified test vectors: 56 tests across 9 suites covering RFC 9562 §5.9, §5.10, §6.6, Appendix A.1 through A.6, Appendix B.1 and B.2, RFC 8439 §2.3.2 ChaCha20, RFC 1321 MD5, and FIPS 180-4 SHA-1.

## Install

Add `uuid` from [mojo-forge](https://prefix.dev/channels/mojo-forge/packages/uuid) to your project's `pixi.toml`:

```toml
[workspace]
channels = [
  "https://prefix.dev/mojo-forge",
  "https://conda.modular.com/max",
  "conda-forge",
]
platforms = ["linux-64", "linux-aarch64", "osx-arm64"]

[dependencies]
mojo = ">=1.3.0,<2.0.0"
uuid = ">=1.0.0,<2.0.0"
```

```bash
pixi install
```

Requires [pixi](https://pixi.sh). To track `main` from git (requires `preview = ["pixi-build"]` under `[workspace]`):

```toml
[dependencies]
uuid = { git = "https://github.com/ehsanmok/uuid.git", branch = "main" }
```

## Choosing a version

| Version | API | Ordered | Deterministic | Best for |
|---|---|---|---|---|
| v7 | `uuid7()`, `V7Generator`, `uuid7_batch[N]` | Yes (Unix ms) | No | Database primary keys, event logs, B-Tree locality |
| v4 | `uuid4()`, `V4Generator`, `uuid4_batch[N]` | No | No | Session tokens, opaque IDs, unpredictable identifiers |
| v5 | `uuid5(ns, name)` | No | Yes (SHA-1) | Deterministic IDs, idempotency and content keys |
| v3 | `uuid3(ns, name)` | No | Yes (MD5) | Legacy MD5 name-based interoperability |
| v6 | `uuid6()`, `V6Generator`, `uuid6_from_v1` | Yes (Gregorian) | No | Sortable drop-in migration from v1 |
| v1 | `uuid1()`, `V1Generator`, `uuid1_from_v6` | No | No | Legacy RFC 4122 timestamp interoperability |
| v8 | `uuid8(a, b, c)`, `uuid8_from_bytes` | Optional | Optional | Custom 122-bit application or tenant layouts |
| Nil / Max | `UUID.nil()`, `UUID.max()` | Bounds | Yes | Empty sentinels and lexicographic range bounds |

## Batches, unified `Generator`, and zero-alloc I/O

```mojo
from std.collections import Array, Dict, Set
from uuid import Generator, NAMESPACE_URL, UUID, uuid4_batch, uuid7_batch

def main() raises:
    # Single-syscall compile-time batches
    var rand_100 = uuid4_batch[100]()   # 9.4 ns/UUID
    var mono_100 = uuid7_batch[100]()   # 8.5 ns/UUID, strictly increasing

    # Unified generator sharing one ChaCha20 EntropyPool
    var gen = Generator()
    var a = gen.v7()
    var b = gen.v5(NAMESPACE_URL, "https://github.com/ehsanmok/uuid")

    # Compile-time parsing (0 ns runtime cost) & non-raising validation
    comptime SERVICE_ID = UUID.parse_comptime["550e8400-e29b-41d4-a716-446655440000"]()
    var maybe = UUID.try_parse("not-a-uuid")

    # Zero-allocation formatting into a caller buffer (1.65 ns)
    var buf = Array[UInt8, 36](fill=0)
    var span = Span(buf)
    a.format_into(span)

    # Binary, Microsoft mixed-endian GUID, UInt128, and native Dict/Set keys
    var le = a.to_bytes_le()            # 0.32 ns single SIMD shuffle
    var n: UInt128 = a.to_uint128()
    var seen = Set[UUID]()
    var labels = Dict[UUID, String]()
    seen.add(a)
    labels[b] = "repo"
```

## Performance

Measured on an Intel Xeon Platinum 8488C (Linux x86_64, Mojo 1.3.0, Python 3.10.12). Run `pixi run bench` and `python3 benchmark/bench_python.py` to reproduce locally:

| Operation | `uuid v0.2.3` | `uuid v1.0.0` | CPython 3.10 | Speedup |
|---|---:|---:|---:|---:|
| `V4Generator.generate()` (ChaCha20 CSPRNG) | 1,696 ns (`uuid4`) | 4.53 ns (221 M/s) | 1,335.4 ns | 374x vs v0.2.3, 295x vs Py |
| `UUID.to_ascii_bytes()` (zero-alloc 36B) | 567 ns (`String`) | 1.65 ns (606 M/s) | 1,359.6 ns | 343x vs v0.2.3, 824x vs Py |
| `UUID.to_hex_bytes()` (zero-alloc 32B) | 418 ns (`to_hex`) | 1.88 ns (532 M/s) | 277.5 ns | 222x vs v0.2.3, 148x vs Py |
| `uuid4_batch[100]()` | 166,267 ns | 941.6 ns (9.4 ns/ea) | ~133,540 ns | 176x vs v0.2.3, 142x vs Py |
| `uuid7_batch[100]()` (strictly monotonic) | n/a | 846.3 ns (8.5 ns/ea) | n/a | n/a |
| `V7Generator.generate()` (monotonic + CSPRNG) | 94.4 ns | 29.1 ns (34.4 M/s) | n/a | 3.2x vs v0.2.3 |
| `V1Generator.generate()` | n/a | 29.6 ns (33.8 M/s) | 5,307.7 ns | 179x vs Py |
| `uuid3` (pure-Mojo MD5) | n/a | 99.5 ns (10.0 M/s) | 2,278.7 ns | 23x vs Py |
| `uuid5` (pure-Mojo SHA-1) | n/a | 92.7 ns (10.8 M/s) | 2,176.2 ns | 23x vs Py |
| `UUID.parse_canonical()` | 17.2 ns | 4.38 ns (228 M/s) | 823.8 ns | 3.9x vs v0.2.3, 188x vs Py |
| `UUID.parse(compact_hex)` | n/a | 4.20 ns (238 M/s) | 739.4 ns | 176x vs Py |
| `String(UUID)` / `to_hex()` / `to_urn()` | 567 / 418 ns | 50.6 / 44.1 / 43.7 ns | 1,360 / 278 / 661 ns | 9.5x to 11.2x vs v0.2.3 |
| `hash(UUID)` / `==` / `<` / `to_bytes_le()` | n/a | 1.95 / 0.52 / 0.73 / 0.32 ns | 107 / 104 / 107 ns | 55x to 199x vs Py |

## Documentation

Guides, Excalidraw architecture diagrams, and API reference live at [ehsanmok.github.io/uuid](https://ehsanmok.github.io/uuid/):

- [Getting Started](https://ehsanmok.github.io/uuid/docs/getting-started/index.html): install, v4/v7/v5 quickstart, batches, and `Dict`/`Set` usage.
- [Choosing a UUID Version](https://ehsanmok.github.io/uuid/docs/versions/index.html): decision flowchart, B-Tree indexing, and monotonicity.
- [Parsing & Formatting](https://ehsanmok.github.io/uuid/docs/parsing-and-formatting/index.html): all four string forms, `comptime` parsing, zero-alloc buffers, `bytes_le`, and `UInt128`.
- [Architecture & SIMD Internals](https://ehsanmok.github.io/uuid/docs/architecture/index.html): 32-lane SIMD hex pipeline, ChaCha20 CSPRNG, and pure-Mojo MD5 and SHA-1.
- [Benchmarks](https://ehsanmok.github.io/uuid/docs/benchmarks/index.html): latency and throughput tables against `v0.2.3` and CPython.
- [RFC 9562 Compliance](https://ehsanmok.github.io/uuid/docs/rfc9562/index.html): section-by-section checklist and Appendix A/B test vectors.

## Development

```bash
pixi run tests           # run all 9 test suites (56 tests + RFC 9562 & RFC 8439 vectors)
pixi run example         # run examples/example.mojo
pixi run bench           # run full Mojo benchmark suite
pixi run format-check    # verify mojo format compliance
pixi run -e dev docs     # build + open documentation locally with mojodoc
```

## License

[MIT](LICENSE)
