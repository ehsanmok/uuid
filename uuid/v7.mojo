"""UUID version 7 (Unix Epoch time-ordered) generation per RFC 9562 §5.7.

UUID v7 embeds a 48-bit Unix millisecond timestamp in the most significant
bits, making UUIDs naturally sort chronologically as both raw bytes and strings:

    Bits  0-47  : unix_ts_ms (48-bit big-endian Unix milliseconds)
    Bits 48-51  : ver = 0111 (version 7)
    Bits 52-63  : rand_a (12-bit monotonic counter or random bits)
    Bits 64-65  : var = 10 (RFC 9562 variant)
    Bits 66-127 : rand_b (62 random bits)

Provides:
- `uuid7()`: Stateless single call using `clock_gettime(CLOCK_REALTIME)` and
  OS CSPRNG entropy.
- `uuid7_batch[N]()`: Single clock read + single OS CSPRNG syscall for `N`
  monotonically ordered v7 UUIDs.
- `V7Generator`: Caller-owned monotonic generator implementing RFC 9562 §6.2
  Method 1 with safe counter-overflow timestamp advancement and clock-rollback
  clamping, backed by a 4 KiB OS-CSPRNG `EntropyPool`.
- `uuid7_from_timestamp(ms, rand_a, rand_b)`: Deterministic constructor.
- `uuid7_extract_ms(u)`: Single-instruction 48-bit timestamp extraction.
"""

from std.bit import byte_swap
from std.collections import Array
from std.memory import bitcast
from uuid._platform import (
    EntropyPool,
    fill_os_random,
    now_unix_ms,
    os_random_16,
)
from uuid.core import UUID


@always_inline
def uuid7_from_timestamp(ms: UInt64, rand_a: UInt16, rand_b: UInt64) -> UUID:
    """Construct a UUID v7 from explicit timestamp and random/counter fields.

    Args:
        ms: 48-bit Unix timestamp in milliseconds.
        rand_a: 12-bit `rand_a` field (low 12 bits used).
        rand_b: 62-bit `rand_b` field (low 62 bits used).

    Returns:
        An RFC 9562 compliant UUID v7.
    """
    var hi_be = (
        ((ms & 0xFFFFFFFFFFFF) << 16) | UInt64(0x7000) | UInt64(rand_a & 0x0FFF)
    )
    var lo_be = UInt64(0x8000000000000000) | (rand_b & 0x3FFFFFFFFFFFFFFF)
    var pair = SIMD[DType.uint64, 2](byte_swap(hi_be), byte_swap(lo_be))
    return UUID(bitcast[DType.uint8, 16](pair))


@always_inline
def uuid7() raises -> UUID:
    """Generate a stateless time-ordered UUID v7 using OS clock and OS CSPRNG.

    For strict sub-millisecond monotonic ordering across rapid calls, use
    `V7Generator` or `uuid7_batch[N]()`.
    """
    var ms = now_unix_ms()
    var rnd = bitcast[DType.uint64, 2](os_random_16())
    return uuid7_from_timestamp(ms, UInt16(rnd[0] & 0x0FFF), rnd[1])


def uuid7_batch[N: Int]() raises -> Array[UUID, N]:
    """Generate `N` strictly monotonically ordered UUID v7 values in one OS call.

    Performs a single `clock_gettime` and a single OS CSPRNG fill for all `N`
    UUIDs, incrementing the 12-bit `rand_a` counter (and advancing `ms` on
    rollover) so `result[0] < result[1] < ... < result[N - 1]` always holds.
    """
    var result = Array[UUID, N](uninitialized=True)
    comptime if N > 0 and N <= 4:
        var ms = now_unix_ms()
        # Need 2 bytes for initial rand_a + 8 bytes per UUID for rand_b.
        var raw_buf = Array[UInt8, N * 8 + 8](uninitialized=True)
        var ptr = raw_buf.unsafe_ptr()
        fill_os_random(ptr, N * 8 + 8)
        var rand_a = UInt16(
            bitcast[DType.uint64, 1](ptr.unsafe_load[width=8, alignment=1](0))[
                0
            ]
            & 0x07FF
        )
        for i in range(N):
            var rand_b = bitcast[DType.uint64, 1](
                ptr.unsafe_load[width=8, alignment=1](8 + i * 8)
            )[0]
            result[i] = uuid7_from_timestamp(ms, rand_a, rand_b)
            rand_a += 1
            if rand_a > 0x0FFF:
                ms += 1
                rand_a = 0
    elif N > 4:
        var ms = now_unix_ms()
        var pool = EntropyPool()
        var rand_a = pool.next_u16() & 0x07FF
        for i in range(N):
            var rand_b = pool.next_u64()
            result[i] = uuid7_from_timestamp(ms, rand_a, rand_b)
            rand_a += 1
            if rand_a > 0x0FFF:
                ms += 1
                rand_a = 0
    return result^


struct V7Generator(Copyable, Movable):
    """Stateful UUID v7 generator guaranteeing strict sub-millisecond monotonicity.

    Implements RFC 9562 §6.2 Method 1 (Fixed-Bit-Length Dedicated Counter):
    - On each new millisecond, seeds the 12-bit `rand_a` counter with 11 random
      bits (MSB cleared to 0) so at least 2,048 monotonic increments fit before
      counter saturation.
    - Within the same millisecond (or on wall-clock rollback), increments
      `rand_a`; if `rand_a` exceeds `0x0FFF`, safely advances `_last_ms += 1`
      and resets `rand_a = 0` so strict ordering is never violated.
    - Backed by a caller-owned 4 KiB OS-CSPRNG `EntropyPool`.
    """

    var _pool: EntropyPool
    var _last_ms: UInt64
    var _rand_a: UInt16

    def __init__(out self):
        """Initialize the generator with zeroed state and a fresh entropy pool.
        """
        self._pool = EntropyPool()
        self._last_ms = 0
        self._rand_a = 0

    @always_inline
    def generate_at(mut self, ms: UInt64) raises -> UUID:
        """Generate the next strictly monotonic UUID v7 at timestamp `ms`."""
        var ts = ms & 0xFFFFFFFFFFFF
        if ts > self._last_ms:
            self._last_ms = ts
            self._rand_a = self._pool.next_u16() & 0x07FF
        else:
            self._rand_a += 1
            if self._rand_a > 0x0FFF:
                self._last_ms = (self._last_ms + 1) & 0xFFFFFFFFFFFF
                self._rand_a = 0
            ts = self._last_ms
        var rand_b = self._pool.next_u64()
        return uuid7_from_timestamp(ts, self._rand_a, rand_b)

    @always_inline
    def generate(mut self) raises -> UUID:
        """Generate the next strictly monotonic UUID v7."""
        return self.generate_at(now_unix_ms())


@always_inline
def uuid7_extract_ms(u: UUID) -> UInt64:
    """Extract the 48-bit Unix millisecond timestamp from a UUID v7."""
    var hi = byte_swap(bitcast[DType.uint64, 2](u.bytes)[0])
    return hi >> 16
