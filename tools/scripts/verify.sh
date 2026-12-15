#!/usr/bin/env bash
set -euo pipefail

if (( $# > 1 )) || { (( $# == 1 )) && [[ "$1" != "--scan-only" ]]; }; then
    printf 'Usage: %s [--scan-only]\n' "$0" >&2
    exit 2
fi

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}================================================================================${NC}"
echo -e "${BLUE}PONTIFEX PLANETARY TRANSIT FABRIC VERIFICATION HARNESS${NC}"
echo -e "${BLUE}================================================================================${NC}"

# Step 1: Em Dash Absence Assertion (Zero tolerance)
echo -n "[1/7] Scanning codebase for forbidden em dashes... "
python3 <<'PY_SCAN'
import os
import sys
from pathlib import Path

skip = {".git", ".terraform", ".generated", "bin"}

def scan_error(exc):
    raise exc

violations = []
for root, dirs, files in os.walk(".", onerror=scan_error):
    dirs[:] = sorted(set(dirs) - skip)
    for name in sorted(files):
        path = Path(root, name)
        if path.is_file() and b"\xe2\x80\x94" in path.read_bytes():
            violations.append(path)

for path in violations:
    print(f"Em dash detected in: {path}", file=sys.stderr)
sys.exit(bool(violations))
PY_SCAN
echo -e "${GREEN}PASSED (0 em dashes)${NC}"

if [[ "${1:-}" == "--scan-only" ]]; then
    exit 0
fi

# Step 2: OpenTofu Format Check
echo -n "[2/7] Running OpenTofu format check... "
tofu fmt -check -recursive > /dev/null
echo -e "${GREEN}PASSED${NC}"

# Step 3: OpenTofu Syntax and Static Validation
echo -n "[3/7] Running OpenTofu structural validation... "
tofu validate > /dev/null
echo -e "${GREEN}PASSED${NC}"

# Step 4: OpenTofu Native Test Suites
echo "[4/7] Executing OpenTofu native test suites (.tftest.hcl)..."
tofu test
echo -e "${GREEN}OpenTofu test suites passed${NC}"

# Step 5: OpenTofu Local Synthesis and Apply
echo -n "[5/7] Compiling planetary manifests via OpenTofu apply... "
tofu apply -auto-approve > /dev/null
echo -e "${GREEN}PASSED${NC}"

# Step 6: Go CLI Test Suite
echo "[6/7] Running Go CLI test harness..."
(cd tools/cli && go test -v ./...)
echo -e "${GREEN}Go test harness passed${NC}"

# Step 7: CLI Audit and Inspection Pass
echo "[7/7] Running Pontifex CLI verification pass..."
(cd tools/cli && go build -o pontifex .)
./tools/cli/pontifex audit-chain
./tools/cli/pontifex verify-pki | tail -n 5
rm -f ./tools/cli/pontifex
echo -e "${GREEN}CLI verification passed${NC}"

echo -e "${GREEN}================================================================================${NC}"
echo -e "${GREEN}ALL VERIFICATION GATES PASSED (100% CLEAN)${NC}"
echo -e "${GREEN}================================================================================${NC}"
