<p align="center">
  <img src="docs/logo.svg" alt="uuid logo" width="84" height="84">
</p>

# uuid

[![CI](https://github.com/ehsanmok/uuid/actions/workflows/ci.yml/badge.svg)](https://github.com/ehsanmok/uuid/actions)
[![Docs](https://github.com/ehsanmok/uuid/actions/workflows/docs.yaml/badge.svg)](https://ehsanmok.github.io/uuid)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Feature-complete, zero-dependency, [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562.html)-compliant UUID library for Mojo — engineered with **32-lane branchless SIMD hex codecs**, **pure-Mojo MD5 & SHA-1**, and an **OS-seeded 8-wide SIMD ChaCha20 CSPRNG**.

All 16 UUID bytes live in a single `SIMD[DType.uint8, 16]` register. On an Intel Xeon 8488C (Mojo 1.3), `uuid v1.0.0` achieves **4.53 ns** v4 generation (**374× faster** than `v0.2.3`, **295× faster** than CPython), **4.38 ns** canonical parsing, **1.65 ns** zero-allocation 36-byte formatting, and **92.7 ns** pure-Mojo SHA-1 v5 generation.

## Features

- **Full RFC 9562 coverage**: **v1**, **v3** (MD5), **v4** (CSPRNG), **v5** (SHA-1), **v6** (sortable Gregorian + lossless v1 ↔ v6 conversion), **v7** (Unix ms + strict §6.2 Method 1 monotonicity across >4,096/ms rollover & clock rollback), **v8** (custom), **Nil**, **Max**, and all four §6.6 namespaces (`NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500`).
- **Zero external runtime dependencies**: pure Mojo + direct POSIX FFI (`getrandom(2)` on Linux with `/dev/urandom` fallback, `arc4random_buf` on macOS, `clock_gettime(CLOCK_REALTIME)`).
- **Caller-owned high-throughput generators**: `V4Generator`, `V7Generator`, `V6Generator`, `V1Generator`, and unified `Generator` backed by RFC 8439 ChaCha20 with DJB fast-key-erasure forward secrecy — zero global mutable state, lock-free, and copy/fork-safe.
- **Multi-format SIMD parsing & zero-alloc formatting**: canonical (36), compact hex (32), `{braced}` (38), case-insensitive `urn:uuid:` (45), non-raising `try_parse` / `is_valid`, compile-time `UUID.parse_comptime["..."]()`, and zero-allocation `to_ascii_bytes()` / `to_hex_bytes()` / `format_into()`.
- **First-class Mojo value traits**: `Comparable`, `Equatable`, `Hashable` (native `Dict[UUID, V]` and `Set[UUID]` keys), `Writable`, `Defaultable`, `Copyable`, `ImplicitlyCopyable`, and `Movable`, plus `to_bytes_le()` (Microsoft GUID), `to_uint128()`, and RFC 6-tuple fields.

## Quick Start

```mojo
from std.collections import Dict, Set
from uuid import (
    NAMESPACE_DNS,
    UUID,
    V4Generator,
    V7Generator,
    uuid4,
    uuid4_batch,
    uuid5,
    uuid7,
    uuid7_extract_ms,
)

def main() raises:
    # Stateless random v4 & time-ordered v7
    var id4 = uuid4()
    var id7 = uuid7()
    print("v4:", id4, "| v7:", id7, "| ms:", uuid7_extract_ms(id7))

    # High-throughput generators (4.5 ns v4, 29 ns strictly monotonic v7)
    var g4 = V4Generator()
    var g7 = V7Generator()
    print("fast v4:", g4.generate(), "| monotonic v7:", g7.generate() < g7.generate())

    # Deterministic v5 (pure-Mojo SHA-1, zero external deps)
    var det = uuid5(NAMESPACE_DNS, "www.example.com")
    print("v5:", det)  # 2ed6657d-e927-568b-95e1-2665a8aea6a2

    # Parse any of the 4 standard forms + compile-time literals
    var p = UUID.parse("urn:uuid:550e8400-e29b-41d4-a716-446655440000")
    comptime CONST_ID = UUID.parse_comptime["550e8400-e29b-41d4-a716-446655440000"]()
    print("equal:", p == CONST_ID, "| zero-alloc len:", len(p.to_ascii_bytes()))

    # Native Dict / Set keys
    var seen = Set[UUID]()
    seen.add(p)

    # Single-syscall compile-time batch
    var batch = uuid4_batch[100]()
    print("batch[0]:", batch[0])
```

## Installation

Add `uuid` from [mojo-forge](https://prefix.dev/channels/mojo-forge) to your project's `pixi.toml`:

```toml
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

Then run `pixi install`. For the latest `main` branch from git (with `preview = ["pixi-build"]`):

```toml
[dependencies]
uuid = { git = "https://github.com/ehsanmok/uuid.git", branch = "main" }
```

## Performance

Measured on Intel Xeon Platinum 8488C (Linux x86_64, Mojo 1.3.0, Python 3.10.12). Run `pixi run bench` and `python3 benchmark/bench_python.py` to reproduce:

| Operation | `uuid v0.2.3` | **`uuid v1.0.0`** | CPython 3.10 | Speedup |
|---|---:|---:|---:|---:|
| `V4Generator.generate()` *(ChaCha20 CSPRNG)* | 1,696 ns (`uuid4`) | **4.53 ns** *(221 M/s)* | 1,335 ns | **374× vs v0.2.3 · 295× vs Py** |
| `uuid4_batch[100]()` | 166,267 ns | **942 ns** *(9.4 ns/ea)* | ~133,540 ns | **176× vs v0.2.3 · 142× vs Py** |
| `uuid7_batch[100]()` *(strictly monotonic)* | — | **846 ns** *(8.5 ns/ea)* | — | — |
| `V7Generator.generate()` *(monotonic + CSPRNG)* | 94.4 ns | **29.1 ns** *(34 M/s)* | — | **3.2× vs v0.2.3** |
| `uuid3(DNS, "www.example.com")` *(pure MD5)* | — | **99.5 ns** | 2,279 ns | **23× vs Py** |
| `uuid5(DNS, "www.example.com")` *(pure SHA-1)* | — | **92.7 ns** | 2,176 ns | **23× vs Py** |
| `UUID.parse_canonical()` | 17.2 ns | **4.38 ns** *(228 M/s)* | 824 ns | **3.9× vs v0.2.3 · 188× vs Py** |
| `UUID.parse(compact_hex)` | — | **4.20 ns** *(238 M/s)* | 739 ns | **176× vs Py** |
| `UUID.to_ascii_bytes()` *(zero-alloc 36B)* | 567 ns (`String`) | **1.65 ns** *(606 M/s)* | 1,360 ns | **343× vs v0.2.3 · 824× vs Py** |
| `String(UUID)` *(heap 36B)* | 567 ns | **50.6 ns** | 1,360 ns | **11.2× vs v0.2.3 · 27× vs Py** |
| `hash(UUID)` / `==` / `<` | — | **1.95 / 0.52 / 0.73 ns** | 107 / 104 / 107 ns | **55×–199× vs Py** |

## Documentation

Full guides, Excalidraw architecture diagrams, RFC 9562 compliance tables, and API reference: **[ehsanmok.github.io/uuid](https://ehsanmok.github.io/uuid)**

## Development

```bash
pixi run tests           # run all 9 test suites (56 tests + RFC 9562 & RFC 8439 vectors)
pixi run example         # run examples/example.mojo
pixi run bench           # run full Mojo benchmark suite
pixi run format-check    # verify mojo format compliance
pixi run -e dev docs     # build + serve documentation locally with mojodoc
```

## License

[MIT](LICENSE)
