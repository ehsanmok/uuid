#!/usr/bin/env bash
# Each tests/compile_fail/*.mojo must fail to compile, and the compiler output
# must contain the text after "# expect:" on the file's first line.
# Run from the repository root: pixi run test-compile-fail
set -u

failed=0
for f in tests/compile_fail/*.mojo; do
    expect=$(sed -n 's/^# expect: //p' "$f")
    out=$(mojo -I . "$f" 2>&1)
    status=$?
    if [ "$status" -eq 0 ]; then
        echo "FAIL $f: it compiled, expected an error containing: $expect"
        failed=1
    elif ! grep -qF -- "$expect" <<<"$out"; then
        echo "FAIL $f: the error does not contain: $expect"
        echo "$out"
        failed=1
    else
        echo "ok   $f"
    fi
done
exit "$failed"
