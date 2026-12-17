#!/usr/bin/env bash
set -euo pipefail

verify="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/verify.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/bin" "$fixture/project/tools/cli" "$fixture/scratch"

printf 'existing developer artifact\n' > "$fixture/project/tools/cli/pontifex"
cp "$fixture/project/tools/cli/pontifex" "$fixture/original"
printf '#!/bin/sh\nexit 0\n' > "$fixture/bin/tofu"
cat > "$fixture/bin/go" <<'GO'
#!/bin/sh
set -eu
[ "$1" = test ] && exit 0
[ "$1" = build ] && [ "$2" = -o ]
printf '%s\n' "$3" > "$BUILD_TARGET"
cat > "$3" <<'CLI'
#!/bin/sh
printf '%s\n' "$1" >> "$CALLS"
if [ "$1" = audit-chain ]; then
    exit "${AUDIT_EXIT:-0}"
fi
CLI
chmod +x "$3"
GO
chmod +x "$fixture/bin/"*
export PATH="$fixture/bin:$PATH"
export TMPDIR="$fixture/scratch" CALLS="$fixture/calls" BUILD_TARGET="$fixture/output"
cd "$fixture/project"
for expected in 7 0; do
    status=0
    AUDIT_EXIT="$expected" bash "$verify" > "$fixture/result" 2>&1 || status=$?
    test "$status" -eq "$expected"
    target="$(cat "$BUILD_TARGET")"
    if ! cmp -s "$fixture/original" tools/cli/pontifex; then
        echo "Verifier clobbered the existing Pontifex executable" >&2
        exit 1
    fi
    case "$target" in
        "$TMPDIR"/pontifex-verify.*/*) ;;
        *) printf 'Verifier used a non-temporary path: %s\n' "$target" >&2; exit 1 ;;
    esac
    test ! -e "$target"
    test ! -e "$(dirname -- "$target")"
done

printf 'audit-chain\naudit-chain\nverify-pki\n' > "$fixture/expected"
cmp "$fixture/expected" "$CALLS"
