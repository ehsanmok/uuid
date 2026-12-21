"""UUID versions 1 and 6 (Gregorian time-based) per RFC 9562 §5.1 and §5.6.

- **UUID v1** stores a 60-bit count of 100-nanosecond intervals since the
  Gregorian reform epoch (`1582-10-15T00:00:00Z`) split across `time_low`,
  `time_mid`, and `time_hi_and_version`, followed by a 14-bit `clock_seq`
  and a 48-bit `node` identifier.
- **UUID v6** encodes the exact same timestamp, clock sequence, and node,
  but reorders the timestamp fields most-significant-bits-first so UUIDs sort
  chronologically as raw bytes and canonical strings.

Random node identifiers set the RFC 9562 §6.10 multicast bit (LSB of octet 0
of `node` = 1) to avoid colliding with IEEE 802 MAC addresses.
"""

from std.bit import byte_swap
from std.memory import bitcast
from uuid._platform import (
    GREGORIAN_EPOCH_OFFSET_100NS,
    EntropyPool,
    now_gregorian_100ns,
    os_random_16,
)
from uuid.core import UUID

comptime _NODE_MULTICAST_BIT: UInt64 = UInt64(1) << 40
comptime _NODE_MASK: UInt64 = (UInt64(1) << 48) - 1
comptime _TS_MASK_60: UInt64 = (UInt64(1) << 60) - 1


@always_inline
def uuid1_from_parts(
    timestamp_100ns: UInt64, clock_seq: UInt16, node: UInt64
) -> UUID:
    """Construct a UUID v1 from explicit timestamp, clock sequence, and node.

    Args:
        timestamp_100ns: 60-bit Gregorian 100-ns timestamp.
        clock_seq: 14-bit clock sequence.
        node: 48-bit node identifier.

    Returns:
        An RFC 9562 compliant UUID v1.
    """
    var ts = timestamp_100ns & _TS_MASK_60
    var time_low = ts & 0xFFFFFFFF
    var time_mid = (ts >> 32) & 0xFFFF
    var time_hi = (ts >> 48) & 0x0FFF

    var hi_be = (time_low << 32) | (time_mid << 16) | UInt64(0x1000) | time_hi
    var lo_be = (
        UInt64(0x8000000000000000)
        | (UInt64(clock_seq & 0x3FFF) << 48)
        | (node & _NODE_MASK)
    )
    var pair = SIMD[DType.uint64, 2](byte_swap(hi_be), byte_swap(lo_be))
    return UUID(bitcast[DType.uint8, 16](pair))


@always_inline
def uuid6_from_parts(
    timestamp_100ns: UInt64, clock_seq: UInt16, node: UInt64
) -> UUID:
    """Construct a UUID v6 from explicit timestamp, clock sequence, and node.

    Args:
        timestamp_100ns: 60-bit Gregorian 100-ns timestamp.
        clock_seq: 14-bit clock sequence.
        node: 48-bit node identifier.

    Returns:
        An RFC 9562 compliant UUID v6 (chronologically sortable).
    """
    var ts = timestamp_100ns & _TS_MASK_60
    var time_high = (ts >> 28) & 0xFFFFFFFF
    var time_mid = (ts >> 12) & 0xFFFF
    var time_low = ts & 0x0FFF

    var hi_be = (time_high << 32) | (time_mid << 16) | UInt64(0x6000) | time_low
    var lo_be = (
        UInt64(0x8000000000000000)
        | (UInt64(clock_seq & 0x3FFF) << 48)
        | (node & _NODE_MASK)
    )
    var pair = SIMD[DType.uint64, 2](byte_swap(hi_be), byte_swap(lo_be))
    return UUID(bitcast[DType.uint8, 16](pair))


@always_inline
def uuid1_extract_timestamp_100ns(u: UUID) -> UInt64:
    """Extract the 60-bit Gregorian 100-ns timestamp from a UUID v1."""
    var hi = byte_swap(bitcast[DType.uint64, 2](u.bytes)[0])
    var time_low = (hi >> 32) & 0xFFFFFFFF
    var time_mid = (hi >> 16) & 0xFFFF
    var time_hi = hi & 0x0FFF
    return (time_hi << 48) | (time_mid << 32) | time_low


@always_inline
def uuid6_extract_timestamp_100ns(u: UUID) -> UInt64:
    """Extract the 60-bit Gregorian 100-ns timestamp from a UUID v6."""
    var hi = byte_swap(bitcast[DType.uint64, 2](u.bytes)[0])
    var time_high = (hi >> 32) & 0xFFFFFFFF
    var time_mid = (hi >> 16) & 0xFFFF
    var time_low = hi & 0x0FFF
    return (time_high << 28) | (time_mid << 12) | time_low


@always_inline
def uuid1_extract_unix_ms(u: UUID) -> UInt64:
    """Extract the Unix millisecond timestamp from a UUID v1."""
    var ts = uuid1_extract_timestamp_100ns(u)
    if ts < GREGORIAN_EPOCH_OFFSET_100NS:
        return 0
    return (ts - GREGORIAN_EPOCH_OFFSET_100NS) // 10_000


@always_inline
def uuid6_extract_unix_ms(u: UUID) -> UInt64:
    """Extract the Unix millisecond timestamp from a UUID v6."""
    var ts = uuid6_extract_timestamp_100ns(u)
    if ts < GREGORIAN_EPOCH_OFFSET_100NS:
        return 0
    return (ts - GREGORIAN_EPOCH_OFFSET_100NS) // 10_000


@always_inline
def uuid6_from_v1(u: UUID) -> UUID:
    """Losslessly convert a UUID v1 into its equivalent UUID v6."""
    return uuid6_from_parts(
        uuid1_extract_timestamp_100ns(u), u.clock_seq(), u.node()
    )


