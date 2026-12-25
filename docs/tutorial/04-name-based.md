---
title: 4. The same name, the same ID
section: Tutorial
order: 4
summary: Derive deterministic v5 and v3 UUIDs from a namespace and a name.
---

# 4. The same name, the same ID

Two services import the same record and must give it the same ID without talking to each other. A name-based UUID is computed from the data, so both arrive at the same answer.

![A namespace UUID and a name are concatenated, hashed, and stamped with version and variant bits](../diagrams/name-based.excalidraw.svg)

Follow the diagram from the left. The namespace says what kind of name this is. Its 16 bytes are put in front of the name, the result is hashed, and 16 bytes of the hash become the UUID after the version and variant bits are set. `uuid5` hashes with SHA-1 and `uuid3` with MD5.

## See what changes the answer

```mojo
from uuid import NAMESPACE_DNS, NAMESPACE_URL, uuid3, uuid5


def main():
    print(uuid5(NAMESPACE_DNS, "www.example.com"))
    print(uuid5(NAMESPACE_DNS, "www.example.com"))
    print(uuid5(NAMESPACE_DNS, "WWW.example.com"))
    print(uuid5(NAMESPACE_URL, "www.example.com"))
    print(uuid3(NAMESPACE_DNS, "www.example.com"))
```

<!-- output -->
```text
2ed6657d-e927-568b-95e1-2665a8aea6a2
2ed6657d-e927-568b-95e1-2665a8aea6a2
ceb6936f-3062-5831-8f42-c7d000fbdb2d
b63cdfa4-3df9-568e-97ae-006c5b8fd652
5df41881-3aed-3515-88a7-2f4a814cf09e
```

The first two lines match because the inputs match. A capital letter, another namespace or the other hash gives an unrelated ID. The first and last values are the test vectors in RFC 9562 Appendix A.

The library ships `NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID` and `NAMESPACE_X500` from RFC 9562.

## Your own namespace

A namespace is any UUID, so you can derive one and scope names under it.

```mojo
from uuid import NAMESPACE_URL, UUID, uuid5


def order_id(tenant_ns: UUID, order_number: String) -> UUID:
    return uuid5(tenant_ns, "order:" + order_number)


def main():
    # One namespace per tenant, itself derived from a stable name.
    var acme = uuid5(NAMESPACE_URL, "https://acme.example")
    var globex = uuid5(NAMESPACE_URL, "https://globex.example")

    print("acme   1001:", order_id(acme, "1001"))
    print("acme   1001:", order_id(acme, "1001"))
    print("globex 1001:", order_id(globex, "1001"))
```

<!-- output -->
```text
acme   1001: f33ab8a9-0698-52ac-b746-02a3412be5d2
acme   1001: f33ab8a9-0698-52ac-b746-02a3412be5d2
globex 1001: cc1ca675-2dec-5fbe-bd24-56de1b46fbbd
```

Order 1001 exists for both tenants and the IDs still differ.

## Common mistakes

- The name is hashed byte for byte. Normalize case, whitespace and trailing slashes before you hash, or one thing gets two IDs.
- A v5 is not a secret. Anyone who knows the namespace and can guess the name can compute it. Use v4 for tokens.
- Prefer `uuid5` for new data and keep `uuid3` for systems that already use it.

Next: [5. Generators and batches](05-generators-and-batches.md)
