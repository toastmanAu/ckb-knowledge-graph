#!/usr/bin/env bash
#
# check-deps.sh — audit Python environment for ckb-knowledge-graph build
#
# Shows what's installed, what's missing, what's outdated. Non-destructive —
# does not install anything. Useful before committing to a long build.
#
# Usage:
#   ./scripts/check-deps.sh

set -uo pipefail

# Prefer the interpreter graphify was installed into
if [ -n "${GRAPHIFY_PYTHON:-}" ]; then
    PY="$GRAPHIFY_PYTHON"
elif [ -f .graphify_python ]; then
    PY="$(cat .graphify_python)"
elif command -v graphify >/dev/null 2>&1; then
    # Read shebang from graphify CLI
    PY=$(head -1 "$(command -v graphify)" | tr -d '#!' | awk '{print $1}')
else
    PY="python3"
fi
[ -z "$PY" ] && PY="python3"

ok()    { printf "  \033[32m✓\033[0m %s\n" "$1"; }
miss()  { printf "  \033[31m✗\033[0m %s — missing\n" "$1"; }
old()   { printf "  \033[33m!\033[0m %s — %s\n" "$1" "$2"; }

check() {
    local pkg="$1"
    local min="${2:-}"
    # First verify the import works at all
    if ! "$PY" -c "import $pkg" 2>/dev/null; then
        miss "$pkg"
        return 1
    fi
    # Then try to get a version — not every package exposes __version__
    local ver
    ver=$("$PY" -c "
import $pkg, importlib.metadata
try:
    print($pkg.__version__)
except AttributeError:
    try:
        print(importlib.metadata.version('$pkg'))
    except Exception:
        print('')
" 2>/dev/null || echo "")
    if [ -n "$min" ] && [ -n "$ver" ]; then
        local major
        major=$(echo "$ver" | cut -d. -f1)
        local need
        need=$(echo "$min" | cut -d. -f1)
        if [ "$major" -lt "$need" ] 2>/dev/null; then
            old "$pkg $ver" "need >= $min"
            return 2
        fi
    fi
    if [ -n "$ver" ]; then
        ok "$pkg $ver"
    else
        ok "$pkg (installed)"
    fi
}

echo "Python: $("$PY" --version 2>&1)"
echo ""
echo "Core build pipeline:"
check graphify
check networkx 3.0
check tree_sitter

echo ""
echo "Server (optional — only needed for bot/server features):"
check fastapi
check uvicorn
check httpx

echo ""
echo "Tree-sitter language parsers (automatic with graphifyy):"
for lang in python javascript typescript rust go c cpp java; do
    check "tree_sitter_${lang}" 2>/dev/null || true
done

echo ""
echo "System tools:"
command -v git >/dev/null 2>&1 && ok "git $(git --version | awk '{print $3}')" || miss "git"
command -v tar >/dev/null 2>&1 && ok "tar" || miss "tar"
command -v rsync >/dev/null 2>&1 && ok "rsync" || miss "rsync"
command -v gh >/dev/null 2>&1 && ok "gh $(gh --version 2>&1 | head -1 | awk '{print $3}')" || echo "  - gh (optional, only for cutting releases)"

echo ""
echo "Disk check:"
df -h . | awk 'NR==2 {print "  free space on build dir: " $4}'