@always_inline
def uuid1_from_v6(u: UUID) -> UUID:
    """Losslessly convert a UUID v6 into its equivalent UUID v1."""
    return uuid1_from_parts(
        uuid6_extract_timestamp_100ns(u), u.clock_seq(), u.node()
    )


@always_inline
def _random_multicast_node(raw: UInt64) -> UInt64:
    return (raw & _NODE_MASK) | _NODE_MULTICAST_BIT


def uuid1(node: UInt64 = 0, use_custom_node: Bool = False) raises -> UUID:
    """Generate a stateless UUID v1 using current Gregorian time and OS CSPRNG.

    For monotonic clock-sequence management across rapid calls or clock
    rollbacks, reuse a `V1Generator` instance instead.
    """
    var ts = now_gregorian_100ns()
    var rnd = bitcast[DType.uint64, 2](os_random_16())
    var clock_seq = UInt16(rnd[0] & 0x3FFF)
    var node_id = (
        node & _NODE_MASK
    ) if use_custom_node else _random_multicast_node(rnd[1])
    return uuid1_from_parts(ts, clock_seq, node_id)


def uuid6(node: UInt64 = 0, use_custom_node: Bool = False) raises -> UUID:
    """Generate a stateless UUID v6 using current Gregorian time and OS CSPRNG.

    For strict monotonicity across rapid calls or clock rollbacks, reuse a
    `V6Generator` instance instead.
    """
    var ts = now_gregorian_100ns()
    var rnd = bitcast[DType.uint64, 2](os_random_16())
    var clock_seq = UInt16(rnd[0] & 0x3FFF)
    var node_id = (
        node & _NODE_MASK
    ) if use_custom_node else _random_multicast_node(rnd[1])
    return uuid6_from_parts(ts, clock_seq, node_id)


struct V1Generator(Copyable, Movable):
    """Stateful UUID v1 generator with monotonic clock-sequence management."""

    var _pool: EntropyPool
    var _last_ts: UInt64
    var _clock_seq: UInt16
    var _node: UInt64
    var _initialized: Bool

    def __init__(out self):
        """Initialize a V1Generator with a random RFC 9562 §6.10 multicast node.
        """
        self._pool = EntropyPool()
        self._last_ts = 0
        self._clock_seq = 0
        self._node = 0
        self._initialized = False

    def __init__(out self, node: UInt64, clock_seq: UInt16 = 0):
        """Initialize a V1Generator with an explicit 48-bit node and clock sequence.
        """
        self._pool = EntropyPool()
        self._last_ts = 0
        self._clock_seq = clock_seq & 0x3FFF
        self._node = node & _NODE_MASK
        self._initialized = True

    def _ensure_init(mut self) raises:
        if not self._initialized:
            self._clock_seq = self._pool.next_u16() & 0x3FFF
            self._node = _random_multicast_node(self._pool.next_u64())
            self._initialized = True

    @always_inline
    def generate_at(mut self, timestamp_100ns: UInt64) raises -> UUID:
        """Generate a v1 UUID at an explicit 100-ns Gregorian timestamp."""
        self._ensure_init()
        var ts = timestamp_100ns & _TS_MASK_60
        if ts <= self._last_ts:
            self._clock_seq = (self._clock_seq + 1) & 0x3FFF
            if ts == self._last_ts:
                ts = (self._last_ts + 1) & _TS_MASK_60
            else:
                ts = self._last_ts
        self._last_ts = ts
        return uuid1_from_parts(ts, self._clock_seq, self._node)

    @always_inline
    def generate(mut self) raises -> UUID:
        """Generate the next UUID v1."""
        return self.generate_at(now_gregorian_100ns())


struct V6Generator(Copyable, Movable):
    """Stateful UUID v6 generator with strict chronological monotonicity."""

    var _pool: EntropyPool
    var _last_ts: UInt64
    var _clock_seq: UInt16
    var _node: UInt64
    var _initialized: Bool

    def __init__(out self):
        """Initialize a V6Generator with a random RFC 9562 §6.10 multicast node.
        """
        self._pool = EntropyPool()
        self._last_ts = 0
        self._clock_seq = 0
        self._node = 0
        self._initialized = False

    def __init__(out self, node: UInt64, clock_seq: UInt16 = 0):
        """Initialize a V6Generator with an explicit 48-bit node and clock sequence.
        """
        self._pool = EntropyPool()
        self._last_ts = 0
        self._clock_seq = clock_seq & 0x3FFF
        self._node = node & _NODE_MASK
        self._initialized = True

    def _ensure_init(mut self) raises:
        if not self._initialized:
            self._clock_seq = self._pool.next_u16() & 0x3FFF
            self._node = _random_multicast_node(self._pool.next_u64())
            self._initialized = True

    @always_inline
    def generate_at(mut self, timestamp_100ns: UInt64) raises -> UUID:
        """Generate a monotonically ordered v6 UUID at an explicit Gregorian timestamp.
        """
        self._ensure_init()
        var ts = timestamp_100ns & _TS_MASK_60
        if ts <= self._last_ts:
            # Advance timestamp by 1 tick (or increment clock_seq on rollback)
            # to preserve strict v6 byte-order monotonicity.
            if self._clock_seq == 0x3FFF:
                ts = (self._last_ts + 1) & _TS_MASK_60
                self._clock_seq = 0
            else:
                ts = self._last_ts
                self._clock_seq += 1
        self._last_ts = ts
        return uuid6_from_parts(ts, self._clock_seq, self._node)

    @always_inline
    def generate(mut self) raises -> UUID:
        """Generate the next strictly monotonic UUID v6."""
        return self.generate_at(now_gregorian_100ns())
