---
title: Architecture & SIMD Internals
section: Reference
order: 4
summary: Deep dive into UUID's 16-byte SIMD register layout, 32-lane branchless hex codec, OS-seeded 8-wide SIMD ChaCha20 CSPRNG, and pure-Mojo single-block MD5/SHA-1 hashers.
---

# Architecture & SIMD Internals

`uuid v1.0.0` is designed around three principles: **zero external runtime dependencies**, **16-byte register-resident values**, and **branchless SIMD data paths** from end to end.

![uuid v1.0.0 architecture overview](diagrams/architecture-overview.excalidraw.svg)

## Module layout

| Module | Visibility | Responsibility |
|---|---|---|
| `uuid/__init__.mojo` | Public | Flat re-exports of the complete public API |
| `uuid/core.mojo` | Public | `UUID` struct, `Version`, `Variant`, RFC §6.6 namespaces, parsing, formatting, binary/field conversions, `Comparable`, `Hashable` |
| `uuid/simd_hex.mojo` | Public | 32-lane branchless SIMD hex encode/decode, dashed 36-byte packer, canonical parser |
| `uuid/v4.mojo` | Public | `uuid4()`, `uuid4_batch[N]()`, `V4Generator` |
| `uuid/v7.mojo` | Public | `uuid7()`, `uuid7_batch[N]()`, `uuid7_from_timestamp()`, `uuid7_extract_ms()`, `V7Generator` |
| `uuid/v3_v5.mojo` | Public | `uuid3()`, `uuid3_bytes()`, `uuid5()`, `uuid5_bytes()` |
| `uuid/v1_v6.mojo` | Public | `uuid1()`, `V1Generator`, `uuid6()`, `V6Generator`, timestamp extractors, `uuid6_from_v1()` / `uuid1_from_v6()` |
| `uuid/v8.mojo` | Public | `uuid8()`, `uuid8_from_bytes()` |
| `uuid/generator.mojo` | Public | Unified `Generator` owning a single `EntropyPool` + v1/v6/v7 state |
| `uuid/_platform.mojo` | Internal | `clock_gettime`, `getrandom`/`arc4random_buf`, 8-wide SIMD RFC 8439 ChaCha20 `EntropyPool` |
| `uuid/_hash.mojo` | Internal | Pure-Mojo zero-allocation MD5 (RFC 1321) and SHA-1 (FIPS 180-4) |

## 16-byte register-resident `UUID`

`UUID` stores a single field: `var bytes: SIMD[DType.uint8, 16]`. It fits inside one XMM/NEON register with zero heap indirection:

- **Equality (`==` / `!=`)**: compiles to a single 128-bit vector compare (**0.52 ns**).
- **Ordering (`<`, `<=`, `>`, `>=`)**: bitcasts to `SIMD[DType.uint64, 2]`, byte-swaps both 64-bit halves to big-endian with hardware `bswap`, and compares high then low (**0.73 ns**).
- **Hashing (`Hashable`)**: feeds `bitcast[DType.uint64, 2](self.bytes)` directly to Mojo's standard `Hasher` via `_update_with_simd` (**1.95 ns**).
- **Microsoft GUID byte swap (`to_bytes_le` / `from_bytes_le`)**: a single compile-time 16-byte `shuffle[3,2,1,0, 5,4, 7,6, 8,9,10,11,12,13,14,15]()` (`pshufb` on x86 / `tbl` on ARM64, **0.32 ns**).

## 32-lane branchless SIMD hex engine

![32-lane branchless SIMD hex codec](diagrams/simd-hex-pipeline.excalidraw.svg)

### Encoding & dash insertion (`1.65 ns` zero-alloc)

1. Split `bytes: SIMD[DType.uint8, 16]` into `hi = bytes >> 4` and `lo = bytes & 0x0F`.
2. Convert both 16-lane nibble vectors to ASCII branchlessly using a single SIMD `select` (zero multiplies, zero lookup tables):
   `ascii = nibble + 48 + select(nibble > 9, 39, 0)` (or `7` for uppercase).
