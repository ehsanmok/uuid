"""Pure-Mojo, zero-dependency, zero-allocation MD5 (RFC 1321) and SHA-1 (FIPS 180-4).

Optimized specifically for RFC 9562 name-based UUID generation (v3 and v5):
- Zero heap allocations for any input length (fixed 64-byte stack block buffer).
- Single-block fast path for short names (<= 39 bytes, where 16-byte namespace
  + name + 0x80 + 8-byte bit length fits in a single 64-byte compression block).
- Full streaming block loop for arbitrarily long names.
"""

from std.bit import byte_swap
from std.collections import Array
from std.memory import bitcast


@always_inline
def _rotl32(x: UInt32, n: UInt32) -> UInt32:
    return (x << n) | (x >> (32 - n))


@always_inline
def _load_le32[
    origin: Origin
](ptr: Pointer[UInt8, origin], word_idx: Int) -> UInt32:
    return bitcast[DType.uint32, 1](
        ptr.unsafe_load[width=4, alignment=1](word_idx * 4)
    )[0]


@always_inline
def _load_be32[
    origin: Origin
](ptr: Pointer[UInt8, origin], word_idx: Int) -> UInt32:
    return byte_swap(
        bitcast[DType.uint32, 1](
            ptr.unsafe_load[width=4, alignment=1](word_idx * 4)
        )[0]
    )


# =============================================================================
# MD5 (RFC 1321)
# =============================================================================


@always_inline
def _md5_step_f(
    a: UInt32, b: UInt32, c: UInt32, d: UInt32, x: UInt32, s: UInt32, k: UInt32
) -> UInt32:
    return b + _rotl32(a + ((b & c) | ((~b) & d)) + x + k, s)


@always_inline
def _md5_step_g(
    a: UInt32, b: UInt32, c: UInt32, d: UInt32, x: UInt32, s: UInt32, k: UInt32
) -> UInt32:
    return b + _rotl32(a + ((b & d) | (c & (~d))) + x + k, s)


@always_inline
def _md5_step_h(
    a: UInt32, b: UInt32, c: UInt32, d: UInt32, x: UInt32, s: UInt32, k: UInt32
) -> UInt32:
    return b + _rotl32(a + (b ^ c ^ d) + x + k, s)


@always_inline
def _md5_step_i(
    a: UInt32, b: UInt32, c: UInt32, d: UInt32, x: UInt32, s: UInt32, k: UInt32
) -> UInt32:
    return b + _rotl32(a + (c ^ (b | (~d))) + x + k, s)


