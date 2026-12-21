"""UUID version 8 (custom) generation per RFC 9562 §5.8.

UUID v8 provides 122 user-defined bits while enforcing the RFC 9562 version
(`0b1000`) and variant (`0b10`) fields:

    Bits  0-47  : custom_a (48 bits)
    Bits 48-51  : ver = 1000 (version 8)
    Bits 52-63  : custom_b (12 bits)
    Bits 64-65  : var = 10 (RFC 9562 variant)
    Bits 66-127 : custom_c (62 bits)
"""

from std.bit import byte_swap
from std.collections import Array
from std.memory import bitcast
from uuid.core import UUID


@always_inline
def uuid8(custom_a: UInt64, custom_b: UInt16, custom_c: UInt64) -> UUID:
    """Construct a UUID v8 from RFC 9562 §5.8 `custom_a`, `custom_b`, `custom_c`.

    Args:
        custom_a: 48-bit custom field (low 48 bits used).
        custom_b: 12-bit custom field (low 12 bits used).
        custom_c: 62-bit custom field (low 62 bits used).

    Returns:
        A UUID with version 8 and RFC 9562 variant bits set.
    """
    var hi_be = (
        ((custom_a & 0xFFFFFFFFFFFF) << 16)
        | UInt64(0x8000)
        | UInt64(custom_b & 0x0FFF)
    )
    var lo_be = UInt64(0x8000000000000000) | (custom_c & 0x3FFFFFFFFFFFFFFF)
    var pair = SIMD[DType.uint64, 2](byte_swap(hi_be), byte_swap(lo_be))
    return UUID(bitcast[DType.uint8, 16](pair))


@always_inline
def uuid8_from_bytes(bytes: SIMD[DType.uint8, 16]) -> UUID:
    """Construct a UUID v8 from 16 raw bytes, stamping version 8 and RFC variant.
    """
    var b = bytes
    b[6] = (b[6] & 0x0F) | 0x80
    b[8] = (b[8] & 0x3F) | 0x80
    return UUID(b)


@always_inline
def uuid8_from_bytes(bytes: Array[UInt8, 16]) -> UUID:
    """Construct a UUID v8 from a 16-byte array, stamping version 8 and RFC variant.
    """
    return uuid8_from_bytes(
        bytes.unsafe_ptr().unsafe_load[width=16, alignment=1](0)
    )


@always_inline
def uuid8_from_bytes(bytes: Span[UInt8, _]) raises -> UUID:
    """Construct a UUID v8 from a 16-byte span, stamping version 8 and RFC variant.

    Raises:
        Error: If `len(bytes) != 16`.
    """
    if len(bytes) != 16:
        raise Error(
            "uuid8_from_bytes requires 16 bytes, got " + String(len(bytes))
        )
    return uuid8_from_bytes(
        bytes.unsafe_ptr().unsafe_load[width=16, alignment=1](0)
    )
