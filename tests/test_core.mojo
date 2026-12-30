"""Tests for UUID core struct: parse (all 4 formats), format, bytes/LE/uint128/fields,
ordering (Comparable), Hashable (Dict/Set), Nil/Max, Version/Variant, and comptime parsing."""

from std.collections import Array, Dict, Set
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from uuid import (
    NAMESPACE_DNS,
    NAMESPACE_OID,
    NAMESPACE_URL,
    NAMESPACE_X500,
    UUID,
    Variant,
    Version,
)

comptime KNOWN_STR = "550e8400-e29b-41d4-a716-446655440000"
comptime KNOWN_UPPER = "550E8400-E29B-41D4-A716-446655440000"
comptime KNOWN_HEX = "550e8400e29b41d4a716446655440000"
comptime KNOWN_HEX_UPPER = "550E8400E29B41D4A716446655440000"
comptime KNOWN_BRACED = "{550e8400-e29b-41d4-a716-446655440000}"
comptime KNOWN_URN = "urn:uuid:550e8400-e29b-41d4-a716-446655440000"
comptime COMPTIME_KNOWN = UUID.parse_comptime[KNOWN_STR]()


# =============================================================================
# Parse: valid multi-format inputs
# =============================================================================


def test_parse_canonical_lowercase() raises:
    var u = UUID.parse(KNOWN_STR)
    assert_equal(Int(u.bytes[0]), 0x55)
    assert_equal(Int(u.bytes[1]), 0x0E)
    assert_equal(String(u), KNOWN_STR)


def test_parse_canonical_uppercase_and_mixed() raises:
    var u1 = UUID.parse(KNOWN_UPPER)
    var u2 = UUID.parse("550e8400-E29B-41d4-A716-446655440000")
    assert_true(u1 == u2)
    assert_equal(String(u1), KNOWN_STR)


def test_parse_compact_hex() raises:
    var u1 = UUID.parse(KNOWN_HEX)
    var u2 = UUID.parse(KNOWN_HEX_UPPER)
    assert_true(u1 == UUID.parse(KNOWN_STR))
    assert_true(u2 == u1)


def test_parse_braced() raises:
    var u = UUID.parse(KNOWN_BRACED)
    assert_true(u == UUID.parse(KNOWN_STR))
    var u_up = UUID.parse("{550E8400-E29B-41D4-A716-446655440000}")
    assert_true(u_up == u)


def test_parse_urn_case_insensitive() raises:
    var u1 = UUID.parse(KNOWN_URN)
    var u2 = UUID.parse("URN:UUID:550E8400-E29B-41D4-A716-446655440000")
    var u3 = UUID.parse("Urn:Uuid:550e8400-e29b-41d4-a716-446655440000")
    var expected = UUID.parse(KNOWN_STR)
    assert_true(u1 == expected)
    assert_true(u2 == expected)
    assert_true(u3 == expected)


def test_parse_canonical_strict() raises:
    var u = UUID.parse_canonical(KNOWN_STR)
    assert_equal(String(u), KNOWN_STR)
    var raised = False
    try:
        _ = UUID.parse_canonical(KNOWN_HEX)
    except:
        raised = True
    assert_true(raised, "parse_canonical must reject 32-char compact hex")


def test_parse_nil_and_max() raises:
    var nil_u = UUID.parse("00000000-0000-0000-0000-000000000000")
    var max_u = UUID.parse("ffffffff-ffff-ffff-ffff-ffffffffffff")
    assert_true(nil_u.is_nil())
    assert_false(nil_u.is_max())
    assert_true(max_u.is_max())
    assert_false(max_u.is_nil())
    assert_true(nil_u == UUID.nil())
    assert_true(max_u == UUID.max())
    assert_true(UUID() == UUID.nil())


def test_try_parse_and_is_valid() raises:
    assert_true(UUID.is_valid(KNOWN_STR))
    assert_true(UUID.is_valid(KNOWN_HEX))
    assert_true(UUID.is_valid(KNOWN_BRACED))
    assert_true(UUID.is_valid(KNOWN_URN))
    assert_false(UUID.is_valid("not-a-uuid"))
    assert_false(UUID.is_valid(""))

    var ok = UUID.try_parse(KNOWN_STR)
    assert_true(Bool(ok))
    assert_true(ok.value() == UUID.parse(KNOWN_STR))

    var bad = UUID.try_parse("550e8400-e29b-41d4-a716-44665544zzzz")
    assert_false(Bool(bad))


