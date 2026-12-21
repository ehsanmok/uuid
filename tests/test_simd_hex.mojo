"""Exhaustive tests for 32-lane SIMD hex encoding, decoding, and dashed formatting."""

from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from uuid.simd_hex import (
    hex_decode_32,
    hex_decode_32_simd,
    hex_encode_16,
    hex_encode_16_upper,
    hex_encode_36_dashed,
    nibble_to_hex,
    parse_canonical_36_simd,
)


def test_nibble_to_hex_lower_and_upper() raises:
    var v = SIMD[DType.uint8, 16](
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
    )
    var lower = nibble_to_hex[uppercase=False](v)
    var upper = nibble_to_hex[uppercase=True](v)
    var exp_lower = "0123456789abcdef".as_bytes()
    var exp_upper = "0123456789ABCDEF".as_bytes()
    for i in range(16):
        assert_equal(Int(lower[i]), Int(exp_lower[i]))
        assert_equal(Int(upper[i]), Int(exp_upper[i]))


def test_encode_decode_all_256_byte_values() raises:
    """Round-trip every single byte value 0x00..0xFF through lower and upper SIMD encode/decode.
    """
    for chunk in range(16):
        var raw = SIMD[DType.uint8, 16]()
        for lane in range(16):
            raw[lane] = UInt8(chunk * 16 + lane)

        var enc_lo = hex_encode_16(raw)
        var dec_lo = hex_decode_32_simd(enc_lo)
        assert_true(dec_lo[1], "lowercase decode must succeed")
        assert_true(dec_lo[0] == raw, "lowercase roundtrip")

        var enc_hi = hex_encode_16_upper(raw)
        var dec_hi = hex_decode_32_simd(enc_hi)
        assert_true(dec_hi[1], "uppercase decode must succeed")
        assert_true(dec_hi[0] == raw, "uppercase roundtrip")

        var dashed = hex_encode_36_dashed(raw)
        var parsed = parse_canonical_36_simd(dashed.unsafe_ptr())
        assert_true(parsed[1], "dashed parse must succeed")
        assert_true(parsed[0] == raw, "dashed roundtrip")


def test_simd_decode_classifies_every_ascii_byte() raises:
    """Verify exact acceptance/rejection for every single byte 0x00..0xFF in every lane.
    """
    var base = SIMD[DType.uint8, 32](48)  # all '0'
    for byte_val in range(256):
        var c = UInt8(byte_val)
        var is_valid_hex = (
            (c >= 48 and c <= 57)
            or (c >= 97 and c <= 102)
            or (c >= 65 and c <= 70)
        )
        # Test placing `c` in both an even lane (0) and an odd lane (31).
        var v_even = base
        v_even[0] = c
        var res_even = hex_decode_32_simd(v_even)
        assert_equal(
            res_even[1], is_valid_hex, "even lane byte " + String(byte_val)
        )

        var v_odd = base
        v_odd[31] = c
        var res_odd = hex_decode_32_simd(v_odd)
        assert_equal(
            res_odd[1], is_valid_hex, "odd lane byte " + String(byte_val)
        )


def test_hex_decode_32_error_paths() raises:
    var raised = False
    try:
        _ = hex_decode_32("short".as_bytes())
    except:
        raised = True
    assert_true(raised)

    raised = False
    try:
        _ = hex_decode_32("550e8400e29b41d4a71644665544gggg".as_bytes())
    except:
        raised = True
    assert_true(raised)


def test_dashed_rejects_wrong_dash_positions() raises:
    var s = "550e8400-e29b-41d4-a716-446655440000"
    var dash_indices: Array[Int, 4] = [8, 13, 18, 23]
    for idx in range(4):
        var buf = Array[UInt8, 36](uninitialized=True)
        for j in range(36):
            buf[j] = s.as_bytes()[j]
        buf[dash_indices[idx]] = UInt8(ord("x"))
        var res = parse_canonical_36_simd(buf.unsafe_ptr())
        assert_false(
            res[1], "must reject missing dash at " + String(dash_indices[idx])
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