@always_inline
def _md5_compress[
    origin: Origin
](
    mut s0: UInt32,
    mut s1: UInt32,
    mut s2: UInt32,
    mut s3: UInt32,
    block_ptr: Pointer[UInt8, origin],
):
    var m0 = _load_le32(block_ptr, 0)
    var m1 = _load_le32(block_ptr, 1)
    var m2 = _load_le32(block_ptr, 2)
    var m3 = _load_le32(block_ptr, 3)
    var m4 = _load_le32(block_ptr, 4)
    var m5 = _load_le32(block_ptr, 5)
    var m6 = _load_le32(block_ptr, 6)
    var m7 = _load_le32(block_ptr, 7)
    var m8 = _load_le32(block_ptr, 8)
    var m9 = _load_le32(block_ptr, 9)
    var m10 = _load_le32(block_ptr, 10)
    var m11 = _load_le32(block_ptr, 11)
    var m12 = _load_le32(block_ptr, 12)
    var m13 = _load_le32(block_ptr, 13)
    var m14 = _load_le32(block_ptr, 14)
    var m15 = _load_le32(block_ptr, 15)

    var a = s0
    var b = s1
    var c = s2
    var d = s3

    # Round 1
    a = _md5_step_f(a, b, c, d, m0, 7, 0xD76AA478)
    d = _md5_step_f(d, a, b, c, m1, 12, 0xE8C7B756)
    c = _md5_step_f(c, d, a, b, m2, 17, 0x242070DB)
    b = _md5_step_f(b, c, d, a, m3, 22, 0xC1BDCEEE)
    a = _md5_step_f(a, b, c, d, m4, 7, 0xF57C0FAF)
    d = _md5_step_f(d, a, b, c, m5, 12, 0x4787C62A)
    c = _md5_step_f(c, d, a, b, m6, 17, 0xA8304613)
    b = _md5_step_f(b, c, d, a, m7, 22, 0xFD469501)
    a = _md5_step_f(a, b, c, d, m8, 7, 0x698098D8)
    d = _md5_step_f(d, a, b, c, m9, 12, 0x8B44F7AF)
    c = _md5_step_f(c, d, a, b, m10, 17, 0xFFFF5BB1)
    b = _md5_step_f(b, c, d, a, m11, 22, 0x895CD7BE)
    a = _md5_step_f(a, b, c, d, m12, 7, 0x6B901122)
    d = _md5_step_f(d, a, b, c, m13, 12, 0xFD987193)
    c = _md5_step_f(c, d, a, b, m14, 17, 0xA679438E)
    b = _md5_step_f(b, c, d, a, m15, 22, 0x49B40821)

    # Round 2
    a = _md5_step_g(a, b, c, d, m1, 5, 0xF61E2562)
    d = _md5_step_g(d, a, b, c, m6, 9, 0xC040B340)
    c = _md5_step_g(c, d, a, b, m11, 14, 0x265E5A51)
    b = _md5_step_g(b, c, d, a, m0, 20, 0xE9B6C7AA)
    a = _md5_step_g(a, b, c, d, m5, 5, 0xD62F105D)
    d = _md5_step_g(d, a, b, c, m10, 9, 0x02441453)
    c = _md5_step_g(c, d, a, b, m15, 14, 0xD8A1E681)
    b = _md5_step_g(b, c, d, a, m4, 20, 0xE7D3FBC8)
    a = _md5_step_g(a, b, c, d, m9, 5, 0x21E1CDE6)
    d = _md5_step_g(d, a, b, c, m14, 9, 0xC33707D6)
    c = _md5_step_g(c, d, a, b, m3, 14, 0xF4D50D87)
    b = _md5_step_g(b, c, d, a, m8, 20, 0x455A14ED)
    a = _md5_step_g(a, b, c, d, m13, 5, 0xA9E3E905)
    d = _md5_step_g(d, a, b, c, m2, 9, 0xFCEFA3F8)
    c = _md5_step_g(c, d, a, b, m7, 14, 0x676F02D9)
    b = _md5_step_g(b, c, d, a, m12, 20, 0x8D2A4C8A)

    # Round 3
    a = _md5_step_h(a, b, c, d, m5, 4, 0xFFFA3942)
    d = _md5_step_h(d, a, b, c, m8, 11, 0x8771F681)
    c = _md5_step_h(c, d, a, b, m11, 16, 0x6D9D6122)
    b = _md5_step_h(b, c, d, a, m14, 23, 0xFDE5380C)
    a = _md5_step_h(a, b, c, d, m1, 4, 0xA4BEEA44)
    d = _md5_step_h(d, a, b, c, m4, 11, 0x4BDECFA9)
    c = _md5_step_h(c, d, a, b, m7, 16, 0xF6BB4B60)
    b = _md5_step_h(b, c, d, a, m10, 23, 0xBEBFBC70)
    a = _md5_step_h(a, b, c, d, m13, 4, 0x289B7EC6)
    d = _md5_step_h(d, a, b, c, m0, 11, 0xEAA127FA)
    c = _md5_step_h(c, d, a, b, m3, 16, 0xD4EF3085)
    b = _md5_step_h(b, c, d, a, m6, 23, 0x04881D05)
    a = _md5_step_h(a, b, c, d, m9, 4, 0xD9D4D039)
    d = _md5_step_h(d, a, b, c, m12, 11, 0xE6DB99E5)
    c = _md5_step_h(c, d, a, b, m15, 16, 0x1FA27CF8)
    b = _md5_step_h(b, c, d, a, m2, 23, 0xC4AC5665)

    # Round 4
    a = _md5_step_i(a, b, c, d, m0, 6, 0xF4292244)
    d = _md5_step_i(d, a, b, c, m7, 10, 0x432AFF97)
    c = _md5_step_i(c, d, a, b, m14, 15, 0xAB9423A7)
    b = _md5_step_i(b, c, d, a, m5, 21, 0xFC93A039)
    a = _md5_step_i(a, b, c, d, m12, 6, 0x655B59C3)
    d = _md5_step_i(d, a, b, c, m3, 10, 0x8F0CCC92)
    c = _md5_step_i(c, d, a, b, m10, 15, 0xFFEFF47D)
    b = _md5_step_i(b, c, d, a, m1, 21, 0x85845DD1)
    a = _md5_step_i(a, b, c, d, m8, 6, 0x6FA87E4F)
    d = _md5_step_i(d, a, b, c, m15, 10, 0xFE2CE6E0)
    c = _md5_step_i(c, d, a, b, m6, 15, 0xA3014314)
    b = _md5_step_i(b, c, d, a, m13, 21, 0x4E0811A1)
    a = _md5_step_i(a, b, c, d, m4, 6, 0xF7537E82)
    d = _md5_step_i(d, a, b, c, m11, 10, 0xBD3AF235)
    c = _md5_step_i(c, d, a, b, m2, 15, 0x2AD7D2BB)
    b = _md5_step_i(b, c, d, a, m9, 21, 0xEB86D391)

    s0 += a
    s1 += b
    s2 += c
    s3 += d