def test_parse_comptime() raises:
    assert_true(COMPTIME_KNOWN == UUID.parse(KNOWN_STR))
    assert_equal(String(COMPTIME_KNOWN), KNOWN_STR)


def test_parse_comptime_all_formats() raises:
    comptime from_hex = UUID.parse_comptime[KNOWN_HEX]()
    comptime from_braced = UUID.parse_comptime[KNOWN_BRACED]()
    comptime from_urn = UUID.parse_comptime[KNOWN_URN]()
    comptime from_upper = UUID.parse_comptime[KNOWN_UPPER]()
    assert_true(from_hex == COMPTIME_KNOWN)
    assert_true(from_braced == COMPTIME_KNOWN)
    assert_true(from_urn == COMPTIME_KNOWN)
    assert_true(from_upper == COMPTIME_KNOWN)


# =============================================================================
# Parse: invalid inputs
# =============================================================================


def _assert_parse_fails(s: String) raises:
    var raised = False
    try:
        _ = UUID.parse(s)
    except:
        raised = True
    assert_true(raised, "expected parse error for: " + s)
    assert_false(UUID.is_valid(s), "is_valid must be False for: " + s)


def test_parse_invalid_inputs() raises:
    _assert_parse_fails("")
    _assert_parse_fails("550e8400-e29b-41d4")
    _assert_parse_fails(KNOWN_STR + "0")
    _assert_parse_fails("550e840000e29b41d4a716446655440000")
    _assert_parse_fails("550e8400-e29b-41d4-a716-44665544gggg")
    _assert_parse_fails("550e8400_e29b_41d4_a716_446655440000")
    _assert_parse_fails("[550e8400-e29b-41d4-a716-446655440000]")
    _assert_parse_fails("{550e8400-e29b-41d4-a716-446655440000]")
    _assert_parse_fails("urn:xxxx:550e8400-e29b-41d4-a716-446655440000")
    _assert_parse_fails("urn:uuid;550e8400-e29b-41d4-a716-446655440000")
    _assert_parse_fails("550e8400e29b41d4a71644665544000/")
    _assert_parse_fails("550e8400e29b41d4a71644665544000:")
    _assert_parse_fails("550e8400e29b41d4a71644665544000@")
    _assert_parse_fails("550e8400e29b41d4a71644665544000`")


# =============================================================================
# Formatting (all representations + zero-alloc)
# =============================================================================


def test_formatting_all_forms() raises:
    var u = UUID.parse(KNOWN_STR)
    assert_equal(String(u), KNOWN_STR)
    assert_equal(u.to_upper(), KNOWN_UPPER)
    assert_equal(u.to_hex(), KNOWN_HEX)
    assert_equal(u.to_hex_upper(), KNOWN_HEX_UPPER)
    assert_equal(u.to_urn(), KNOWN_URN)
    assert_equal(u.to_braced(), KNOWN_BRACED)


def test_formatting_zero_alloc_buffers() raises:
    var u = UUID.parse(KNOWN_STR)
    var ascii = u.to_ascii_bytes()
    assert_equal(String(unsafe_from_utf8=Span(ascii)), KNOWN_STR)

    var ascii_up = u.to_ascii_bytes_upper()
    assert_equal(String(unsafe_from_utf8=Span(ascii_up)), KNOWN_UPPER)

    var hex = u.to_hex_bytes()
    assert_equal(String(unsafe_from_utf8=Span(hex)), KNOWN_HEX)

    var buf = Array[UInt8, 40](fill=0)
    var sp = Span(buf)
    u.format_into(sp)
    assert_equal(String(unsafe_from_utf8=Span(buf)[0:36]), KNOWN_STR)

    var small = Array[UInt8, 10](fill=0)
    var small_sp = Span(small)
    var raised = False
    try:
        u.format_into(small_sp)
    except:
        raised = True
    assert_true(raised, "format_into must reject buffer < 36 bytes")


# =============================================================================
# Binary, little-endian (GUID), UInt128, and fields
# =============================================================================


