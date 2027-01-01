---
title: Overview
section: Getting Started
order: 0
summary: Feature-complete, zero-dependency RFC 9562 UUID library for Mojo with 32-lane SIMD hex codecs, pure-Mojo MD5/SHA-1, and an 8-wide SIMD ChaCha20 CSPRNG.
---

# uuid documentation

`uuid` is a zero-dependency, [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562.html)-compliant UUID library for Mojo. Each `UUID` lives in a single 16-byte register (`SIMD[DType.uint8, 16]`) and covers all eight standard versions (v1, v3, v4, v5, v6, v7, v8) plus Nil and Max sentinels.

On an Intel Xeon 8488C running Mojo 1.3, `uuid v1.0.0` generates cryptographically secure v4 UUIDs in 4.53 ns (~221M/s), parses canonical strings in 4.38 ns, formats 36-byte dashed ASCII with zero heap allocations in 1.65 ns, and computes pure-Mojo SHA-1 v5 UUIDs in 92.7 ns. That is up to 374x faster than `uuid v0.2.3` and 295x faster than CPython's `uuid` module. See [Architecture & SIMD Internals](architecture.md) for the module diagram, 32-lane SIMD hex pipeline, and ChaCha20 CSPRNG layout.

## Choose your starting point

| If you want to... | Start here |
|---|---|
| Install `uuid` and generate, parse, format, and hash UUIDs | [Getting Started](getting-started.md) |
| Learn the library step by step, from first ID to `Dict` keys | [Tutorial](tutorial/01-first-uuid.md) |
| Pick the right RFC 9562 version (v7, v4, v5, v6, v1, or v8) | [Choosing a UUID Version](versions.md) |
| Parse canonical, hex, braced, URN, or `comptime` strings and format without allocations | [Parsing & Formatting](parsing-and-formatting.md) |
| Read how the 32-lane SIMD hex codec, ChaCha20 CSPRNG, and pure-Mojo hashers work | [Architecture & SIMD Internals](architecture.md) |
| Inspect measured latencies against `v0.2.3` and CPython | [Benchmarks](benchmarks.md) |
| Check RFC 9562 section coverage and Appendix A/B test vectors | [RFC 9562 Compliance](rfc9562.md) |
| Browse every module, struct, and function signature | [API Reference](uuid/index.html) |

## What it provides

- All RFC 9562 versions and sentinels: `uuid1`, `uuid3` (MD5), `uuid4`, `uuid5` (SHA-1), `uuid6`, `uuid7`, `uuid8`, `UUID.nil()`, `UUID.max()`, and the four §6.6 namespaces (`NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500`).
- Pure Mojo with direct POSIX calls (`getrandom` on Linux with `/dev/urandom` fallback, `arc4random_buf` on macOS, and `clock_gettime(CLOCK_REALTIME)`), declared by [`libc`](https://github.com/magmalake/libc.mojo), its only dependency.
- Caller-owned CSPRNG generators: `V4Generator`, `V7Generator`, `V6Generator`, `V1Generator`, and unified `Generator` run an OS-seeded RFC 8439 8-wide SIMD ChaCha20 CSPRNG with DJB fast-key-erasure forward secrecy, with no global mutable state and copy-safe re-seeding.
- 32-lane branchless SIMD hex engine: vectorizes validation, nibble packing, case-insensitive decoding, and dashed 36-byte formatting across all 32 hex digits at once.
- Standard Mojo value traits: `Equatable`, `Comparable` (big-endian unsigned 128-bit ordering), `Hashable` (native `Dict[UUID, V]` and `Set[UUID]` keys), `Writable`, `Defaultable`, `Copyable`, `ImplicitlyCopyable`, and `Movable`.
- Compile-time UUIDs: `UUID.parse_comptime["550e8400-e29b-41d4-a716-446655440000"]()` evaluates at compile time with zero runtime cost.
