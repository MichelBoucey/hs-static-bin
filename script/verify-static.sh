#!/bin/sh
# Verify that every artifact in the given directory is statically linked.
set -eu

usage() {
    echo "usage: $0 <artifact-dir>" >&2
    exit 2
}

[ "$#" -eq 1 ] || usage
dir=$1

[ -d "$dir" ] || {
    echo "error: artifact directory not found: $dir" >&2
    exit 1
}

command -v file >/dev/null 2>&1 || {
    echo "error: 'file' is required to verify artifacts" >&2
    exit 1
}

found=0
failed=0

for artifact in "$dir"/*; do
    [ -f "$artifact" ] || continue
    found=$((found + 1))

    description=$(file -b "$artifact")

    case $description in
        *"statically linked"*|*"static-pie linked"*) ;;
        *)
            echo "error: $artifact is not statically linked" >&2
            echo "       file: $description" >&2
            failed=1
            continue
            ;;
    esac

    if command -v readelf >/dev/null 2>&1; then
        if readelf -l "$artifact" 2>/dev/null | grep -q 'INTERP'; then
            echo "error: $artifact has a dynamic interpreter (INTERP)" >&2
            failed=1
            continue
        fi
    elif command -v ldd >/dev/null 2>&1; then
        # Force the C locale: ldd translates its "not a dynamic executable"
        # message and ldd may be the only inspector available.
        ldd_output=$(LC_ALL=C ldd "$artifact" 2>&1 || true)
        case $ldd_output in
            *"not a dynamic executable"*|*"statically linked"*) ;;
            *)
                echo "error: $artifact has dynamic dependencies" >&2
                printf '%s\n' "$ldd_output" | sed 's/^/       /' >&2
                failed=1
                continue
                ;;
        esac
    fi

    echo "OK: $artifact is statically linked"
done

if [ "$found" -eq 0 ]; then
    echo "error: no artifact found in $dir" >&2
    exit 1
fi

if [ "$failed" -ne 0 ]; then
    exit 1
fi

echo "OK: $found static artifact(s) verified in $dir"
