"""Core `UUID` struct with SIMD-backed storage and full RFC 9562 operations.

Stores all 16 UUID bytes in a single `SIMD[DType.uint8, 16]` register so
equality, nil/max checks, lexicographic ordering, hashing, Microsoft
little-endian conversion, hex encoding, and multi-format parsing run at
register speed with zero unnecessary allocations.

Supported string formats (case-insensitive on parse):

- Canonical dashed (36 chars): `550e8400-e29b-41d4-a716-446655440000`
- Compact hex (32 chars):      `550e8400e29b41d4a716446655440000`
- Braced (38 chars):           `{550e8400-e29b-41d4-a716-446655440000}`
- URN (45 chars):              `urn:uuid:550e8400-e29b-41d4-a716-446655440000`
"""

from std.bit import byte_swap
from std.collections import Array, Optional
from std.hash import Hasher
from std.memory import bitcast
from uuid.simd_hex import (
    hex_decode_32_simd,
    hex_encode_16,
    hex_encode_36_dashed,
    parse_canonical_36_simd,
    write_dashed_36,
)


struct Version:
    """RFC 9562 UUID version numbers (high nibble of octet 6)."""

    comptime NIL: Int = 0
    """Nil UUID special form (all zeros)."""
    comptime V1: Int = 1
    """Gregorian time-based UUID (RFC 9562 §5.1)."""
    comptime V2: Int = 2
    """DCE Security UUID (reserved, RFC 9562 §5.2)."""
    comptime V3: Int = 3
    """MD5 name-based UUID (RFC 9562 §5.3)."""
    comptime V4: Int = 4
    """Random or pseudorandom UUID (RFC 9562 §5.4)."""
    comptime V5: Int = 5
    """SHA-1 name-based UUID (RFC 9562 §5.5)."""
    comptime V6: Int = 6
    """Reordered Gregorian time-based UUID (RFC 9562 §5.6)."""
    comptime V7: Int = 7
    """Unix Epoch time-based UUID (RFC 9562 §5.7)."""
    comptime V8: Int = 8
    """Custom vendor/application-specific UUID (RFC 9562 §5.8)."""
    comptime MAX: Int = 15
    """Max UUID special form (all ones)."""


struct Variant:
    """RFC 9562 §4.1 UUID variant identifiers (most significant bits of octet 8).
    """

    comptime NCS: Int = 0
    """Reserved for NCS backward compatibility (`0xxx`)."""
    comptime RFC9562: Int = 2
    """Standard RFC 9562 / RFC 4122 variant (`10xx`)."""
    comptime MICROSOFT: Int = 6
    """Reserved for Microsoft COM/DCOM backward compatibility (`110x`)."""
    comptime FUTURE: Int = 7
    """Reserved for future definition (`111x`)."""


@always_inline
def _check_urn_prefix[origin: Origin](ptr: Pointer[UInt8, origin]) -> Bool:
    """Case-insensitively check that `ptr[0..9]` equals `urn:uuid:`."""
    var w = ptr.unsafe_load[width=8, alignment=1](0)
    var lowered = w | SIMD[DType.uint8, 8](
        0x20, 0x20, 0x20, 0, 0x20, 0x20, 0x20, 0x20
    )
    var expected = SIMD[DType.uint8, 8](117, 114, 110, 58, 117, 117, 105, 100)
    return (lowered == expected) and (ptr[unsafe_offset=8] == 58)


@always_inline
def _parse_span_fast(
    b: Span[UInt8, _],
) -> Tuple[SIMD[DType.uint8, 16], Bool]:
    """Branch-minimal multi-format UUID byte parser (zero heap allocations)."""
    var n = len(b)
    var ptr = b.unsafe_ptr()
    if n == 36:
        return parse_canonical_36_simd(ptr)
    elif n == 32:
        return hex_decode_32_simd(ptr.unsafe_load[width=32, alignment=1](0))
    elif n == 38:
        if ptr[unsafe_offset=0] != 123 or ptr[unsafe_offset=37] != 125:
            return (SIMD[DType.uint8, 16](0), False)
        return parse_canonical_36_simd(ptr.unsafe_offset(1))
    elif n == 45:
        if not _check_urn_prefix(ptr):
            return (SIMD[DType.uint8, 16](0), False)
        return parse_canonical_36_simd(ptr.unsafe_offset(9))
    return (SIMD[DType.uint8, 16](0), False)


