"""Tests for UUID v4 (random) generation: stateless, single-syscall batch, and V4Generator."""

from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from uuid import UUID, V4Generator, Variant, Version, uuid4, uuid4_batch
from uuid._platform import chacha20_block_rfc8439


def test_chacha20_rfc8439_section_2_3_2_vector() raises:
    """Verify our ChaCha20 primitive against RFC 8439 §2.3.2 test vector."""
    var key = SIMD[DType.uint32, 8](
        0x03020100,
        0x07060504,
        0x0B0A0908,
        0x0F0E0D0C,
        0x13121110,
        0x17161514,
        0x1B1A1918,
        0x1F1E1D1C,
    )
    var out = chacha20_block_rfc8439(key, 1, 0x09000000, 0x4A000000, 0x00000000)
    assert_equal(out[0], UInt32(0xE4E7F110))
    assert_equal(out[1], UInt32(0x15593BD1))
    assert_equal(out[2], UInt32(0x1FDD0F50))
    assert_equal(out[3], UInt32(0xC47120A3))
    assert_equal(out[4], UInt32(0xC7F4D1C7))
    assert_equal(out[5], UInt32(0x0368C033))
    assert_equal(out[6], UInt32(0x9AAA2204))
    assert_equal(out[7], UInt32(0x4E6CD4C3))
    assert_equal(out[8], UInt32(0x466482D2))
    assert_equal(out[9], UInt32(0x09AA9F07))
    assert_equal(out[10], UInt32(0x05D7C214))
    assert_equal(out[11], UInt32(0xA2028BD9))
    assert_equal(out[12], UInt32(0xD19C12B5))
    assert_equal(out[13], UInt32(0xB94E16DE))
    assert_equal(out[14], UInt32(0xE883D0CB))
    assert_equal(out[15], UInt32(0x4E3C50A2))


def test_uuid4_version_and_variant() raises:
    for _ in range(64):
        var u = uuid4()
        assert_equal(u.version(), Version.V4)
        assert_equal(u.variant(), Variant.RFC9562)
        assert_true(u.is_rfc9562())
        assert_false(u.is_nil())
        assert_false(u.is_max())


def test_uuid4_format_and_roundtrip() raises:
    var u = uuid4()
    var s = String(u)
    assert_equal(s.byte_length(), 36)
    var b = s.as_bytes()
    assert_equal(Int(b[8]), 45)
    assert_equal(Int(b[13]), 45)
    assert_equal(Int(b[14]), ord("4"))
    assert_equal(Int(b[18]), 45)
    var vc = b[19]
    assert_true(vc == 56 or vc == 57 or vc == 97 or vc == 98)
    assert_equal(Int(b[23]), 45)
    assert_true(UUID.parse(s) == u)


def test_uuid4_uniqueness_and_entropy() raises:
    var seen = Set[UUID]()
    var or_acc = SIMD[DType.uint8, 16](0)
    var and_acc = SIMD[DType.uint8, 16](0xFF)
    for _ in range(2_000):
        var u = uuid4()
        seen.add(u)
        or_acc |= u.bytes
        and_acc &= u.bytes
    assert_equal(len(seen), 2_000)
    # Every random byte position (except fixed version/variant bits) should see both 0 and 1.
    assert_equal(Int(or_acc[0]), 0xFF)
    assert_equal(Int(and_acc[0]), 0x00)
    assert_equal(Int(or_acc[15]), 0xFF)
    assert_equal(Int(and_acc[15]), 0x00)


def test_uuid4_batch() raises:
    var b1 = uuid4_batch[1]()
    assert_equal(b1[0].version(), Version.V4)

    var b100 = uuid4_batch[100]()
    var seen = Set[UUID]()
    for i in range(100):
        assert_equal(b100[i].version(), Version.V4)
        assert_equal(b100[i].variant(), Variant.RFC9562)
        seen.add(b100[i])
    assert_equal(len(seen), 100)


def test_v4_generator_high_volume_and_copy_isolation() raises:
    var gen = V4Generator()
    var seen = Set[UUID]()
    # 1,000 draws spans 4 full 4 KiB EntropyPool refills.
    for _ in range(1_000):
        var u = gen.generate()
        assert_equal(u.version(), Version.V4)
        assert_equal(u.variant(), Variant.RFC9562)
        seen.add(u)
    assert_equal(len(seen), 1_000)

    # Copying a V4Generator must never replay buffered random bytes.
    var copy_gen = gen.copy()
    assert_true(gen.generate() != copy_gen.generate())

    var batch = gen.generate_batch[64]()
    for i in range(64):
        assert_equal(batch[i].version(), Version.V4)
        seen.add(batch[i])
    assert_equal(len(seen), 1_064)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
