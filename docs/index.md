---
title: Overview
section: Getting Started
order: 0
summary: Feature-complete, zero-dependency RFC 9562 UUID library for Mojo with 32-lane SIMD hex codecs, pure-Mojo MD5/SHA-1, and an 8-wide SIMD ChaCha20 CSPRNG.
---

# uuid documentation

`uuid` is a zero-dependency, [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562.html)-compliant UUID library for Mojo. Every `UUID` is stored directly in a single 16-byte register (`SIMD[DType.uint8, 16]`) and supports all eight standard versions (**v1, v3, v4, v5, v6, v7, v8**) plus **Nil** and **Max** sentinels.

On an Intel Xeon 8488C running Mojo 1.3, `uuid v1.0.0` generates cryptographically secure v4 UUIDs in **4.53 ns** (~221M/s), parses canonical strings in **4.38 ns**, formats 36-byte dashed ASCII with zero heap allocations in **1.65 ns**, and computes pure-Mojo SHA-1 v5 UUIDs in **92.7 ns** — up to **374× faster** than `uuid v0.2.3` and **295× faster** than CPython's `uuid` module. See the [Architecture & SIMD Internals](architecture.md) page for the full module diagram, 32-lane SIMD hex pipeline, and ChaCha20 CSPRNG design.

## Choose your starting point

| If you want to... | Start here |
|---|---|
| Install `uuid` and generate, parse, format, and hash UUIDs in 2 minutes | [Getting Started](getting-started.md) |
| Pick the right RFC 9562 version (v7 vs v4 vs v5 vs v6/v1/v8) | [Choosing a UUID Version](versions.md) |
| Parse canonical, hex, braced, URN, or `comptime` strings & zero-alloc format | [Parsing & Formatting](parsing-and-formatting.md) |
| Understand the 32-lane SIMD hex codec, ChaCha20 CSPRNG, and pure-Mojo hashers | [Architecture & SIMD Internals](architecture.md) |
| Inspect measured latencies vs `v0.2.3`, CPython, and other Mojo libraries | [Benchmarks](benchmarks.md) |
| Verify RFC 9562 section-by-section coverage and Appendix A/B test vectors | [RFC 9562 Compliance](rfc9562.md) |
| Browse every module, struct, and function signature | [API Reference](uuid/index.html) |

## Feature highlights

- **All RFC 9562 versions**: `uuid1`, `uuid3` (MD5), `uuid4`, `uuid5` (SHA-1), `uuid6`, `uuid7`, `uuid8`, plus `UUID.nil()`, `UUID.max()`, and all four §6.6 namespaces (`NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500`).
- **Zero external runtime dependencies**: pure Mojo + direct POSIX `libc` FFI (`getrandom` on Linux with `/dev/urandom` fallback, `arc4random_buf` on macOS, `clock_gettime(CLOCK_REALTIME)`).
- **Cryptographically secure high-throughput generators**: caller-owned `V4Generator`, `V7Generator`, `V6Generator`, `V1Generator`, and unified `Generator` backed by an OS-seeded RFC 8439 8-wide SIMD ChaCha20 CSPRNG with DJB fast-key-erasure forward secrecy — zero global mutable state, lock-free, and copy-safe.
- **32-lane branchless SIMD hex engine**: vectorizes validation, nibble packing, case-insensitive decoding, and dashed 36-byte formatting across all 32 hex digits simultaneously.
- **First-class Mojo value semantics**: implements `Equatable`, `Comparable` (big-endian unsigned 128-bit ordering), `Hashable` (native `Dict[UUID, V]` and `Set[UUID]` keys), `Writable`, `Defaultable`, `Copyable`, `ImplicitlyCopyable`, and `Movable`.
- **Compile-time UUIDs**: evaluate `UUID.parse_comptime["550e8400-e29b-41d4-a716-446655440000"]()` at compile time with zero runtime cost.