struct UUID(
    Comparable,
    Copyable,
    Defaultable,
    Equatable,
    Hashable,
    ImplicitlyCopyable,
    Movable,
    Writable,
):
    """A 128-bit Universally Unique Identifier (UUID) per RFC 9562.

    Stores all 16 bytes in a single `SIMD[DType.uint8, 16]` register in
    big-endian (network) byte order. Supports all RFC 9562 versions (v1, v3,
    v4, v5, v6, v7, v8), special forms (Nil and Max), multi-format parsing
    and formatting, total lexicographic ordering (`Comparable`), and standard
    library hashing (`Hashable` for `Dict` and `Set`).
    """

    var bytes: SIMD[DType.uint8, 16]
    """The 16 raw bytes of the UUID in big-endian (network) order."""

    @always_inline
    def __init__(out self):
        """Construct the Nil UUID (all 128 bits zero)."""
        self.bytes = SIMD[DType.uint8, 16](0)

    @always_inline
    def __init__(out self, bytes: SIMD[DType.uint8, 16]):
        """Construct a UUID directly from 16 big-endian bytes."""
        self.bytes = bytes

    # =========================================================================
    # Special forms
    # =========================================================================

    @staticmethod
    @always_inline
    def nil() -> UUID:
        """Return the RFC 9562 §5.9 Nil UUID (`00000000-0000-0000-0000-000000000000`).
        """
        return UUID(SIMD[DType.uint8, 16](0))

    @staticmethod
    @always_inline
    def max() -> UUID:
        """Return the RFC 9562 §5.10 Max UUID (`ffffffff-ffff-ffff-ffff-ffffffffffff`).
        """
        return UUID(SIMD[DType.uint8, 16](0xFF))

    # =========================================================================
    # Binary, integer, and field constructors
    # =========================================================================

    @staticmethod
    @always_inline
    def from_bytes(bytes: Array[UInt8, 16]) -> UUID:
        """Construct a UUID from a 16-byte big-endian array."""
        return UUID(bytes.unsafe_ptr().unsafe_load[width=16, alignment=1](0))

    @staticmethod
    @always_inline
    def from_bytes(bytes: Span[UInt8, _]) raises -> UUID:
        """Construct a UUID from a 16-byte big-endian span.

        Raises:
            Error: If `len(bytes) != 16`.
        """
        if len(bytes) != 16:
            raise Error(
                "UUID.from_bytes requires 16 bytes, got " + String(len(bytes))
            )
        return UUID(bytes.unsafe_ptr().unsafe_load[width=16, alignment=1](0))

    @staticmethod
    @always_inline
    def from_bytes_le(bytes: Array[UInt8, 16]) -> UUID:
        """Construct a UUID from 16 bytes in Microsoft mixed-endian (GUID) order.
        """
        var raw = bytes.unsafe_ptr().unsafe_load[width=16, alignment=1](0)
        return UUID(
            raw.shuffle[3, 2, 1, 0, 5, 4, 7, 6, 8, 9, 10, 11, 12, 13, 14, 15]()
        )

    @staticmethod
    @always_inline
    def from_bytes_le(bytes: Span[UInt8, _]) raises -> UUID:
        """Construct a UUID from a 16-byte span in Microsoft mixed-endian order.

        Raises:
            Error: If `len(bytes) != 16`.
        """
        if len(bytes) != 16:
            raise Error(
                "UUID.from_bytes_le requires 16 bytes, got "
                + String(len(bytes))
            )
        var raw = bytes.unsafe_ptr().unsafe_load[width=16, alignment=1](0)
        return UUID(
            raw.shuffle[3, 2, 1, 0, 5, 4, 7, 6, 8, 9, 10, 11, 12, 13, 14, 15]()
        )

    @staticmethod
    @always_inline
    def from_uint128(value: UInt128) -> UUID:
        """Construct a UUID from an unsigned 128-bit integer (big-endian bytes).
        """
        var hi = byte_swap(UInt64(value >> 64))
        var lo = byte_swap(UInt64(value & 0xFFFFFFFFFFFFFFFF))
        var pair = SIMD[DType.uint64, 2](hi, lo)
        return UUID(bitcast[DType.uint8, 16](pair))

    @staticmethod
    def from_fields(
        time_low: UInt32,
        time_mid: UInt16,
        time_hi_version: UInt16,
        clock_seq_hi_variant: UInt8,
        clock_seq_low: UInt8,
        node: UInt64,
    ) raises -> UUID:
        """Construct a UUID from the six RFC 9562 / CPython field integers.

        Args:
            time_low: 32-bit `time_low` field.
            time_mid: 16-bit `time_mid` field.
            time_hi_version: 16-bit `time_hi_and_version` field.
            clock_seq_hi_variant: 8-bit `clock_seq_hi_and_reserved` field.
            clock_seq_low: 8-bit `clock_seq_low` field.
            node: 48-bit `node` field (must be `< 2^48`).

        Raises:
            Error: If `node >= (1 << 48)`.
        """
        if node >= (UInt64(1) << 48):
            raise Error("UUID.from_fields: node must fit in 48 bits")
        return UUID(
            SIMD[DType.uint8, 16](
                UInt8((time_low >> 24) & 0xFF),
                UInt8((time_low >> 16) & 0xFF),
                UInt8((time_low >> 8) & 0xFF),
                UInt8(time_low & 0xFF),
                UInt8((time_mid >> 8) & 0xFF),
                UInt8(time_mid & 0xFF),
                UInt8((time_hi_version >> 8) & 0xFF),
                UInt8(time_hi_version & 0xFF),
                clock_seq_hi_variant,
                clock_seq_low,
                UInt8((node >> 40) & 0xFF),
                UInt8((node >> 32) & 0xFF),
                UInt8((node >> 24) & 0xFF),
                UInt8((node >> 16) & 0xFF),
                UInt8((node >> 8) & 0xFF),
                UInt8(node & 0xFF),
            )
        )

    # =========================================================================
    # Parsing and validation
    # =========================================================================

    @staticmethod
    @always_inline
    def parse_bytes(b: Span[UInt8, _]) raises -> UUID:
        """Parse a UUID from UTF-8/ASCII bytes in any standard format.

        Accepts canonical 36-char hyphenated, 32-char compact hex, 38-char
        `{braced}`, and 45-char `urn:uuid:...` (case-insensitive).

        Raises:
            Error: If the byte sequence is not a valid UUID representation.
        """
        var res = _parse_span_fast(b)
        if not res[1]:
            raise Error("invalid UUID string (length " + String(len(b)) + ")")
        return UUID(res[0])

    @staticmethod
    @always_inline
    def parse(s: StringSpan) raises -> UUID:
        """Parse a UUID from any standard string format.

        Accepts:
        - Canonical hyphenated (36 chars): `550e8400-e29b-41d4-a716-446655440000`
        - Compact hex (32 chars): `550e8400e29b41d4a716446655440000`
        - Braced (38 chars): `{550e8400-e29b-41d4-a716-446655440000}`
        - URN (45 chars): `urn:uuid:550e8400-e29b-41d4-a716-446655440000`

        Hex digits and the `urn:uuid:` prefix are case-insensitive.

        Raises:
            Error: If `s` is not a valid UUID string.
        """
        return UUID.parse_bytes(s.as_bytes())

    @staticmethod
    @always_inline
    def parse_canonical(s: StringSpan) raises -> UUID:
        """Strictly parse a 36-character canonical hyphenated UUID string.

        Skips multi-format length dispatch for callers that always receive
        canonical 36-character hyphenated strings.

        Raises:
            Error: If `s` is not a valid 36-character dashed UUID.
        """
        var b = s.as_bytes()
        if len(b) != 36:
            raise Error(
                "UUID string must be 36 characters, got " + String(len(b))
            )
        var res = parse_canonical_36_simd(b.unsafe_ptr())
        if not res[1]:
            raise Error("invalid canonical UUID string")
        return UUID(res[0])

    @staticmethod
    @always_inline
    def try_parse(s: StringSpan) -> Optional[UUID]:
        """Parse a UUID without raising, returning `None` on invalid input."""
        var res = _parse_span_fast(s.as_bytes())
        if not res[1]:
            return None
        return UUID(res[0])

    @staticmethod
    @always_inline
    def is_valid(s: StringSpan) -> Bool:
        """Return True if `s` is a valid UUID in any supported string format."""
        return _parse_span_fast(s.as_bytes())[1]

    @staticmethod
    def parse_comptime[s: StringLiteral]() -> UUID:
        """Parse a UUID string literal at compile time with zero runtime cost.

        Parameters:
            s: A valid UUID string literal in any supported format.

        Returns:
            The compile-time evaluated `UUID`.
        """
        comptime parsed = _comptime_parse_literal[s]()
        return UUID(parsed)

    # =========================================================================
    # Formatting (zero-alloc stack buffers + String helpers)
    # =========================================================================

    @always_inline
    def to_ascii_bytes(self) -> Array[UInt8, 36]:
        """Return the 36-byte canonical lowercase dashed ASCII representation (0 heap allocs).
        """
        return hex_encode_36_dashed[uppercase=False](self.bytes)

    @always_inline
    def to_ascii_bytes_upper(self) -> Array[UInt8, 36]:
        """Return the 36-byte uppercase dashed ASCII representation (0 heap allocs).
        """
        return hex_encode_36_dashed[uppercase=True](self.bytes)

    @always_inline
    def to_hex_bytes(self) -> Array[UInt8, 32]:
        """Return the 32-byte lowercase hex ASCII representation (0 heap allocs).
        """
        var out = Array[UInt8, 32](uninitialized=True)
        out.unsafe_ptr().unsafe_store[width=32, alignment=1](
            0, hex_encode_16[uppercase=False](self.bytes)
        )
        return out^

    @always_inline
    def to_hex_bytes_upper(self) -> Array[UInt8, 32]:
        """Return the 32-byte uppercase hex ASCII representation (0 heap allocs).
        """
        var out = Array[UInt8, 32](uninitialized=True)
        out.unsafe_ptr().unsafe_store[width=32, alignment=1](
            0, hex_encode_16[uppercase=True](self.bytes)
        )
        return out^

    @always_inline
    def format_into[
        origin: MutOrigin
    ](self, mut buf: Span[UInt8, origin]) raises:
        """Write the 36-byte canonical dashed UUID directly into `buf` (0 heap allocs).

        Raises:
            Error: If `len(buf) < 36`.
        """
        if len(buf) < 36:
            raise Error(
                "UUID.format_into requires at least 36 bytes, got "
                + String(len(buf))
            )
        write_dashed_36[uppercase=False](self.bytes, buf.unsafe_ptr())

    @always_inline
    def write_to[W: Writer](self, mut writer: W):
        """Write the canonical 36-character lowercase dashed UUID to `writer`.
        """
        var buf = hex_encode_36_dashed[uppercase=False](self.bytes)
        writer.write(StringSpan(unsafe_from_utf8=Span(buf)))

    @always_inline
    def to_upper(self) -> String:
        """Return the 36-character uppercase dashed UUID string."""
        var s = String(unsafe_uninit_length=36)
        write_dashed_36[uppercase=True](self.bytes, s.unsafe_ptr_mut())
        return s^

    @always_inline
    def to_hex(self) -> String:
        """Return the 32-character lowercase hex string without dashes."""
        var s = String(unsafe_uninit_length=32)
        s.unsafe_ptr_mut().unsafe_store[width=32, alignment=1](
            0, hex_encode_16[uppercase=False](self.bytes)
        )
        return s^

    @always_inline
    def to_hex_upper(self) -> String:
        """Return the 32-character uppercase hex string without dashes."""
        var s = String(unsafe_uninit_length=32)
        s.unsafe_ptr_mut().unsafe_store[width=32, alignment=1](
            0, hex_encode_16[uppercase=True](self.bytes)
        )
        return s^

    @always_inline
    def to_urn(self) -> String:
        """Return the 45-character RFC 9562 URN (`urn:uuid:...`)."""
        var s = String(unsafe_uninit_length=45)
        var ptr = s.unsafe_ptr_mut()
        # "urn:uuid:" = 9 bytes
        ptr.unsafe_store[width=8, alignment=1](
            0, SIMD[DType.uint8, 8](117, 114, 110, 58, 117, 117, 105, 100)
        )
        ptr[unsafe_offset=8] = 58
        write_dashed_36[uppercase=False](self.bytes, ptr.unsafe_offset(9))
        return s^

    @always_inline
    def to_braced(self) -> String:
        """Return the 38-character braced string (`{xxxxxxxx-xxxx-...}`)."""
        var s = String(unsafe_uninit_length=38)
        var ptr = s.unsafe_ptr_mut()
        ptr[unsafe_offset=0] = 123  # '{'
        write_dashed_36[uppercase=False](self.bytes, ptr.unsafe_offset(1))
        ptr[unsafe_offset=37] = 125  # '}'
        return s^

    # =========================================================================
    # Binary, integer, and field accessors
    # =========================================================================

    @always_inline
    def to_bytes(self) -> Array[UInt8, 16]:
        """Return the 16 raw UUID bytes in big-endian (network) order."""
        var out = Array[UInt8, 16](uninitialized=True)
        out.unsafe_ptr().unsafe_store[width=16, alignment=1](0, self.bytes)
        return out^

    @always_inline
    def to_bytes_le(self) -> Array[UInt8, 16]:
        """Return the 16 UUID bytes in Microsoft mixed-endian (GUID) order."""
        var swapped = self.bytes.shuffle[
            3, 2, 1, 0, 5, 4, 7, 6, 8, 9, 10, 11, 12, 13, 14, 15
        ]()
        var out = Array[UInt8, 16](uninitialized=True)
        out.unsafe_ptr().unsafe_store[width=16, alignment=1](0, swapped)
        return out^

    @always_inline
    def to_uint128(self) -> UInt128:
        """Return the UUID as a big-endian unsigned 128-bit integer."""
        var words = bitcast[DType.uint64, 2](self.bytes)
        var hi = UInt128(byte_swap(words[0]))
        var lo = UInt128(byte_swap(words[1]))
        return (hi << 64) | lo

    @always_inline
    def time_low(self) -> UInt32:
        """Return the 32-bit `time_low` field (bytes 0..3, big-endian)."""
        return (
            (UInt32(self.bytes[0]) << 24)
            | (UInt32(self.bytes[1]) << 16)
            | (UInt32(self.bytes[2]) << 8)
            | UInt32(self.bytes[3])
        )

    @always_inline
    def time_mid(self) -> UInt16:
        """Return the 16-bit `time_mid` field (bytes 4..5, big-endian)."""
        return (UInt16(self.bytes[4]) << 8) | UInt16(self.bytes[5])

    @always_inline
    def time_hi_version(self) -> UInt16:
        """Return the 16-bit `time_hi_and_version` field (bytes 6..7, big-endian).
        """
        return (UInt16(self.bytes[6]) << 8) | UInt16(self.bytes[7])

    @always_inline
    def clock_seq_hi_variant(self) -> UInt8:
        """Return the 8-bit `clock_seq_hi_and_reserved` field (byte 8)."""
        return self.bytes[8]

    @always_inline
    def clock_seq_low(self) -> UInt8:
        """Return the 8-bit `clock_seq_low` field (byte 9)."""
        return self.bytes[9]

    @always_inline
    def clock_seq(self) -> UInt16:
        """Return the 14-bit `clock_seq` field (low 6 bits of byte 8 + byte 9).
        """
        return (UInt16(self.bytes[8] & 0x3F) << 8) | UInt16(self.bytes[9])

    @always_inline
    def node(self) -> UInt64:
        """Return the 48-bit `node` field (bytes 10..15, big-endian)."""
        return (
            (UInt64(self.bytes[10]) << 40)
            | (UInt64(self.bytes[11]) << 32)
            | (UInt64(self.bytes[12]) << 24)
            | (UInt64(self.bytes[13]) << 16)
            | (UInt64(self.bytes[14]) << 8)
            | UInt64(self.bytes[15])
        )

    @always_inline
    def to_fields(self) -> Tuple[UInt32, UInt16, UInt16, UInt8, UInt8, UInt64]:
        """Return the six RFC 9562 fields as a tuple."""
        return (
            self.time_low(),
            self.time_mid(),
            self.time_hi_version(),
            self.clock_seq_hi_variant(),
            self.clock_seq_low(),
            self.node(),
        )

    # =========================================================================
    # RFC 9562 inspection
    # =========================================================================

    @always_inline
    def version(self) -> Int:
        """Return the UUID version field (high nibble of byte 6, 0-15)."""
        return Int(self.bytes[6] >> 4)

    @always_inline
    def variant(self) -> Int:
        """Return the RFC 9562 §4.1 variant identifier.

        - `Variant.NCS` (0): `0xxx` (NCS backward compatibility)
        - `Variant.RFC9562` (2): `10xx` (RFC 9562 / RFC 4122 standard)
        - `Variant.MICROSOFT` (6): `110x` (Microsoft COM/DCOM)
        - `Variant.FUTURE` (7): `111x` (Reserved for future definition)
        """
        var b8 = self.bytes[8]
        if (b8 & 0x80) == 0:
            return Variant.NCS
        if (b8 & 0xC0) == 0x80:
            return Variant.RFC9562
        if (b8 & 0xE0) == 0xC0:
            return Variant.MICROSOFT
        return Variant.FUTURE

    @always_inline
    def is_rfc9562(self) -> Bool:
        """Return True if the variant bits match RFC 9562 (`0b10`)."""
        return (self.bytes[8] & 0xC0) == 0x80

    @always_inline
    def is_nil(self) -> Bool:
        """Return True if all 128 bits are zero (Nil UUID)."""
        return self.bytes == 0

    @always_inline
    def is_max(self) -> Bool:
        """Return True if all 128 bits are one (Max UUID)."""
        return self.bytes == 0xFF

    # =========================================================================
    # Equality, ordering (Comparable), and Hashable
    # =========================================================================

    @always_inline
    def __eq__(self, other: UUID) -> Bool:
        """Return True if both UUIDs have identical 128-bit values."""
        return self.bytes == other.bytes

    @always_inline
    def __ne__(self, other: UUID) -> Bool:
        """Return True if the two UUIDs differ in any bit."""
        return self.bytes != other.bytes

    @always_inline
    def __lt__(self, other: UUID) -> Bool:
        """Compare UUIDs lexicographically in big-endian unsigned 128-bit order.
        """
        var a = bitcast[DType.uint64, 2](self.bytes)
        var b = bitcast[DType.uint64, 2](other.bytes)
        var a_hi = byte_swap(a[0])
        var b_hi = byte_swap(b[0])
        if a_hi != b_hi:
            return a_hi < b_hi
        return byte_swap(a[1]) < byte_swap(b[1])

    @always_inline
    def __le__(self, other: UUID) -> Bool:
        return not (other < self)

    @always_inline
    def __gt__(self, other: UUID) -> Bool:
        return other < self

    @always_inline
    def __ge__(self, other: UUID) -> Bool:
        return not (self < other)

    @always_inline
    def __hash__[H: Hasher](self, mut hasher: H):
        """Feed the 16 raw UUID bytes into a standard library `Hasher` as 2xUInt64.
        """
        var words = bitcast[DType.uint64, 2](self.bytes)
        hasher._update_with_simd(words)


