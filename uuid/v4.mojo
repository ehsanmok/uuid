"""UUID version 4 (random) generation per RFC 9562 §5.4.

Provides three ergonomic tiers depending on throughput needs:

- `uuid4()`: Stateless single call backed directly by OS CSPRNG (`getrandom`
  on Linux, `arc4random_buf` on macOS) — zero global state, fork-safe.
- `uuid4_batch[N]()`: Single OS CSPRNG syscall for all `N * 16` bytes + SIMD
  version/variant stamping.
- `V4Generator`: Caller-owned 4 KiB OS-CSPRNG buffer (~2–4 ns per UUID).
"""

from std.collections import Array
from uuid._platform import EntropyPool, fill_os_random, os_random_16
from uuid.core import UUID


@always_inline
def _stamp_v4(raw: SIMD[DType.uint8, 16]) -> UUID:
    """Stamp RFC 9562 version 4 and variant `0b10` bits onto 16 random bytes."""
    var b = raw
    b[6] = (b[6] & 0x0F) | 0x40
    b[8] = (b[8] & 0x3F) | 0x80
    return UUID(b)


@always_inline
def uuid4() raises -> UUID:
    """Generate a cryptographically random UUID version 4 per RFC 9562 §5.4.

    Reads 16 bytes directly from the OS CSPRNG (`getrandom` on Linux,
    `arc4random_buf` on macOS) and stamps version 4 and RFC 9562 variant bits.
    """
    return _stamp_v4(os_random_16())


def uuid4_batch[N: Int]() raises -> Array[UUID, N]:
    """Generate `N` random UUID v4 values using a single OS CSPRNG call.

    For `N <= 4`, reads `16 * N` bytes directly from the OS CSPRNG.
    For `N > 4`, seeds a stack-local RFC 8439 ChaCha20 CSPRNG with a single
    44-byte OS CSPRNG call and expands all `N` UUIDs via 8-wide SIMD ChaCha20.

    Parameters:
        N: Number of UUIDs to generate (compile-time constant >= 0).

    Returns:
        An `Array[UUID, N]` of independently random RFC 9562 v4 UUIDs.
    """
    var result = Array[UUID, N](uninitialized=True)
    comptime if N > 0 and N <= 4:
        var raw_buf = Array[UInt8, N * 16](uninitialized=True)
        var ptr = raw_buf.unsafe_ptr()
        fill_os_random(ptr, N * 16)
        for i in range(N):
            result[i] = _stamp_v4(
                ptr.unsafe_load[width=16, alignment=1](i * 16)
            )
    elif N > 4:
        var pool = EntropyPool()
        for i in range(N):
            result[i] = _stamp_v4(pool.next_16())
    return result^


struct V4Generator(Copyable, Movable):
    """High-throughput caller-owned UUID v4 generator backed by a 4 KiB OS-CSPRNG pool.

    Amortizes OS CSPRNG syscalls across 256 UUIDs per refill (~2–4 ns/UUID)
    while remaining completely lock-free, fork-safe, and cryptographically secure.
    """

    var _pool: EntropyPool

    def __init__(out self):
        self._pool = EntropyPool()

    @always_inline
    def generate(mut self) raises -> UUID:
        """Generate the next cryptographically random UUID v4."""
        return _stamp_v4(self._pool.next_16())

    def generate_batch[N: Int](mut self) raises -> Array[UUID, N]:
        """Generate `N` random UUID v4 values from the generator's entropy pool.
        """
        var result = Array[UUID, N](uninitialized=True)
        for i in range(N):
            result[i] = _stamp_v4(self._pool.next_16())
        return result^