@always_inline
def _md5_state_to_simd(
    s0: UInt32, s1: UInt32, s2: UInt32, s3: UInt32
) -> SIMD[DType.uint8, 16]:
    var words = SIMD[DType.uint32, 4](s0, s1, s2, s3)
    return bitcast[DType.uint8, 16](words)


@always_inline
def _store_le64[
    origin: MutOrigin
](ptr: Pointer[UInt8, origin], offset: Int, val: UInt64):
    var bytes = bitcast[DType.uint8, 8](SIMD[DType.uint64, 1](val))
    ptr.unsafe_store[width=8, alignment=1](offset, bytes)


@always_inline
def _store_be64[
    origin: MutOrigin
](ptr: Pointer[UInt8, origin], offset: Int, val: UInt64):
    ptr[unsafe_offset=offset + 0] = UInt8((val >> 56) & 0xFF)
    ptr[unsafe_offset=offset + 1] = UInt8((val >> 48) & 0xFF)
    ptr[unsafe_offset=offset + 2] = UInt8((val >> 40) & 0xFF)
    ptr[unsafe_offset=offset + 3] = UInt8((val >> 32) & 0xFF)
    ptr[unsafe_offset=offset + 4] = UInt8((val >> 24) & 0xFF)
    ptr[unsafe_offset=offset + 5] = UInt8((val >> 16) & 0xFF)
    ptr[unsafe_offset=offset + 6] = UInt8((val >> 8) & 0xFF)
    ptr[unsafe_offset=offset + 7] = UInt8(val & 0xFF)


def md5_namespace_name(
    ns: SIMD[DType.uint8, 16], name: Span[UInt8, _]
) -> SIMD[DType.uint8, 16]:
    """Compute MD5(ns || name) directly into a 16-byte SIMD vector with zero heap allocs.
    """
    var s0: UInt32 = 0x67452301
    var s1: UInt32 = 0xEFCDAB89
    var s2: UInt32 = 0x98BADCFE
    var s3: UInt32 = 0x10325476

    var nlen = len(name)
    var total_len = 16 + nlen
    var bit_len = UInt64(total_len) * 8

    var block = Array[UInt8, 64](fill=0)
    var bptr = block.unsafe_ptr()

    # Fast path: namespace (16) + name (<= 39) + 0x80 (1) + length (8) <= 64.
    if nlen <= 39:
        bptr.unsafe_store[width=16, alignment=1](0, ns)
        for i in range(nlen):
            bptr[unsafe_offset=16 + i] = name[i]
        bptr[unsafe_offset=total_len] = 0x80
        _store_le64(bptr, 56, bit_len)
        _md5_compress(s0, s1, s2, s3, bptr)
        return _md5_state_to_simd(s0, s1, s2, s3)

    # General streaming path for longer names.
    bptr.unsafe_store[width=16, alignment=1](0, ns)
    var filled = 16
    var offset = 0
    while offset < nlen:
        var space = 64 - filled
        var take = nlen - offset
        if take > space:
            take = space
        for i in range(take):
            bptr[unsafe_offset=filled + i] = name[offset + i]
        filled += take
        offset += take
        if filled == 64:
            _md5_compress(s0, s1, s2, s3, bptr)
            filled = 0

    bptr[unsafe_offset=filled] = 0x80
    filled += 1
    if filled > 56:
        for i in range(filled, 64):
            bptr[unsafe_offset=i] = 0
        _md5_compress(s0, s1, s2, s3, bptr)
        for i in range(56):
            bptr[unsafe_offset=i] = 0
    else:
        for i in range(filled, 56):
            bptr[unsafe_offset=i] = 0

    _store_le64(bptr, 56, bit_len)
    _md5_compress(s0, s1, s2, s3, bptr)
    return _md5_state_to_simd(s0, s1, s2, s3)


