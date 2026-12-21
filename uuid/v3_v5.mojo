"""UUID versions 3 (MD5) and 5 (SHA-1) name-based generation per RFC 9562.

Deterministic UUIDs derived by hashing a namespace UUID concatenated with a
name byte sequence:

- `uuid3(namespace, name)`: MD5 hash (RFC 9562 §5.3).
- `uuid5(namespace, name)`: SHA-1 hash, truncated to first 16 bytes (RFC 9562 §5.5,
  recommended over v3 for new applications).

Uses pure-Mojo zero-allocation MD5 and SHA-1 with a single-block fast path for
names up to 39 bytes.
"""

from uuid._hash import md5_namespace_name, sha1_namespace_name_16
from uuid.core import UUID


@always_inline
def uuid3_bytes(namespace: UUID, name: Span[UInt8, _]) -> UUID:
    """Generate a deterministic UUID v3 (MD5) from a namespace and raw name bytes.
    """
    var digest = md5_namespace_name(namespace.bytes, name)
    digest[6] = (digest[6] & 0x0F) | 0x30
    digest[8] = (digest[8] & 0x3F) | 0x80
    return UUID(digest)


@always_inline
def uuid3(namespace: UUID, name: StringSpan) -> UUID:
    """Generate a deterministic UUID v3 (MD5) per RFC 9562 §5.3.

    Args:
        namespace: A namespace UUID (e.g. `NAMESPACE_DNS`, `NAMESPACE_URL`).
        name: The name string within that namespace.

    Returns:
        A deterministic UUID with version 3 and RFC 9562 variant.
    """
    return uuid3_bytes(namespace, name.as_bytes())


@always_inline
def uuid5_bytes(namespace: UUID, name: Span[UInt8, _]) -> UUID:
    """Generate a deterministic UUID v5 (SHA-1) from a namespace and raw name bytes.
    """
    var digest = sha1_namespace_name_16(namespace.bytes, name)
    digest[6] = (digest[6] & 0x0F) | 0x50
    digest[8] = (digest[8] & 0x3F) | 0x80
    return UUID(digest)


@always_inline
def uuid5(namespace: UUID, name: StringSpan) -> UUID:
    """Generate a deterministic UUID v5 (SHA-1) per RFC 9562 §5.5.

    Args:
        namespace: A namespace UUID (e.g. `NAMESPACE_DNS`, `NAMESPACE_URL`).
        name: The name string within that namespace.

    Returns:
        A deterministic UUID with version 5 and RFC 9562 variant.
    """
    return uuid5_bytes(namespace, name.as_bytes())
