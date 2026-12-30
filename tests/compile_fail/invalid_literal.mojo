# expect: invalid compile-time UUID literal
from uuid import UUID


def main() raises:
    var id = UUID.parse_comptime["not-a-uuid"]()
    print(id)
