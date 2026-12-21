"""Comprehensive throughput benchmarks for the uuid v1.0.0 library.

Measures every RFC 9562 generator (v1, v3, v4, v5, v6, v7, v8), single-syscall
batches, caller-owned buffered generators, SIMD multi-format parsing, string &
zero-allocation formatting, and core value operations (`==`, `<`, `hash`,
`to_bytes_le`).

All inputs are kept in runtime variables with anti-optimization guards (`keep`,
`clobber_memory`) so the compiler cannot constant-fold away work.

Run with:

    mojo -I . benchmark/bench.mojo

or via pixi:

    pixi run bench
"""

from std.benchmark import Bench, BenchConfig, BenchId, clobber_memory, keep
from uuid import (
    NAMESPACE_DNS,
    UUID,
    V1Generator,
    V4Generator,
    V6Generator,
    V7Generator,
    uuid1,
    uuid3,
    uuid4,
    uuid4_batch,
    uuid5,
    uuid6,
    uuid7,
    uuid7_batch,
    uuid8,
)


def main() raises:
    var bench = Bench(BenchConfig(max_iters=50_000))

    # Runtime-resident inputs (prevent constant folding).
    var s_canonical = String("550e8400-e29b-41d4-a716-446655440000")
    var s_compact = String("550e8400e29b41d4a716446655440000")
    var s_braced = String("{550e8400-e29b-41d4-a716-446655440000}")
    var s_urn = String("urn:uuid:550e8400-e29b-41d4-a716-446655440000")
    var name_short = String("www.example.com")
    var u1 = UUID.parse(s_canonical)
    var u2 = UUID.parse("6ba7b810-9dad-11d1-80b4-00c04fd430c8")

    # =========================================================================
    # Stateless generation (direct OS CSPRNG / clock / pure-Mojo hash)
    # =========================================================================

    def bench_uuid1() raises {}:
        var u = uuid1()
        keep(u.bytes)

    bench.bench_function(bench_uuid1, BenchId("generate", "uuid1"))

    def bench_uuid3() raises {imm}:
        clobber_memory()
        var u = uuid3(NAMESPACE_DNS, name_short)
        keep(u.bytes)

    bench.bench_function(bench_uuid3, BenchId("generate", "uuid3_md5"))

    def bench_uuid4() raises {}:
        var u = uuid4()
        keep(u.bytes)

    bench.bench_function(bench_uuid4, BenchId("generate", "uuid4"))

    def bench_uuid5() raises {imm}:
        clobber_memory()
        var u = uuid5(NAMESPACE_DNS, name_short)
        keep(u.bytes)

    bench.bench_function(bench_uuid5, BenchId("generate", "uuid5_sha1"))

    def bench_uuid6() raises {}:
        var u = uuid6()
        keep(u.bytes)

    bench.bench_function(bench_uuid6, BenchId("generate", "uuid6"))

    def bench_uuid7() raises {}:
        var u = uuid7()
        keep(u.bytes)

    bench.bench_function(bench_uuid7, BenchId("generate", "uuid7"))

    def bench_uuid8() raises {}:
        clobber_memory()
        var u = uuid8(0x320C3D4D_C000, 0x075B, 0x10E6_152E_9F44_6D7C)
        keep(u.bytes)

    bench.bench_function(bench_uuid8, BenchId("generate", "uuid8"))

    # =========================================================================
    # Buffered generators & single-syscall batches (100x+ fast paths)
    # =========================================================================

    var v4_gen = V4Generator()

    def bench_v4_generator() raises {mut}:
        var u = v4_gen.generate()
        keep(u.bytes)

    bench.bench_function(
        bench_v4_generator, BenchId("generator", "V4Generator.generate")
    )

    var v7_gen = V7Generator()

    def bench_v7_generator() raises {mut}:
        var u = v7_gen.generate()
        keep(u.bytes)

    bench.bench_function(
        bench_v7_generator, BenchId("generator", "V7Generator.generate")
    )

    var v6_gen = V6Generator()

    def bench_v6_generator() raises {mut}:
        var u = v6_gen.generate()
        keep(u.bytes)

    bench.bench_function(
        bench_v6_generator, BenchId("generator", "V6Generator.generate")
    )

    var v1_gen = V1Generator()

    def bench_v1_generator() raises {mut}:
        var u = v1_gen.generate()
        keep(u.bytes)

    bench.bench_function(
        bench_v1_generator, BenchId("generator", "V1Generator.generate")
    )

    def bench_uuid4_batch_100() raises {}:
        clobber_memory()
        var batch = uuid4_batch[100]()
        keep(batch[99].bytes)

    bench.bench_function(
        bench_uuid4_batch_100, BenchId("batch", "uuid4_batch[100]")
    )

    def bench_uuid7_batch_100() raises {}:
        clobber_memory()
        var batch = uuid7_batch[100]()
        keep(batch[99].bytes)

    bench.bench_function(
        bench_uuid7_batch_100, BenchId("batch", "uuid7_batch[100]")
    )

    # =========================================================================
    # SIMD Parsing (all 4 RFC formats)
    # =========================================================================

    def bench_parse_canonical() raises {imm}:
        clobber_memory()
        var u = UUID.parse(s_canonical)
        keep(u.bytes)

    bench.bench_function(
        bench_parse_canonical, BenchId("parse", "UUID.parse(canonical)")
    )

    def bench_parse_canonical_strict() raises {imm}:
        clobber_memory()
        var u = UUID.parse_canonical(s_canonical)
        keep(u.bytes)

    bench.bench_function(
        bench_parse_canonical_strict,
        BenchId("parse", "UUID.parse_canonical"),
    )

    def bench_parse_compact() raises {imm}:
        clobber_memory()
        var u = UUID.parse(s_compact)
        keep(u.bytes)

    bench.bench_function(
        bench_parse_compact, BenchId("parse", "UUID.parse(compact_hex)")
    )

    def bench_parse_braced() raises {imm}:
        clobber_memory()
        var u = UUID.parse(s_braced)
        keep(u.bytes)

    bench.bench_function(
        bench_parse_braced, BenchId("parse", "UUID.parse(braced)")
    )

    def bench_parse_urn() raises {imm}:
        clobber_memory()
        var u = UUID.parse(s_urn)
        keep(u.bytes)

    bench.bench_function(bench_parse_urn, BenchId("parse", "UUID.parse(urn)"))

    # =========================================================================
    # SIMD Formatting (String & zero-allocation stack buffers)
    # =========================================================================

    def bench_format_str() raises {imm}:
        clobber_memory()
        var s = String(u1)
        keep(s.as_bytes().unsafe_ptr())

    bench.bench_function(bench_format_str, BenchId("format", "String(UUID)"))

    def bench_format_hex() raises {imm}:
        clobber_memory()
        var h = u1.to_hex()
        keep(h.as_bytes().unsafe_ptr())

    bench.bench_function(bench_format_hex, BenchId("format", "UUID.to_hex"))

    def bench_format_urn() raises {imm}:
        clobber_memory()
        var s = u1.to_urn()
        keep(s.as_bytes().unsafe_ptr())

    bench.bench_function(bench_format_urn, BenchId("format", "UUID.to_urn"))

    def bench_format_ascii_bytes() raises {imm}:
        clobber_memory()
        var buf = u1.to_ascii_bytes()
        keep(buf[35])

    bench.bench_function(
        bench_format_ascii_bytes,
        BenchId("format", "UUID.to_ascii_bytes(zero-alloc)"),
    )

    def bench_format_hex_bytes() raises {imm}:
        clobber_memory()
        var buf = u1.to_hex_bytes()
        keep(buf[31])

    bench.bench_function(
        bench_format_hex_bytes,
        BenchId("format", "UUID.to_hex_bytes(zero-alloc)"),
    )

    # =========================================================================
    # Core value operations
    # =========================================================================

    def bench_eq() raises {imm}:
        clobber_memory()
        keep(u1 == u2)

    bench.bench_function(bench_eq, BenchId("core", "UUID.__eq__"))

    def bench_lt() raises {imm}:
        clobber_memory()
        keep(u1 < u2)

    bench.bench_function(bench_lt, BenchId("core", "UUID.__lt__"))

    def bench_hash() raises {imm}:
        clobber_memory()
        keep(hash(u1))

    bench.bench_function(bench_hash, BenchId("core", "hash(UUID)"))

    def bench_to_bytes_le() raises {imm}:
        clobber_memory()
        keep(u1.to_bytes_le())

    bench.bench_function(bench_to_bytes_le, BenchId("core", "UUID.to_bytes_le"))

    print(bench)