def _comptime_parse_literal[s: StringLiteral]() -> SIMD[DType.uint8, 16]:
    """Compile-time UUID literal parser."""
    var b = StringSpan(s).as_bytes()
    var res = _parse_span_fast(b)
    debug_assert(res[1], "invalid compile-time UUID literal")
    return res[0]


# =============================================================================
# RFC 9562 §6.6 Standard Namespace IDs
# =============================================================================

comptime NAMESPACE_DNS = UUID(
    SIMD[DType.uint8, 16](
        0x6B,
        0xA7,
        0xB8,
        0x10,
        0x9D,
        0xAD,
        0x11,
        0xD1,
        0x80,
        0xB4,
        0x00,
        0xC0,
        0x4F,
        0xD4,
        0x30,
        0xC8,
    )
)
"""RFC 9562 §6.6 DNS namespace (`6ba7b810-9dad-11d1-80b4-00c04fd430c8`)."""

comptime NAMESPACE_URL = UUID(
    SIMD[DType.uint8, 16](
        0x6B,
        0xA7,
        0xB8,
        0x11,
        0x9D,
        0xAD,
        0x11,
        0xD1,
        0x80,
        0xB4,
        0x00,
        0xC0,
        0x4F,
        0xD4,
        0x30,
        0xC8,
    )
)
"""RFC 9562 §6.6 URL namespace (`6ba7b811-9dad-11d1-80b4-00c04fd430c8`)."""

comptime NAMESPACE_OID = UUID(
    SIMD[DType.uint8, 16](
        0x6B,
        0xA7,
        0xB8,
        0x12,
        0x9D,
        0xAD,
        0x11,
        0xD1,
        0x80,
        0xB4,
        0x00,
        0xC0,
        0x4F,
        0xD4,
        0x30,
        0xC8,
    )
)
"""RFC 9562 §6.6 ISO OID namespace (`6ba7b812-9dad-11d1-80b4-00c04fd430c8`)."""

comptime NAMESPACE_X500 = UUID(
    SIMD[DType.uint8, 16](
        0x6B,
        0xA7,
        0xB8,
        0x14,
        0x9D,
        0xAD,
        0x11,
        0xD1,
        0x80,
        0xB4,
        0x00,
        0xC0,
        0x4F,
        0xD4,
        0x30,
        0xC8,
    )
)
"""RFC 9562 §6.6 X.500 DN namespace (`6ba7b814-9dad-11d1-80b4-00c04fd430c8`)."""
