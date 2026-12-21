"""CPython stdlib `uuid` baseline benchmark on the same host for comparison.

Run with:
    python3 benchmark/bench_python.py
"""

import timeit
import uuid


def measure(label: str, stmt, number: int = 100_000) -> None:
    # Warmup
    for _ in range(1_000):
        stmt()
    elapsed_s = timeit.timeit(stmt, number=number)
    ns_per_op = (elapsed_s / number) * 1e9
    print(f"{label:32s} {ns_per_op:9.1f} ns/op")


def main() -> None:
    s_canonical = "550e8400-e29b-41d4-a716-446655440000"
    s_compact = "550e8400e29b41d4a716446655440000"
    s_urn = "urn:uuid:550e8400-e29b-41d4-a716-446655440000"
    u1 = uuid.UUID(s_canonical)
    u2 = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")

    print("CPython stdlib uuid benchmark:")
    measure("uuid.uuid1()", uuid.uuid1, 50_000)
    measure("uuid.uuid3(DNS, example)", lambda: uuid.uuid3(uuid.NAMESPACE_DNS, "www.example.com"), 100_000)
    measure("uuid.uuid4()", uuid.uuid4, 100_000)
    measure("uuid.uuid5(DNS, example)", lambda: uuid.uuid5(uuid.NAMESPACE_DNS, "www.example.com"), 100_000)
    if hasattr(uuid, "uuid6"):
        measure("uuid.uuid6()", uuid.uuid6, 50_000)
    if hasattr(uuid, "uuid7"):
        measure("uuid.uuid7()", uuid.uuid7, 100_000)
    measure("uuid.UUID(canonical)", lambda: uuid.UUID(s_canonical), 100_000)
    measure("uuid.UUID(compact)", lambda: uuid.UUID(s_compact), 100_000)
    measure("uuid.UUID(urn)", lambda: uuid.UUID(s_urn), 100_000)
    measure("str(uuid)", lambda: str(u1), 200_000)
    measure("uuid.hex", lambda: u1.hex, 200_000)
    measure("uuid.urn", lambda: u1.urn, 200_000)
    measure("hash(uuid)", lambda: hash(u1), 500_000)
    measure("u1 == u2", lambda: u1 == u2, 500_000)
    measure("u1 < u2", lambda: u1 < u2, 500_000)


if __name__ == "__main__":
    main()
