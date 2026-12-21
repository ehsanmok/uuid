"""Comprehensive usage showcase for uuid v1.0.0 (full RFC 9562).

Demonstrates all RFC 9562 UUID versions (v1, v3, v4, v5, v6, v7, v8),
Nil & Max sentinels, high-throughput generators and batches, multi-format
parsing, zero-allocation formatting, binary/UInt128 conversions, ordering,
and Dict/Set hashing.

Run with:

    mojo -I . examples/example.mojo

or via pixi:

    pixi run example
"""

from std.collections import Array, Dict, Set
from uuid import (
    Generator,
    NAMESPACE_DNS,
    NAMESPACE_URL,
    UUID,
    V4Generator,
    V7Generator,
    uuid1,
    uuid1_from_v6,
    uuid3,
    uuid4,
    uuid4_batch,
    uuid5,
    uuid6,
    uuid6_from_v1,
    uuid7,
    uuid7_batch,
    uuid7_extract_ms,
    uuid8,
)


def section(name: String):
    print("\n--- " + name + " ---")


def demo_versions() raises:
    section("All RFC 9562 versions (v1, v3, v4, v5, v6, v7, v8)")

    var u1 = uuid1()
    var u3 = uuid3(NAMESPACE_DNS, "www.example.com")
    var u4 = uuid4()
    var u5 = uuid5(NAMESPACE_DNS, "www.example.com")
    var u6 = uuid6()
    var u7 = uuid7()
    var u8 = uuid8(0x320C3D4D_C000, 0x075B, 0x10E6_152E_9F44_6D7C)

    print("v1 (Gregorian):  ", u1)
    print("v3 (MD5):        ", u3)
    print("v4 (Random):     ", u4)
    print("v5 (SHA-1):      ", u5)
    print("v6 (Sortable v1):", u6)
    print("v7 (Unix ms):    ", u7, " ms =", uuid7_extract_ms(u7))
    print("v8 (Custom):     ", u8)

    # Lossless v1 <-> v6 conversion
    var converted = uuid6_from_v1(u1)
    print("v1 -> v6 -> v1 ok:", uuid1_from_v6(converted) == u1)


def demo_generators_and_batches() raises:
    section("High-throughput generators & single-syscall batches")

    var v4_gen = V4Generator()
    var v7_gen = V7Generator()
    print("V4Generator: ", v4_gen.generate())
    var a = v7_gen.generate()
    var b = v7_gen.generate()
    print("V7Generator: ", a, "<", b, "->", a < b)

    var unified = Generator()
    print(
        "Generator.v5:",
        unified.v5(NAMESPACE_URL, "https://github.com/ehsanmok/uuid"),
    )

    var batch4 = uuid4_batch[4]()
    var batch7 = uuid7_batch[4]()
    print("uuid4_batch[4]:", batch4[0], "...", batch4[3])
    print(
        "uuid7_batch[4]:",
        batch7[0],
        "<",
        batch7[3],
        "->",
        batch7[0] < batch7[3],
    )


def demo_parsing_and_formatting() raises:
    section("Multi-format SIMD parsing & zero-alloc formatting")

    var p1 = UUID.parse("550e8400-e29b-41d4-a716-446655440000")
    var p2 = UUID.parse("550e8400e29b41d4a716446655440000")
    var p3 = UUID.parse("{550E8400-E29B-41D4-A716-446655440000}")
    var p4 = UUID.parse("URN:UUID:550e8400-e29b-41d4-a716-446655440000")
    print("All 4 forms equal:", p1 == p2 and p2 == p3 and p3 == p4)

    comptime COMPTIME_ID = UUID.parse_comptime[
        "550e8400-e29b-41d4-a716-446655440000"
    ]()
    print("Comptime parse ok:", COMPTIME_ID == p1)
    print("try_parse invalid:", Bool(UUID.try_parse("not-a-uuid")))

    print("canonical:", p1)
    print("upper:    ", p1.to_upper())
    print("hex:      ", p1.to_hex())
    print("braced:   ", p1.to_braced())
    print("urn:      ", p1.to_urn())

    # Zero-allocation formatting into a stack buffer
    var stack_buf = p1.to_ascii_bytes()
    var scratch = Array[UInt8, 36](fill=0)
    var scratch_span = Span(scratch)
    p1.format_into(scratch_span)
    print(
        "zero-alloc len:", len(stack_buf), "match:", stack_buf[0] == scratch[0]
    )


def demo_collections_and_sentinels() raises:
    section("Nil/Max sentinels, binary conversions, Dict & Set")

    print("Nil:", UUID.nil(), "is_nil:", UUID.nil().is_nil())
    print("Max:", UUID.max(), "is_max:", UUID.max().is_max())
    print("Nil < Max:", UUID.nil() < UUID.max())

    var u = uuid7()
    var le = u.to_bytes_le()
    var n = u.to_uint128()
    print(
        "Binary round-trips ok:",
        UUID.from_bytes_le(Span(le)) == u and UUID.from_uint128(n) == u,
    )

    var seen = Set[UUID]()
    var labels = Dict[UUID, String]()
    seen.add(u)
    labels[u] = "primary-key"
    print("In Set:", u in seen, "| Dict value:", labels[u])


def main() raises:
    print("=" * 64)
    print("uuid v1.0.0 — RFC 9562 Mojo Showcase")
    print("=" * 64)

    demo_versions()
    demo_generators_and_batches()
    demo_parsing_and_formatting()
    demo_collections_and_sentinels()

    print("\n" + "=" * 64)
    print("All examples completed successfully.")
    print("=" * 64)