def md5_bytes(data: Span[UInt8, _]) -> SIMD[DType.uint8, 16]:
    """Compute MD5 digest of an arbitrary byte span (RFC 1321)."""
    var s0: UInt32 = 0x67452301
    var s1: UInt32 = 0xEFCDAB89
    var s2: UInt32 = 0x98BADCFE
    var s3: UInt32 = 0x10325476

    var dlen = len(data)
    var bit_len = UInt64(dlen) * 8
    var offset = 0

    while dlen - offset >= 64:
        _md5_compress(s0, s1, s2, s3, data.unsafe_ptr().unsafe_offset(offset))
        offset += 64

    var block = Array[UInt8, 64](fill=0)
    var bptr = block.unsafe_ptr()
    var rem = dlen - offset
    for i in range(rem):
        bptr[unsafe_offset=i] = data[offset + i]
    bptr[unsafe_offset=rem] = 0x80
    if rem >= 56:
        _md5_compress(s0, s1, s2, s3, bptr)
        for i in range(56):
            bptr[unsafe_offset=i] = 0
    _store_le64(bptr, 56, bit_len)
    _md5_compress(s0, s1, s2, s3, bptr)
    return _md5_state_to_simd(s0, s1, s2, s3)


# =============================================================================
# SHA-1 (FIPS 180-4)
# =============================================================================


@always_inline
def _sha1_compress[
    origin: Origin
](
    mut h0: UInt32,
    mut h1: UInt32,
    mut h2: UInt32,
    mut h3: UInt32,
    mut h4: UInt32,
    block_ptr: Pointer[UInt8, origin],
):
    var w = Array[UInt32, 80](uninitialized=True)
    var wptr = w.unsafe_ptr()
    var raw16 = byte_swap(
        bitcast[DType.uint32, 16](
            block_ptr.unsafe_load[width=64, alignment=1]()
        )
    )
    wptr.unsafe_store[width=16, alignment=1](0, raw16)
    comptime for i in range(16, 80):
        w[i] = _rotl32(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1)

    var a = h0
    var b = h1
    var c = h2
    var d = h3
    var e = h4

    comptime for i in range(20):
        var f = d ^ (b & (c ^ d))
        var temp = _rotl32(a, 5) + f + e + 0x5A827999 + w[i]
        e = d
        d = c
        c = _rotl32(b, 30)
        b = a
        a = temp

    comptime for i in range(20, 40):
        var f = b ^ c ^ d
        var temp = _rotl32(a, 5) + f + e + 0x6ED9EBA1 + w[i]
        e = d
        d = c
        c = _rotl32(b, 30)
        b = a
        a = temp

    comptime for i in range(40, 60):
        var f = (b & c) | (d & (b | c))
        var temp = _rotl32(a, 5) + f + e + 0x8F1BBCDC + w[i]
        e = d
        d = c
        c = _rotl32(b, 30)
        b = a
        a = temp

    comptime for i in range(60, 80):
        var f = b ^ c ^ d
        var temp = _rotl32(a, 5) + f + e + 0xCA62C1D6 + w[i]
        e = d
        d = c
        c = _rotl32(b, 30)
        b = a
        a = temp

    h0 += a
    h1 += b
    h2 += c
    h3 += d
    h4 += e


@always_inline
def _sha1_first16_to_simd(
    h0: UInt32, h1: UInt32, h2: UInt32, h3: UInt32
) -> SIMD[DType.uint8, 16]:
    var words = byte_swap(SIMD[DType.uint32, 4](h0, h1, h2, h3))
    return bitcast[DType.uint8, 16](words)


