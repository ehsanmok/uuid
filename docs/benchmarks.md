---
title: Benchmarks
section: Reference
order: 5
summary: Measured v1.0.0 throughput and latency benchmarks on Intel Xeon 8488C compared against uuid v0.2.3, CPython stdlib uuid, and other Mojo UUID libraries.
---

# Benchmarks

All benchmarks below were measured on the same host (**Intel Xeon Platinum 8488C**, Linux x86_64, **Mojo 1.3.0**, **Python 3.10.12**) using runtime-resident inputs and `std.benchmark` anti-optimization guards (`keep` and `clobber_memory`).

Reproduce on your own machine:

```bash
pixi run bench
python3 benchmark/bench_python.py
```

## Headline speedups: `v0.2.3` → `v1.0.0`

| Operation | `uuid v0.2.3` | **`uuid v1.0.0`** | Speedup |
|---|---:|---:|---:|
| Random v4 generation (`V4Generator.generate` vs `uuid4`) | 1,696 ns | **4.53 ns** | **374× faster** |
| Zero-alloc 36B dashed format (`to_ascii_bytes` vs `String`) | 567 ns | **1.65 ns** | **343× faster** |
| Zero-alloc 32B hex format (`to_hex_bytes` vs `to_hex`) | 418 ns | **1.88 ns** | **222× faster** |
| Batch v4 (`uuid4_batch[100]`) | 166,267 ns | **942 ns** (9.4 ns/UUID) | **176× faster** |
| Heap-allocated `String(UUID)` | 567 ns | **50.6 ns** | **11.2× faster** |
| Heap-allocated `UUID.to_hex()` | 418 ns | **44.1 ns** | **9.5× faster** |
| Stateless `uuid4()` (direct OS CSPRNG) | 1,696 ns | **257.8 ns** | **6.6× faster** |
| Canonical parse (`UUID.parse_canonical`) | 17.2 ns | **4.38 ns** | **3.9× faster** |
| Monotonic v7 (`V7Generator.generate` vs v0.2.3 `uuid7`) | 94.4 ns *(unseeded)* | **29.1 ns** *(CSPRNG + rollover-safe)* | **3.2× faster** |

## Complete `uuid v1.0.0` benchmark table vs CPython 3.10

| Category | Operation | **`uuid v1.0.0` (Mojo)** | Throughput | CPython 3.10 `uuid` | Speedup vs CPython |
|---|---|---:|---:|---:|---:|
| **Generate** | `V4Generator.generate()` | **4.53 ns** | **221 M/s** | 1,335.4 ns (`uuid4`) | **295×** |
| | `uuid4_batch[100]()` | **941.6 ns** *(9.4 ns/ea)* | **106 M/s** | ~133,540 ns | **142×** |
| | `uuid7_batch[100]()` | **846.3 ns** *(8.5 ns/ea)* | **118 M/s** | — | — |
| | `V7Generator.generate()` | **29.1 ns** | **34.4 M/s** | — | — |
| | `V6Generator.generate()` | **28.4 ns** | **35.2 M/s** | — | — |
| | `V1Generator.generate()` | **29.6 ns** | **33.8 M/s** | 5,307.7 ns (`uuid1`) | **179×** |
| | `uuid3(DNS, "www.example.com")` | **99.5 ns** | **10.0 M/s** | 2,278.7 ns | **22.9×** |
| | `uuid5(DNS, "www.example.com")` | **92.7 ns** | **10.8 M/s** | 2,176.2 ns | **23.5×** |
| | `uuid8(a, b, c)` | **0.28 ns** | **3.5 G/s** | — | — |
| | `uuid4()` *(direct OS syscall)* | **257.8 ns** | **3.9 M/s** | 1,335.4 ns | **5.2×** |
| | `uuid7()` *(direct OS syscall)* | **285.5 ns** | **3.5 M/s** | — | — |
| **Parse** | `UUID.parse(compact_hex)` | **4.20 ns** | **238 M/s** | 739.4 ns | **176×** |
| | `UUID.parse_canonical()` | **4.38 ns** | **228 M/s** | 823.8 ns | **188×** |
| | `UUID.parse(canonical)` | **5.34 ns** | **187 M/s** | 823.8 ns | **154×** |
| | `UUID.parse(braced)` | **5.49 ns** | **182 M/s** | — | — |
| | `UUID.parse(urn)` | **5.63 ns** | **178 M/s** | 951.1 ns | **169×** |
| **Format** | `UUID.to_ascii_bytes()` *(zero-alloc)* | **1.65 ns** | **606 M/s** | 1,359.6 ns (`str`) | **824×** |
| | `UUID.to_hex_bytes()` *(zero-alloc)* | **1.88 ns** | **532 M/s** | 277.5 ns (`.hex`) | **148×** |
| | `UUID.to_urn()` | **43.7 ns** | **22.9 M/s** | 660.5 ns (`.urn`) | **15.1×** |
| | `UUID.to_hex()` | **44.1 ns** | **22.7 M/s** | 277.5 ns (`.hex`) | **6.3×** |
| | `String(UUID)` | **50.6 ns** | **19.8 M/s** | 1,359.6 ns (`str`) | **26.9×** |
| **Core** | `UUID.to_bytes_le()` | **0.32 ns** | **3.1 G/s** | — | — |
| | `UUID.__eq__` | **0.52 ns** | **1.9 G/s** | 103.7 ns | **199×** |
| | `UUID.__lt__` | **0.73 ns** | **1.4 G/s** | 107.4 ns | **147×** |
| | `hash(UUID)` | **1.95 ns** | **513 M/s** | 107.4 ns | **55×** |

## Comparison with other Mojo UUID libraries

| Operation | **`ehsanmok/uuid v1.0.0`** | `amarbaro/mojo-uuid` *(published README)* | Advantage |
|---|---:|---:|---|
| Runtime dependencies | **0 (pure Mojo)** | Requires `mojo-hashlib` | Zero deps |
| OS support | **Linux + macOS** | Linux only | Cross-platform |
| RFC 9562 versions | **v1, v3, v4, v5, v6, v7, v8, Nil, Max** | v3–v8 (no v1) | Full RFC 9562 |
| v4 generator | **4.53 ns** *(ChaCha20 CSPRNG)* | 35 ns | **7.7× faster** |
| v7 generator | **29.1 ns** | 46 ns | **1.6× faster** |
| v3 (MD5) | **99.5 ns** | 183 ns | **1.8× faster** |
| v5 (SHA-1) | **92.7 ns** | 171 ns | **1.8× faster** |
| Parse canonical (36B) | **4.38 ns** | 9.3 ns | **2.1× faster** |
| Parse compact hex (32B) | **4.20 ns** | 6.3 ns | **1.5× faster** |
| Zero-alloc 36B format | **1.65 ns** | — | Zero heap allocs |

> **Why `String(UUID)` is ~50 ns while `to_ascii_bytes()` is 1.65 ns**: a 36-byte `String` exceeds Mojo's 23-byte inline SSO threshold, so `String(UUID)` pays glibc `malloc`/`free` (~45 ns) on top of the 1.65 ns SIMD encoder. Use `to_ascii_bytes()`, `to_hex_bytes()`, or `format_into(buf)` whenever you already have a destination buffer.
