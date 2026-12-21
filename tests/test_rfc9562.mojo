"""Official RFC 9562 conformance test suite (Sections 5.9, 5.10, 6.6 & Appendices A/B)."""

from std.testing import TestSuite, assert_equal, assert_true
from uuid import (
    NAMESPACE_DNS,
    NAMESPACE_OID,
    NAMESPACE_URL,
    NAMESPACE_X500,
    UUID,
    Variant,
    Version,
    uuid1_extract_timestamp_100ns,
    uuid1_from_parts,
    uuid1_from_v6,
    uuid3,
    uuid5,
    uuid6_extract_timestamp_100ns,
    uuid6_from_parts,
    uuid6_from_v1,
    uuid7_extract_ms,
    uuid7_from_timestamp,
    uuid8,
    uuid8_from_bytes,
)


def test_rfc9562_nil_and_max() raises:
    # RFC 9562 §5.9 Nil UUID
    assert_equal(String(UUID.nil()), "00000000-0000-0000-0000-000000000000")
    assert_true(UUID.nil().is_nil())
    assert_equal(UUID.nil().version(), Version.NIL)

    # RFC 9562 §5.10 Max UUID
    assert_equal(String(UUID.max()), "ffffffff-ffff-ffff-ffff-ffffffffffff")
    assert_true(UUID.max().is_max())
    assert_equal(UUID.max().version(), Version.MAX)


def test_rfc9562_section_6_6_namespaces() raises:
    assert_equal(String(NAMESPACE_DNS), "6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    assert_equal(String(NAMESPACE_URL), "6ba7b811-9dad-11d1-80b4-00c04fd430c8")
    assert_equal(String(NAMESPACE_OID), "6ba7b812-9dad-11d1-80b4-00c04fd430c8")
    assert_equal(String(NAMESPACE_X500), "6ba7b814-9dad-11d1-80b4-00c04fd430c8")


def test_rfc9562_appendix_a1_uuidv1() raises:
    # Timestamp: 2022-02-22 14:22:22 GMT-5 = 0x1EC9414C232AB00 (138648505420000000)
    # clock_seq = 0x33C8, node = 0x9F6BDECED846 (multicast bit set)
    var u = uuid1_from_parts(0x1EC9414C232AB00, 0x33C8, 0x9F6BDECED846)
    assert_equal(String(u), "c232ab00-9414-11ec-b3c8-9f6bdeced846")
    assert_equal(u.version(), Version.V1)
    assert_equal(u.variant(), Variant.RFC9562)
    assert_equal(uuid1_extract_timestamp_100ns(u), UInt64(0x1EC9414C232AB00))


def test_rfc9562_appendix_a2_uuidv3() raises:
    var u = uuid3(NAMESPACE_DNS, "www.example.com")
    assert_equal(String(u), "5df41881-3aed-3515-88a7-2f4a814cf09e")
    assert_equal(u.version(), Version.V3)
    assert_equal(u.variant(), Variant.RFC9562)


def test_rfc9562_appendix_a3_uuidv4() raises:
    # Raw 16 random bytes: 919108F752D133205BACF847DB4148A8 -> stamp v4 & variant 10
    var raw = UUID.parse("919108f752d133205bacf847db4148a8").bytes
    raw[6] = (raw[6] & 0x0F) | 0x40
    raw[8] = (raw[8] & 0x3F) | 0x80
    var u = UUID(raw)
    assert_equal(String(u), "919108f7-52d1-4320-9bac-f847db4148a8")
    assert_equal(u.version(), Version.V4)
    assert_equal(u.variant(), Variant.RFC9562)


def test_rfc9562_appendix_a4_uuidv5() raises:
    var u = uuid5(NAMESPACE_DNS, "www.example.com")
    assert_equal(String(u), "2ed6657d-e927-568b-95e1-2665a8aea6a2")
    assert_equal(u.version(), Version.V5)
    assert_equal(u.variant(), Variant.RFC9562)


def test_rfc9562_appendix_a5_uuidv6() raises:
    var u = uuid6_from_parts(0x1EC9414C232AB00, 0x33C8, 0x9F6BDECED846)
    assert_equal(String(u), "1ec9414c-232a-6b00-b3c8-9f6bdeced846")
    assert_equal(u.version(), Version.V6)
    assert_equal(u.variant(), Variant.RFC9562)
    assert_equal(uuid6_extract_timestamp_100ns(u), UInt64(0x1EC9414C232AB00))

    # Cross-check lossless v1 <-> v6 conversion against Appendix A.1 and A.5.
    var a1 = UUID.parse("c232ab00-9414-11ec-b3c8-9f6bdeced846")
    assert_true(uuid6_from_v1(a1) == u)
    assert_true(uuid1_from_v6(u) == a1)


def test_rfc9562_appendix_a6_uuidv7() raises:
    # Timestamp: 0x017F22E279B0 (1645557742000), rand_a: 0xCC3, rand_b: 0x18C4DC0C0C07398F
    var u = uuid7_from_timestamp(0x017F22E279B0, 0x0CC3, 0x18C4DC0C0C07398F)
    assert_equal(String(u), "017f22e2-79b0-7cc3-98c4-dc0c0c07398f")
    assert_equal(u.version(), Version.V7)
    assert_equal(u.variant(), Variant.RFC9562)
    assert_equal(uuid7_extract_ms(u), UInt64(1645557742000))


def test_rfc9562_appendix_b1_b2_uuidv8() raises:
    # Appendix B.1: Time-based custom UUIDv8
    var b1 = uuid8(0x2489E9AD2EE2, 0x0E00, 0x0EC932D5F69181C0)
    assert_equal(String(b1), "2489e9ad-2ee2-8e00-8ec9-32d5f69181c0")
    assert_equal(b1.version(), Version.V8)
    assert_equal(b1.variant(), Variant.RFC9562)

    # Appendix B.2: Name-based custom UUIDv8 (SHA-256 prefix with version 8 + variant 10)
    var b2_raw = UUID.parse("5c146b143c520afd138a375d0df1fbf6").bytes
    var b2 = uuid8_from_bytes(b2_raw)
    assert_equal(String(b2), "5c146b14-3c52-8afd-938a-375d0df1fbf6")
    assert_equal(b2.version(), Version.V8)
    assert_equal(b2.variant(), Variant.RFC9562)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
