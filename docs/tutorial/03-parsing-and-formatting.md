---
title: 3. Parsing and formatting
section: Tutorial
order: 3
summary: Read UUIDs from text, handle bad input, and write them back as text or bytes.
---

# 3. Parsing and formatting

IDs arrive as text from URLs, logs and config files, in more than one spelling, and some of it is wrong. You want one value on the inside and control over how it goes out.

## Read text

`UUID.parse` raises on bad input. `UUID.try_parse` returns an empty `Optional`, which suits input you expect to be wrong some of the time.

```mojo
from uuid import UUID


def main() raises:
    var inputs: List[String] = [
        "550e8400-e29b-41d4-a716-446655440000",
        "550E8400E29B41D4A716446655440000",
        "{550e8400-e29b-41d4-a716-446655440000}",
        "urn:uuid:550e8400-e29b-41d4-a716-446655440000",
        "550e8400-e29b-41d4-a716",
    ]
    for text in inputs:
        var parsed = UUID.try_parse(text)
        if parsed:
            print("ok  ", parsed.value())
        else:
            print("bad ", text)

    try:
        _ = UUID.parse("hello")
    except e:
        print("error:", e)
```

<!-- output -->
```text
ok   550e8400-e29b-41d4-a716-446655440000
ok   550e8400-e29b-41d4-a716-446655440000
ok   550e8400-e29b-41d4-a716-446655440000
ok   550e8400-e29b-41d4-a716-446655440000
bad  550e8400-e29b-41d4-a716
error: invalid UUID string (length 5)
```

The four accepted forms are the 36-character dashed one, 32 hex digits, `{...}` in braces and `urn:uuid:...`. Case does not matter. All four parse to the same 16 bytes, so they print the same way.

## Write it back

```mojo
from std.collections import Array
from uuid import UUID


def main() raises:
    var u = UUID.parse("00112233-4455-6677-8899-aabbccddeeff")

    print(u)
    print(u.to_upper())
    print(u.to_hex())
    print(u.to_braced())
    print(u.to_urn())

    # No heap allocation: write into a buffer you already own.
    var buf = Array[UInt8, 36](fill=0)
    var span = Span(buf)
    u.format_into(span)
    print("first byte:", buf[0])

    # Binary forms.
    var be = u.to_bytes()
    var le = u.to_bytes_le()
    print("big-endian first 4:", be[0], be[1], be[2], be[3])
    print("GUID order first 4:", le[0], le[1], le[2], le[3])
    print("right decoder:", UUID.from_bytes_le(Span(le)) == u)
    print("wrong decoder:", UUID.from_bytes(Span(le)))
```

<!-- output -->
```text
00112233-4455-6677-8899-aabbccddeeff
00112233-4455-6677-8899-AABBCCDDEEFF
00112233445566778899aabbccddeeff
{00112233-4455-6677-8899-aabbccddeeff}
urn:uuid:00112233-4455-6677-8899-aabbccddeeff
first byte: 48
big-endian first 4: 0 17 34 51
GUID order first 4: 51 34 17 0
right decoder: True
wrong decoder: 33221100-5544-7766-8899-aabbccddeeff
```

`to_upper`, `to_hex`, `to_braced` and `to_urn` build a `String`. `format_into` and `to_ascii_bytes` fill a fixed buffer and allocate nothing, which helps in a logger or serializer.

## Common mistakes

Microsoft GUIDs store the first three fields little-endian. Bytes written by `to_bytes_le` must be read with `from_bytes_le`. The last line of the output shows that `from_bytes` accepts them without an error and returns a different UUID.

For `parse_canonical`, `parse_bytes`, `parse_comptime`, `UInt128` and field tuples, see [Parsing & Formatting](../parsing-and-formatting.md).

Next: [4. The same name, the same ID](04-name-based.md)
