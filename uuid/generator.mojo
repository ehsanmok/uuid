"""Unified caller-owned `Generator` for all RFC 9562 UUID versions (v1–v8).

Combines a shared 4 KiB OS-CSPRNG `EntropyPool` with monotonic state for
time-ordered UUIDs (v1, v6, v7) so applications can instantiate one generator
per worker/thread and generate any RFC 9562 version at peak speed with zero
hidden global state.
"""

from std.collections import Array
from uuid._platform import (
    EntropyPool,
    now_gregorian_100ns,
    now_unix_ms,
)
from uuid.core import UUID
from uuid.v1_v6 import uuid1_from_parts, uuid6_from_parts
from uuid.v3_v5 import uuid3, uuid5
from uuid.v4 import _stamp_v4
from uuid.v7 import uuid7_from_timestamp
from uuid.v8 import uuid8, uuid8_from_bytes

comptime _NODE_MULTICAST_BIT: UInt64 = UInt64(1) << 40
comptime _NODE_MASK: UInt64 = (UInt64(1) << 48) - 1
comptime _TS_MASK_60: UInt64 = (UInt64(1) << 60) - 1


struct Generator(Copyable, Movable):
    """High-throughput unified RFC 9562 UUID generator (v1, v3, v4, v5, v6, v7, v8).

    Owns a single 4 KiB OS-CSPRNG `EntropyPool` and monotonic counters for
    v1/v6 Gregorian timestamps and v7 Unix millisecond timestamps.
    """

    var _pool: EntropyPool
    var _v1_last_ts: UInt64
    var _v1_clock_seq: UInt16
    var _v6_last_ts: UInt64
    var _v6_clock_seq: UInt16
    var _node: UInt64
    var _node_initialized: Bool
    var _v7_last_ms: UInt64
    var _v7_rand_a: UInt16

    def __init__(out self):
        """Create a Generator with a random RFC 9562 §6.10 multicast node."""
        self._pool = EntropyPool()
        self._v1_last_ts = 0
        self._v1_clock_seq = 0
        self._v6_last_ts = 0
        self._v6_clock_seq = 0
        self._node = 0
        self._node_initialized = False
        self._v7_last_ms = 0
        self._v7_rand_a = 0

    def __init__(out self, node: UInt64, clock_seq: UInt16 = 0):
        """Create a Generator with an explicit 48-bit node and initial clock sequence.
        """
        self._pool = EntropyPool()
        self._v1_last_ts = 0
        self._v1_clock_seq = clock_seq & 0x3FFF
        self._v6_last_ts = 0
        self._v6_clock_seq = clock_seq & 0x3FFF
        self._node = node & _NODE_MASK
        self._node_initialized = True
        self._v7_last_ms = 0
        self._v7_rand_a = 0

    def _ensure_node(mut self) raises:
        if not self._node_initialized:
            var seq = self._pool.next_u16() & 0x3FFF
            self._v1_clock_seq = seq
            self._v6_clock_seq = seq
            self._node = (
                self._pool.next_u64() & _NODE_MASK
            ) | _NODE_MULTICAST_BIT
            self._node_initialized = True

    @always_inline
    def v1(mut self) raises -> UUID:
        """Generate a Gregorian time-based UUID v1."""
        self._ensure_node()
        var ts = now_gregorian_100ns() & _TS_MASK_60
        if ts <= self._v1_last_ts:
            self._v1_clock_seq = (self._v1_clock_seq + 1) & 0x3FFF
            if ts == self._v1_last_ts:
                ts = (self._v1_last_ts + 1) & _TS_MASK_60
            else:
                ts = self._v1_last_ts
        self._v1_last_ts = ts
        return uuid1_from_parts(ts, self._v1_clock_seq, self._node)

    @always_inline
    def v3(self, namespace: UUID, name: StringSpan) -> UUID:
        """Generate a deterministic MD5 name-based UUID v3."""
        return uuid3(namespace, name)

    @always_inline
    def v4(mut self) raises -> UUID:
        """Generate a cryptographically random UUID v4 from the buffered CSPRNG.
        """
        return _stamp_v4(self._pool.next_16())

    def v4_batch[N: Int](mut self) raises -> Array[UUID, N]:
        """Generate `N` random UUID v4 values from the buffered CSPRNG."""
        var result = Array[UUID, N](uninitialized=True)
        for i in range(N):
            result[i] = _stamp_v4(self._pool.next_16())
        return result^

    @always_inline
    def v5(self, namespace: UUID, name: StringSpan) -> UUID:
        """Generate a deterministic SHA-1 name-based UUID v5."""
        return uuid5(namespace, name)

    @always_inline
    def v6(mut self) raises -> UUID:
        """Generate a strictly monotonic reordered Gregorian UUID v6."""
        self._ensure_node()
        var ts = now_gregorian_100ns() & _TS_MASK_60
        if ts <= self._v6_last_ts:
            if self._v6_clock_seq == 0x3FFF:
                ts = (self._v6_last_ts + 1) & _TS_MASK_60
                self._v6_clock_seq = 0
            else:
                ts = self._v6_last_ts
                self._v6_clock_seq += 1
        self._v6_last_ts = ts
        return uuid6_from_parts(ts, self._v6_clock_seq, self._node)

    @always_inline
    def v7(mut self) raises -> UUID:
        """Generate a strictly monotonic Unix-ms time-ordered UUID v7."""
        var ts = now_unix_ms() & 0xFFFFFFFFFFFF
        if ts > self._v7_last_ms:
            self._v7_last_ms = ts
            self._v7_rand_a = self._pool.next_u16() & 0x07FF
        else:
            self._v7_rand_a += 1
            if self._v7_rand_a > 0x0FFF:
                self._v7_last_ms = (self._v7_last_ms + 1) & 0xFFFFFFFFFFFF
                self._v7_rand_a = 0
            ts = self._v7_last_ms
        return uuid7_from_timestamp(ts, self._v7_rand_a, self._pool.next_u64())

    def v7_batch[N: Int](mut self) raises -> Array[UUID, N]:
        """Generate `N` strictly monotonic UUID v7 values from the buffered CSPRNG.
        """
        var result = Array[UUID, N](uninitialized=True)
        for i in range(N):
            result[i] = self.v7()
        return result^

    @always_inline
    def v8(self, custom_a: UInt64, custom_b: UInt16, custom_c: UInt64) -> UUID:
        """Generate a custom UUID v8 from explicit RFC 9562 §5.8 fields."""
        return uuid8(custom_a, custom_b, custom_c)

    @always_inline
    def v8_from_bytes(self, bytes: SIMD[DType.uint8, 16]) -> UUID:
        """Generate a custom UUID v8 from 16 raw bytes."""
        return uuid8_from_bytes(bytes)
