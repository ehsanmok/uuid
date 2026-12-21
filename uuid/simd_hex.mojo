"""SIMD-accelerated hex encoding, decoding, and dashed UUID formatting.

All hot paths operate on full 16-byte and 32-byte SIMD registers with zero
scalar character loops and zero heap allocations:

- **Hex encode** (`hex_encode_16`, `hex_encode_16_upper`): branch-free SIMD
  nibble arithmetic (`<= 3` vector ALU ops) + hardware `interleave`.
- **Dashed 36-byte format** (`write_dashed_36`, `hex_encode_36_dashed`):
  inserts the 4 canonical hyphens via compile-time SIMD shuffles and emits
  the 36 ASCII bytes in 3 vector stores.
- **Hex decode** (`hex_decode_32_simd`, `hex_decode_32`): 32-lane branchless
  SIMD ASCII-to-nibble conversion + simultaneous validity mask across all 32
  characters, packed via hardware `deinterleave`.
- **Canonical 36-byte parse** (`parse_canonical_36_simd`): 3 overlapping
  16-byte SIMD loads + 2 SIMD shuffles to strip dashes in-register before
  32-lane SIMD hex decoding.
"""

from std.collections import Array


@always_inline
def nibble_to_hex[
    uppercase: Bool = False
](n: SIMD[DType.uint8, 16]) -> SIMD[DType.uint8, 16]:
    """Map 16 nibble values (0-15) to ASCII hex characters in one SIMD step.

    Parameters:
        uppercase: If True, emit `'A'-'F'`; otherwise emit `'a'-'f'`.

    Args:
        n: A 16-lane vector of nibble values in `[0, 15]`.

    Returns:
        A 16-lane vector of ASCII hex bytes.
    """
    comptime alpha_delta = UInt8(7) if uppercase else UInt8(39)
    var is_alpha = n.ge(10)
    return (
        n
        + UInt8(48)
        + is_alpha.select(
            SIMD[DType.uint8, 16](alpha_delta), SIMD[DType.uint8, 16](0)
        )
    )


@always_inline
def hex_encode_16[
    uppercase: Bool = False
](bytes: SIMD[DType.uint8, 16]) -> SIMD[DType.uint8, 32]:
    """Encode 16 raw bytes into 32 ASCII hex bytes in a single SIMD pipeline.

    Parameters:
        uppercase: If True, emit uppercase `'0'-'9', 'A'-'F'`; otherwise
            lowercase `'0'-'9', 'a'-'f'`.

    Args:
        bytes: 16 raw UUID bytes.

    Returns:
        32 ASCII hex bytes interleaved as `(hi[0], lo[0], hi[1], lo[1], ...)`.
    """
    var hi = nibble_to_hex[uppercase](bytes >> 4)
    var lo = nibble_to_hex[uppercase](bytes & 0x0F)
    return hi.interleave(lo)


@always_inline
def hex_encode_16_upper(bytes: SIMD[DType.uint8, 16]) -> SIMD[DType.uint8, 32]:
    """Encode 16 raw bytes into 32 uppercase ASCII hex bytes."""
    return hex_encode_16[uppercase=True](bytes)


@always_inline
def write_dashed_36[
    origin: MutOrigin, uppercase: Bool = False
](bytes: SIMD[DType.uint8, 16], dst: Pointer[UInt8, origin]):
    """Write the 36-byte canonical dashed UUID representation directly to `dst`.

    Uses compile-time SIMD shuffles to insert hyphens at offsets 8, 13, 18,
    and 23, committing the result in three vector stores with zero loops.

    Parameters:
        origin: Mutable pointer origin of the destination buffer.
        uppercase: If True, emit uppercase hex digits.

    Args:
        bytes: The 16 raw UUID bytes.
        dst: Destination pointer with at least 36 writable bytes.
    """
    var hex = hex_encode_16[uppercase](bytes)
    var lo16 = hex.slice[16, offset=0]()
    var hi16 = hex.slice[16, offset=16]()
    var dashes = SIMD[DType.uint8, 16](45)  # '-'

    # Bytes 0..15: [h0..h7, '-', h8..h11, '-', h12, h13]
    var part0 = lo16.shuffle[
        0, 1, 2, 3, 4, 5, 6, 7, 16, 8, 9, 10, 11, 16, 12, 13
    ](dashes)

    # Bytes 16..31: [h14, h15, '-', h16..h19, '-', h20..h27]
    var part1 = hi16.shuffle[
        16, 16, 16, 0, 1, 2, 3, 16, 4, 5, 6, 7, 8, 9, 10, 11
    ](dashes)
    part1[0] = lo16[14]
    part1[1] = lo16[15]

    # Bytes 32..35: [h28, h29, h30, h31]
    var part2 = hi16.slice[4, offset=12]()

    dst.unsafe_store[width=16, alignment=1](0, part0)
    dst.unsafe_store[width=16, alignment=1](16, part1)
    dst.unsafe_store[width=4, alignment=1](32, part2)


