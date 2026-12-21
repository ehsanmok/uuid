"""Tests for UUID v3 (MD5) and v5 (SHA-1) plus RFC 1321 / FIPS 180-4 hash vectors."""

from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from uuid import (
    NAMESPACE_DNS,
    NAMESPACE_OID,
    NAMESPACE_URL,
    NAMESPACE_X500,
    UUID,
    Variant,
    Version,
    uuid3,
    uuid5,
)
from uuid._hash import md5_bytes, sha1_bytes
from uuid.simd_hex import hex_encode_16


def _bytes_to_hex(span: Span[UInt8, _]) -> String:
    var digits = "0123456789abcdef".as_bytes()
    var out = List[UInt8](capacity=len(span) * 2)
    for i in range(len(span)):
        var b = span[i]
        out.append(digits[Int(b >> 4)])
        out.append(digits[Int(b & 0x0F)])
    return String(unsafe_from_utf8=Span(out))


def test_md5_rfc1321_vectors() raises:
    var cases = List[Tuple[String, String]]()
    cases.append(("", "d41d8cd98f00b204e9800998ecf8427e"))
    cases.append(("a", "0cc175b9c0f1b6a831c399e269772661"))
    cases.append(("abc", "900150983cd24fb0d6963f7d28e17f72"))
    cases.append(("message digest", "f96b697d7cb7938d525a2f31aaf161d0"))
    cases.append(
        ("abcdefghijklmnopqrstuvwxyz", "c3fcd3d76192e4007dfb496cca67e13b")
    )
    cases.append(
        (
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789",
            "d174ab98d277d9f5a5611c2c9f419d9f",
        )
    )
    cases.append(
        (
            "12345678901234567890123456789012345678901234567890123456789012345678901234567890",
            "57edf4a22be3c955ac49da2e2107b67a",
        )
    )
    for i in range(len(cases)):
        var d = md5_bytes(cases[i][0].as_bytes())
        var enc = hex_encode_16(d)
        var arr = Array[UInt8, 32](uninitialized=True)
        arr.unsafe_ptr().unsafe_store[width=32, alignment=1](0, enc)
        assert_equal(String(unsafe_from_utf8=Span(arr)), cases[i][1])


def test_sha1_fips180_4_vectors() raises:
    var d0 = sha1_bytes("".as_bytes())
    assert_equal(
        _bytes_to_hex(Span(d0)), "da39a3ee5e6b4b0d3255bfef95601890afd80709"
    )

    var d1 = sha1_bytes("abc".as_bytes())
    assert_equal(
        _bytes_to_hex(Span(d1)), "a9993e364706816aba3e25717850c26c9cd0d89d"
    )

    var d2 = sha1_bytes(
        "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".as_bytes()
    )
    assert_equal(
        _bytes_to_hex(Span(d2)), "84983e441c3bd26ebaae4aa1f95129e5e54670f1"
    )


def test_uuid3_known_vectors() raises:
    # RFC 9562 Appendix A.2
    var rfc = uuid3(NAMESPACE_DNS, "www.example.com")
    assert_equal(String(rfc), "5df41881-3aed-3515-88a7-2f4a814cf09e")
    assert_equal(rfc.version(), Version.V3)
    assert_equal(rfc.variant(), Variant.RFC9562)

    # CPython uuid.uuid3(uuid.NAMESPACE_DNS, "python.org")
    var py = uuid3(NAMESPACE_DNS, "python.org")
    assert_equal(String(py), "6fa459ea-ee8a-3ca4-894e-db77e160355e")

    # Empty name
    var empty = uuid3(NAMESPACE_URL, "")
    assert_equal(empty.version(), Version.V3)
    assert_equal(empty.variant(), Variant.RFC9562)


def test_uuid5_known_vectors() raises:
    # RFC 9562 Appendix A.4
    var rfc = uuid5(NAMESPACE_DNS, "www.example.com")
    assert_equal(String(rfc), "2ed6657d-e927-568b-95e1-2665a8aea6a2")
    assert_equal(rfc.version(), Version.V5)
    assert_equal(rfc.variant(), Variant.RFC9562)

    # CPython uuid.uuid5(uuid.NAMESPACE_DNS, "python.org")
    var py = uuid5(NAMESPACE_DNS, "python.org")
    assert_equal(String(py), "886313e1-3b8a-5372-9b90-0c9aee199e5d")


def test_uuid3_and_uuid5_block_boundary_lengths() raises:
    """Exercise single-block fast path (<=39B), boundary (39/40/48/55/56/64B), and multi-block.
    """
    var lengths: List[Int] = [
        0,
        1,
        38,
        39,
        40,
        47,
        48,
        49,
        55,
        56,
        63,
        64,
        128,
        300,
    ]
    for i in range(len(lengths)):
        var n = lengths[i]
        var s = String(capacity_bytes=n)
        for j in range(n):
            s += chr(97 + (j % 26))
        var u3 = uuid3(NAMESPACE_OID, s)
        var u5 = uuid5(NAMESPACE_X500, s)
        assert_equal(u3.version(), Version.V3)
        assert_equal(u3.variant(), Variant.RFC9562)
        assert_equal(u5.version(), Version.V5)
        assert_equal(u5.variant(), Variant.RFC9562)
        # Determinism check
        assert_true(u3 == uuid3(NAMESPACE_OID, s))
        assert_true(u5 == uuid5(NAMESPACE_X500, s))
        assert_false(u3 == u5)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
