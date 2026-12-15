#!/usr/bin/env bash
set -euo pipefail

verify="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/verify.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/bin" "$fixture/project"
cat > "$fixture/bin/tofu" <<'TOFU'
#!/bin/sh
printf '%s\n' "$*" >> "$TRACE"
exit 91
TOFU
chmod +x "$fixture/bin/tofu"
export TRACE="$fixture/trace"
export PATH="$fixture/bin:$PATH"
cd "$fixture/project"

for args in typo extra; do
    status=0
    if [[ "$args" == typo ]]; then
        bash "$verify" --scan-onyl > "$fixture/result.log" 2>&1 || status=$?
    else
        bash "$verify" --scan-only extra > "$fixture/result.log" 2>&1 || status=$?
    fi
    if [[ "$status" != 2 || -e "$TRACE" ]]; then
        cat "$fixture/result.log" >&2
        printf 'Invalid arguments reached verification or had exit %s (expected 2)\n' "$status" >&2
        exit 1
    fi
    grep -F 'Usage:' "$fixture/result.log"
done

bash "$verify" --scan-only > "$fixture/result.log" 2>&1
test ! -e "$TRACE"
grep -F 'PASSED (0 em dashes)' "$fixture/result.log"
status=0
bash "$verify" > "$fixture/result.log" 2>&1 || status=$?
test "$status" -eq 91
grep -Fx 'fmt -check -recursive' "$TRACE"
