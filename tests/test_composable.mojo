"""Tests that uuid shares a program with other callers of the same C functions.

Mojo accepts one signature per C function in a program, so a declaration in
uuid that differs from the standard library's or `libc`'s makes this file fail
to build.

Run with:

    mojo -I . tests/test_composable.mojo

or via pixi:

    pixi run test-composable
"""

import libc
from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from uuid import uuid4, uuid7
from uuid._platform import _fill_urandom


def test_uuid4_next_to_open() raises:
    """`open` reads a file in a program that also makes a v4 UUID."""
    assert_false(uuid4().is_nil())
    with open("/dev/urandom", "r") as f:
        assert_equal(len(f.read_bytes(4)), 4)


def test_urandom_fallback() raises:
    """The `/dev/urandom` fallback, which `getrandom` normally makes unused."""
    var buf = List[UInt8](length=64, fill=0)
    _fill_urandom(buf.unsafe_ptr(), len(buf))
    var any_set = False
    for byte in buf:
        any_set = any_set or byte != 0
    assert_true(any_set)


def test_clock_next_to_libc() raises:
    """`uuid7` and `libc` both read the clock."""
    var ts = Array[Int64, 2](fill=0)
    assert_equal(libc.clock_gettime(0, ts.unsafe_ptr()), 0)
    assert_true(ts[0] > 0)
    assert_false(uuid7().is_nil())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