def sha1_namespace_name_16(
    ns: SIMD[DType.uint8, 16], name: Span[UInt8, _]
) -> SIMD[DType.uint8, 16]:
    """Compute first 16 bytes of SHA-1(ns || name) directly into a SIMD register.
    """
    var h0: UInt32 = 0x67452301
    var h1: UInt32 = 0xEFCDAB89
    var h2: UInt32 = 0x98BADCFE
    var h3: UInt32 = 0x10325476
    var h4: UInt32 = 0xC3D2E1F0

    var nlen = len(name)
    var total_len = 16 + nlen
    var bit_len = UInt64(total_len) * 8

    var block = Array[UInt8, 64](fill=0)
    var bptr = block.unsafe_ptr()

    # Fast path: fits in a single 64-byte SHA-1 block.
    if nlen <= 39:
        bptr.unsafe_store[width=16, alignment=1](0, ns)
        for i in range(nlen):
            bptr[unsafe_offset=16 + i] = name[i]
        bptr[unsafe_offset=total_len] = 0x80
        _store_be64(bptr, 56, bit_len)
        _sha1_compress(h0, h1, h2, h3, h4, bptr)
        return _sha1_first16_to_simd(h0, h1, h2, h3)

    # General streaming path for longer names.
    bptr.unsafe_store[width=16, alignment=1](0, ns)
    var filled = 16
    var offset = 0
    while offset < nlen:
        var space = 64 - filled
        var take = nlen - offset
        if take > space:
            take = space
        for i in range(take):
            bptr[unsafe_offset=filled + i] = name[offset + i]
        filled += take
        offset += take
        if filled == 64:
            _sha1_compress(h0, h1, h2, h3, h4, bptr)
            filled = 0

    bptr[unsafe_offset=filled] = 0x80
    filled += 1
    if filled > 56:
        for i in range(filled, 64):
            bptr[unsafe_offset=i] = 0
        _sha1_compress(h0, h1, h2, h3, h4, bptr)
        for i in range(56):
            bptr[unsafe_offset=i] = 0
    else:
        for i in range(filled, 56):
            bptr[unsafe_offset=i] = 0

    _store_be64(bptr, 56, bit_len)
    _sha1_compress(h0, h1, h2, h3, h4, bptr)
    return _sha1_first16_to_simd(h0, h1, h2, h3)


def sha1_bytes(data: Span[UInt8, _]) -> Array[UInt8, 20]:
    """Compute full 20-byte SHA-1 digest of an arbitrary byte span (FIPS 180-4).
    """
    var h0: UInt32 = 0x67452301
    var h1: UInt32 = 0xEFCDAB89
    var h2: UInt32 = 0x98BADCFE
    var h3: UInt32 = 0x10325476
    var h4: UInt32 = 0xC3D2E1F0

    var dlen = len(data)
    var bit_len = UInt64(dlen) * 8
    var offset = 0

    while dlen - offset >= 64:
        _sha1_compress(
            h0, h1, h2, h3, h4, data.unsafe_ptr().unsafe_offset(offset)
        )
        offset += 64

    var block = Array[UInt8, 64](fill=0)
    var bptr = block.unsafe_ptr()
    var rem = dlen - offset
    for i in range(rem):
        bptr[unsafe_offset=i] = data[offset + i]
    bptr[unsafe_offset=rem] = 0x80
    if rem >= 56:
        _sha1_compress(h0, h1, h2, h3, h4, bptr)
        for i in range(56):
            bptr[unsafe_offset=i] = 0
    _store_be64(bptr, 56, bit_len)
    _sha1_compress(h0, h1, h2, h3, h4, bptr)

    var out = Array[UInt8, 20](uninitialized=True)
    var first16 = _sha1_first16_to_simd(h0, h1, h2, h3)
    out.unsafe_ptr().unsafe_store[width=16, alignment=1](0, first16)
    out[16] = UInt8((h4 >> 24) & 0xFF)
    out[17] = UInt8((h4 >> 16) & 0xFF)
    out[18] = UInt8((h4 >> 8) & 0xFF)
    out[19] = UInt8(h4 & 0xFF)
    return out^