@always_inline
def hex_encode_36_dashed[
    uppercase: Bool = False
](bytes: SIMD[DType.uint8, 16]) -> Array[UInt8, 36]:
    """Encode 16 raw bytes into a 36-byte dashed ASCII array on the stack."""
    var out = Array[UInt8, 36](uninitialized=True)
    write_dashed_36[uppercase=uppercase](bytes, out.unsafe_ptr())
    return out^


@always_inline
def hex_decode_32_simd(
    hex: SIMD[DType.uint8, 32],
) -> Tuple[SIMD[DType.uint8, 16], Bool]:
    """Branchlessly validate and decode 32 ASCII hex bytes into 16 raw bytes.

    Accepts digits `'0'-'9'`, lowercase `'a'-'f'`, and uppercase `'A'-'F'`.
    Returns `(decoded_bytes, is_valid)` where `is_valid` is True if and only
    if every single lane is a valid ASCII hex digit.
    """
    var d = hex - UInt8(48)
    var is_digit = d.le(9)

    var a = (hex | UInt8(0x20)) - UInt8(97)
    var is_alpha = a.le(5)

    var valid = (is_digit | is_alpha).reduce_and()
    var nibbles = is_digit.select(d, a + UInt8(10))
    var n0 = nibbles.slice[16, offset=0]()
    var n1 = nibbles.slice[16, offset=16]()
    var hi = n0.shuffle[
        0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30
    ](n1)
    var lo = n0.shuffle[
        1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31
    ](n1)
    return ((hi << 4) | lo, valid)


@always_inline
def parse_canonical_36_simd[
    origin: Origin
](ptr: Pointer[UInt8, origin]) -> Tuple[SIMD[DType.uint8, 16], Bool]:
    """Parse and validate a 36-byte canonical dashed UUID directly from `ptr`.

    Performs three overlapping 16-byte SIMD loads (covering offsets 0..35),
    checks all 4 hyphen positions in registers, strips hyphens via two SIMD
    shuffles, and decodes all 32 hex characters in parallel.

    Args:
        ptr: Pointer to at least 36 readable bytes.

    Returns:
        `(raw_bytes, is_valid)`.
    """
    var w0 = ptr.unsafe_load[width=16, alignment=1](0)
    var w1 = ptr.unsafe_load[width=16, alignment=1](16)
    var w2 = ptr.unsafe_load[width=16, alignment=1](20)

    var dashes_ok = (
        (w0[8] == 45) & (w0[13] == 45) & (w1[2] == 45) & (w1[7] == 45)
    )

    var lo16 = w0.shuffle[
        0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 14, 15, 16, 17
    ](w1)
    var hi16 = w1.shuffle[
        3, 4, 5, 6, 8, 9, 10, 11, 12, 13, 14, 15, 28, 29, 30, 31
    ](w2)

    var decoded = hex_decode_32_simd(lo16.join(hi16))
    return (decoded[0], dashes_ok and decoded[1])


@always_inline
def hex_decode_32(hex_bytes: Span[UInt8, _]) raises -> SIMD[DType.uint8, 16]:
    """Decode 32 ASCII hex bytes into 16 raw bytes using 32-lane SIMD.

    Args:
        hex_bytes: A span of exactly 32 ASCII hex characters (upper, lower,
            or mixed case).

    Returns:
        16 raw bytes decoded from the hex representation.

    Raises:
        Error: If `len(hex_bytes) != 32` or any byte is not a valid hex digit.
    """
    if len(hex_bytes) != 32:
        raise Error(
            "hex_decode_32 requires exactly 32 bytes, got "
            + String(len(hex_bytes))
        )
    var v = hex_bytes.unsafe_ptr().unsafe_load[width=32, alignment=1](0)
    var decoded = hex_decode_32_simd(v)
    if not decoded[1]:
        raise Error("invalid hex character in UUID")
    return decoded[0]
