"""Tests for UUID v8 (custom RFC 9562 §5.8) generation."""

from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_true
from uuid import UUID, Variant, Version, uuid8, uuid8_from_bytes


def test_uuid8_fields_and_bits() raises:
    var u = uuid8(0x2489E9AD2EE2, 0x0E00, 0x0EC932D5F69181C0)
    assert_equal(u.version(), Version.V8)
    assert_equal(u.variant(), Variant.RFC9562)
    assert_equal(String(u), "2489e9ad-2ee2-8e00-8ec9-32d5f69181c0")


def test_uuid8_from_bytes_stamps_version_and_variant() raises:
    var all_zero = uuid8_from_bytes(SIMD[DType.uint8, 16](0))
    assert_equal(all_zero.version(), Version.V8)
    assert_equal(all_zero.variant(), Variant.RFC9562)
    assert_equal(String(all_zero), "00000000-0000-8000-8000-000000000000")

    var all_ff = uuid8_from_bytes(SIMD[DType.uint8, 16](0xFF))
    assert_equal(all_ff.version(), Version.V8)
    assert_equal(all_ff.variant(), Variant.RFC9562)
    assert_equal(String(all_ff), "ffffffff-ffff-8fff-bfff-ffffffffffff")

    var arr = Array[UInt8, 16](fill=0xAB)
    var from_arr = uuid8_from_bytes(arr)
    var from_span = uuid8_from_bytes(Span(arr))
    assert_true(from_arr == from_span)
    assert_equal(from_arr.version(), Version.V8)
    assert_equal(from_arr.variant(), Variant.RFC9562)

    var bad = Array[UInt8, 8](fill=0)
    var raised = False
    try:
        _ = uuid8_from_bytes(Span(bad))
    except:
        raised = True
    assert_true(raised)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
