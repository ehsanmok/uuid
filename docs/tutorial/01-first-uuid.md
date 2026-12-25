---
title: 1. Your first UUIDs
section: Tutorial
order: 1
summary: Generate a random v4 and a time-ordered v7, and read what is inside them.
---

# 1. Your first UUIDs

You need an identifier that you can create on any machine without asking a database or a coordinator for the next number. A UUID is 16 bytes built for that.

## Make two IDs

`uuid4()` is random. `uuid7()` starts with the current time in milliseconds and fills most of the rest with random bits.

```mojo
from uuid import uuid4, uuid7, uuid7_extract_ms


def main() raises:
    var random_id = uuid4()
    var timed_id = uuid7()

    print("v4 version:", random_id.version())
    print("v7 version:", timed_id.version())
    print("RFC 9562 variant:", random_id.is_rfc9562(), timed_id.is_rfc9562())
    print("text length:", String(random_id).byte_length())
    print("made after 2020:", uuid7_extract_ms(timed_id) > 1_577_836_800_000)
```

<!-- output -->
```text
v4 version: 4
v7 version: 7
RFC 9562 variant: True True
text length: 36
made after 2020: True
```

Run it with `mojo -I . first.mojo` from a clone of the repository, or plain `mojo first.mojo` in a project that depends on `uuid`.

## Why it works

The program does not print the IDs themselves because they change on every run. A v4 looks like `9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d`: 32 hex digits in five groups. The first digit of the third group is the version (`4` here), and the first digit of the fourth group carries the variant, which is `8`, `9`, `a` or `b` for RFC 9562 UUIDs. `version()` and `is_rfc9562()` read those bits.

`UUID` is a plain value. You can copy it, compare it and print it, and there is nothing to free.

## Common mistakes

- `uuid4()` and `uuid7()` can raise, because they ask the operating system for random bytes. The function that calls them needs `raises` or a `try`.
- A UUID does not tell you which version you expected. Check `version()` before you read version-specific fields.

Next: [2. Time, randomness and versions](02-versions.md)