def test_bytes_and_bytes_le_roundtrip() raises:
    var u = UUID.parse("00112233-4455-6677-8899-aabbccddeeff")
    var be = u.to_bytes()
    assert_true(UUID.from_bytes(be) == u)
    assert_true(UUID.from_bytes(Span(be)) == u)

    var le = u.to_bytes_le()
    # Mixed-endian Microsoft GUID order:
    # time_low reversed (33,22,11,00), time_mid reversed (55,44),
    # time_hi reversed (77,66), bytes 8..15 unchanged.
    assert_equal(Int(le[0]), 0x33)
    assert_equal(Int(le[1]), 0x22)
    assert_equal(Int(le[2]), 0x11)
    assert_equal(Int(le[3]), 0x00)
    assert_equal(Int(le[4]), 0x55)
    assert_equal(Int(le[5]), 0x44)
    assert_equal(Int(le[6]), 0x77)
    assert_equal(Int(le[7]), 0x66)
    assert_equal(Int(le[8]), 0x88)
    assert_equal(Int(le[15]), 0xFF)

    assert_true(UUID.from_bytes_le(le) == u)
    assert_true(UUID.from_bytes_le(Span(le)) == u)


def test_uint128_roundtrip() raises:
    var u = UUID.parse(KNOWN_STR)
    var n = u.to_uint128()
    assert_true(UUID.from_uint128(n) == u)
    assert_equal(UUID.nil().to_uint128(), UInt128(0))
    assert_true(UUID.from_uint128(UInt128.max) == UUID.max())


def test_fields_roundtrip() raises:
    var u = UUID.parse("c232ab00-9414-11ec-b3c8-9f6bdeced846")
    assert_equal(u.time_low(), UInt32(0xC232AB00))
    assert_equal(u.time_mid(), UInt16(0x9414))
    assert_equal(u.time_hi_version(), UInt16(0x11EC))
    assert_equal(u.clock_seq_hi_variant(), UInt8(0xB3))
    assert_equal(u.clock_seq_low(), UInt8(0xC8))
    assert_equal(u.clock_seq(), UInt16(0x33C8))
    assert_equal(u.node(), UInt64(0x9F6BDECED846))

    var f = u.to_fields()
    var rebuilt = UUID.from_fields(f[0], f[1], f[2], f[3], f[4], f[5])
    assert_true(rebuilt == u)

    var raised = False
    try:
        _ = UUID.from_fields(0, 0, 0, 0, 0, UInt64(1) << 48)
    except:
        raised = True
    assert_true(raised, "from_fields must reject node >= 2^48")


# =============================================================================
# Version, Variant, Comparable, Hashable (Dict & Set)
# =============================================================================


def test_version_and_variant_classification() raises:
    var u = UUID.parse(KNOWN_STR)
    assert_equal(u.version(), Version.V4)
    assert_equal(u.variant(), Variant.RFC9562)
    assert_true(u.is_rfc9562())

    # NCS: 0xxx
    var ncs = UUID.parse("00000000-0000-0000-7000-000000000000")
    assert_equal(ncs.variant(), Variant.NCS)
    assert_false(ncs.is_rfc9562())

    # Microsoft: 110x
    var ms = UUID.parse("00000000-0000-0000-c000-000000000000")
    assert_equal(ms.variant(), Variant.MICROSOFT)
    assert_false(ms.is_rfc9562())

    # Future: 111x
    var fut = UUID.parse("00000000-0000-0000-e000-000000000000")
    assert_equal(fut.variant(), Variant.FUTURE)
    assert_false(fut.is_rfc9562())


def test_comparable_ordering() raises:
    var a = UUID.nil()
    var b = UUID.parse("00000000-0000-0000-0000-000000000001")
    var c = UUID.parse("00000001-0000-0000-0000-000000000000")
    var d = UUID.max()

    assert_true(a < b)
    assert_true(b < c)
    assert_true(c < d)
    assert_true(a <= a)
    assert_true(d >= c)
    assert_true(d > a)
    assert_false(b < a)
    assert_false(a < a)


def test_hashable_in_dict_and_set() raises:
    var a = UUID.parse(KNOWN_STR)
    var b = UUID.parse(KNOWN_UPPER)
    var c = NAMESPACE_DNS

    assert_equal(hash(a), hash(b))
    assert_false(hash(a) == hash(c))

    var d = Dict[UUID, Int]()
    d[a] = 42
    d[c] = 99
    assert_equal(d[b], 42)
    assert_equal(d[NAMESPACE_DNS], 99)

    var s = Set[UUID]()
    s.add(a)
    s.add(b)
    s.add(NAMESPACE_URL)
    s.add(NAMESPACE_OID)
    s.add(NAMESPACE_X500)
    assert_equal(len(s), 4)
    assert_true(b in s)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
