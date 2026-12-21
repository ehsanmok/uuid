"""Tests for UUID v7 (Unix-ms time-ordered): stateless, batch, and overflow-safe V7Generator."""

from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from uuid import (
    UUID,
    V7Generator,
    Variant,
    Version,
    uuid7,
    uuid7_batch,
    uuid7_extract_ms,
    uuid7_from_timestamp,
)


def test_uuid7_version_variant_and_timestamp() raises:
    for _ in range(32):
        var u = uuid7()
        assert_equal(u.version(), Version.V7)
        assert_equal(u.variant(), Variant.RFC9562)
        assert_false(u.is_nil())
        var ms = uuid7_extract_ms(u)
        assert_true(ms > 1577836800000, "timestamp must be after year 2020")
        assert_true(UUID.parse(String(u)) == u)


def test_uuid7_from_timestamp_roundtrip() raises:
    var ms: UInt64 = 1645557742000  # 0x017F22E279B0
    var u = uuid7_from_timestamp(ms, 0x0CC3, 0x18C4DC0C0C07398F)
    assert_equal(uuid7_extract_ms(u), ms)
    assert_equal(String(u), "017f22e2-79b0-7cc3-98c4-dc0c0c07398f")


def test_v7_generator_strict_monotonicity_across_rollover() raises:
    """Verify > 4,096 UUIDs in the exact same millisecond remain strictly increasing.

    Tests RFC 9562 §6.2 Method 1 counter rollover (advancing ms += 1 when rand_a
    exceeds 0x0FFF) and clock-rollback clamping.
    """
    var gen = V7Generator()
    var fixed_ms: UInt64 = 1700000000000
    var prev = gen.generate_at(fixed_ms)
    var seen = Set[UUID]()
    seen.add(prev)

    # 5,000 calls at the exact same ms guarantees at least one 12-bit rollover.
    for _ in range(5_000):
        var curr = gen.generate_at(fixed_ms)
        assert_true(
            prev < curr,
            "V7Generator must stay strictly increasing across rollover",
        )
        assert_true(String(prev) < String(curr))
        seen.add(curr)
        prev = curr

    assert_equal(len(seen), 5_001)
    # Timestamp must have advanced by at least 1 ms due to counter saturation.
    assert_true(uuid7_extract_ms(prev) > fixed_ms)

    # Clock rollback (going backwards by 10 seconds) must still stay strictly increasing.
    var after_rollback = gen.generate_at(fixed_ms - 10_000)
    assert_true(prev < after_rollback)
    assert_true(uuid7_extract_ms(after_rollback) >= uuid7_extract_ms(prev))


def test_v7_generator_live_wall_clock() raises:
    var gen = V7Generator()
    var prev = gen.generate()
    for _ in range(500):
        var curr = gen.generate()
        assert_true(prev < curr)
        assert_true(uuid7_extract_ms(curr) >= uuid7_extract_ms(prev))
        prev = curr


def test_uuid7_batch_strictly_monotonic() raises:
    var batch = uuid7_batch[256]()
    for i in range(256):
        assert_equal(batch[i].version(), Version.V7)
        assert_equal(batch[i].variant(), Variant.RFC9562)
        if i > 0:
            assert_true(batch[i - 1] < batch[i])
            assert_true(String(batch[i - 1]) < String(batch[i]))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
