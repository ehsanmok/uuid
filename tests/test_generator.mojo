"""Tests for the unified caller-owned `Generator` across all RFC 9562 versions."""

from std.testing import TestSuite, assert_equal, assert_true
from uuid import Generator, NAMESPACE_DNS, Variant, Version


def test_unified_generator_all_versions() raises:
    var gen = Generator()

    var u1 = gen.v1()
    assert_equal(u1.version(), Version.V1)
    assert_equal(u1.variant(), Variant.RFC9562)

    var u3 = gen.v3(NAMESPACE_DNS, "www.example.com")
    assert_equal(String(u3), "5df41881-3aed-3515-88a7-2f4a814cf09e")

    var u4a = gen.v4()
    var u4b = gen.v4()
    assert_equal(u4a.version(), Version.V4)
    assert_equal(u4a.variant(), Variant.RFC9562)
    assert_true(u4a != u4b)

    var u5 = gen.v5(NAMESPACE_DNS, "www.example.com")
    assert_equal(String(u5), "2ed6657d-e927-568b-95e1-2665a8aea6a2")

    var u6a = gen.v6()
    var u6b = gen.v6()
    assert_equal(u6a.version(), Version.V6)
    assert_equal(u6b.version(), Version.V6)
    assert_true(u6a < u6b)

    var u7a = gen.v7()
    var u7b = gen.v7()
    assert_equal(u7a.version(), Version.V7)
    assert_equal(u7b.version(), Version.V7)
    assert_true(u7a < u7b)

    var u8 = gen.v8(0x2489E9AD2EE2, 0x0E00, 0x0EC932D5F69181C0)
    assert_equal(String(u8), "2489e9ad-2ee2-8e00-8ec9-32d5f69181c0")

    var b4 = gen.v4_batch[32]()
    for i in range(32):
        assert_equal(b4[i].version(), Version.V4)

    var b7 = gen.v7_batch[32]()
    for i in range(32):
        assert_equal(b7[i].version(), Version.V7)
        if i > 0:
            assert_true(b7[i - 1] < b7[i])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
