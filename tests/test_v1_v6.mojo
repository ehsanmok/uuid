"""Tests for UUID v1 and v6 (Gregorian time-based) generation and conversion."""

from std.testing import TestSuite, assert_equal, assert_false, assert_true
from uuid import (
    UUID,
    V1Generator,
    V6Generator,
    Variant,
    Version,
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


def test_uuid1_version_variant_and_multicast_node() raises:
    for _ in range(16):
        var u = uuid1()
        assert_equal(u.version(), Version.V1)
        assert_equal(u.variant(), Variant.RFC9562)
        assert_false(u.is_nil())
        # RFC 9562 §6.10: random node sets LSB of octet 0 of node (byte 10).
        assert_equal(Int(u.bytes[10] & 0x01), 1)
        assert_true(uuid1_extract_unix_ms(u) > 1577836800000)


def test_uuid6_version_variant_and_multicast_node() raises:
    for _ in range(16):
        var u = uuid6()
        assert_equal(u.version(), Version.V6)
        assert_equal(u.variant(), Variant.RFC9562)
        assert_false(u.is_nil())
        assert_equal(Int(u.bytes[10] & 0x01), 1)
        assert_true(uuid6_extract_unix_ms(u) > 1577836800000)


def test_v1_v6_lossless_conversion() raises:
    var v1 = uuid1(node=0x123456789ABC, use_custom_node=True)
    var v6 = uuid6_from_v1(v1)
    assert_equal(v6.version(), Version.V6)
    assert_equal(v6.variant(), Variant.RFC9562)
    assert_equal(
        uuid6_extract_timestamp_100ns(v6),
        uuid1_extract_timestamp_100ns(v1),
    )
    assert_equal(v6.clock_seq(), v1.clock_seq())
    assert_equal(v6.node(), UInt64(0x123456789ABC))
    assert_true(uuid1_from_v6(v6) == v1)


def test_v1_generator_rollback_and_same_tick() raises:
    var gen = V1Generator(node=0x9F6BDECED846, clock_seq=100)
    var a = gen.generate_at(0x1EC9414C232AB00)
    var b = gen.generate_at(0x1EC9414C232AB00)  # same tick
    var c = gen.generate_at(0x1EC9414C232AA00)  # clock rollback
    assert_true(a != b)
    assert_true(b != c)
    assert_true(a != c)
    assert_equal(b.clock_seq(), UInt16(101))
    assert_equal(c.clock_seq(), UInt16(102))


def test_v6_generator_strict_monotonicity_and_rollover() raises:
    var gen = V6Generator(node=0x9F6BDECED846, clock_seq=0x3FFE)
    var base_ts: UInt64 = 0x1EC9414C232AB00
    var prev = gen.generate_at(base_ts)
    # Generate 20 UUIDs at the exact same timestamp, crossing 0x3FFF rollover.
    for _ in range(20):
        var curr = gen.generate_at(base_ts)
        assert_true(
            prev < curr, "v6 must remain strictly increasing across rollover"
        )
        assert_true(String(prev) < String(curr))
        prev = curr

    # Also test live wall-clock generation monotonicity.
    var live = V6Generator()
    var prev_live = live.generate()
    for _ in range(200):
        var cur_live = live.generate()
        assert_true(prev_live < cur_live)
        prev_live = cur_live


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