3. Interleave `hi` and `lo` into `hex32: SIMD[DType.uint8, 32]`.
4. Pack all 32 hex bytes + 4 `'-'` (ASCII `45`) bytes into 36 bytes using two compile-time 16-byte shuffles and three vector stores — zero loops, zero per-character `chr()` calls.

### Parsing & validation (`4.38 ns` canonical / `4.20 ns` compact)

1. For canonical 36-byte input, perform **three overlapping 16-byte SIMD loads** at offsets `0`, `16`, and `20`.
2. Check all four dash positions (`8, 13, 18, 23`) directly from the loaded vector lanes.
3. Gather the 32 hex characters into a single `SIMD[DType.uint8, 32]` via two compile-time shuffles.
4. Validate all 32 characters simultaneously using branchless ASCII range masks:
   - `is_digit = (c >= '0') & (c <= '9')`
   - `lower = c | 0x20` (folds `'A'..'F'` onto `'a'..'f'` in one bitwise OR!)
   - `is_alpha = (lower >= 'a') & (lower <= 'f')`
   - Valid iff `(is_digit | is_alpha).reduce_and()` is `True`.
5. Convert nibbles (`select(is_digit, c - '0', lower - 'a' + 10)`) and deinterleave/pack `(hi << 4) | lo` into `SIMD[DType.uint8, 16]`.

Because every operation uses standard SIMD shuffles (avoiding LLVM-only intrinsics), the exact same decoder runs at **compile time** for `UUID.parse_comptime[...]()` as well as at runtime.

## OS entropy & 8-wide SIMD ChaCha20 CSPRNG

Stateless `uuid4()` reads 16 bytes directly from the OS kernel CSPRNG (`getrandom(2)` on Linux with `/dev/urandom` fallback; `arc4random_buf` on macOS).

For high-throughput generation (`V4Generator`, `V7Generator`, `V6Generator`, `V1Generator`, `Generator`, and batches with `N > 4`), `EntropyPool` implements a **caller-owned RFC 8439 20-round ChaCha20 CSPRNG with DJB fast-key-erasure**:

- **Seeding**: lazily reads 48 bytes (256-bit key + 128-bit nonce) from the OS CSPRNG on first draw.
- **8-wide SIMD refill**: runs 8 independent ChaCha20 blocks in parallel (`SIMD[DType.uint32, 8]`, 20 rounds) to produce 512 keystream bytes in one shot.
- **Forward secrecy (fast key erasure)**: the first 32 output bytes immediately overwrite the 256-bit key and increment the nonce, leaving 480 bytes (30 UUIDs) of forward-secret output per refill. Even a memory dump cannot reconstruct previously emitted UUIDs.
- **Copy & thread safety**: there is **zero global mutable state**; copying any generator resets `_seeded = False` so copies independently seed from the OS CSPRNG and never replay buffered entropy.
- **Verified**: tested bit-for-bit against the official RFC 8439 §2.3.2 ChaCha20 test vector.

## Pure-Mojo MD5 & SHA-1

`uuid/_hash.mojo` implements RFC 1321 MD5 and FIPS 180-4 SHA-1 in pure Mojo with zero heap allocations:

- **Single-block fast path**: when `len(name) <= 39`, `namespace (16 B) + name (<= 39 B) + 0x80 (1 B) + bit_len (8 B)` fits in a single 64-byte compression block — no streaming loop or heap buffer needed.
- **SIMD word loading & unrolled rounds**: SHA-1 loads all 16 big-endian message words in a single `byte_swap(bitcast[DType.uint32, 16](...))` vector load and unrolls all 80 rounds at compile time via `comptime for`, achieving **92.7 ns** for `uuid5` and **99.5 ns** for `uuid3` — nearly **2× faster** than external-dependency alternatives.
