#!/usr/bin/env bash
#
# package-release.sh — create the ckb-graph.tar.gz release artifact
#
# Assumes you're in the root of a fully built graph: sources/ and graphify-out/
# both exist. Produces a single tarball ready to upload to GitHub Releases.
#
# Usage:
#   ./scripts/package-release.sh [version]
#
# Example:
#   ./scripts/package-release.sh v0.1.0

set -euo pipefail

VERSION="${1:-v0.1.0}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [ ! -d sources ] || [ ! -d graphify-out ]; then
    echo "ERROR: sources/ and/or graphify-out/ not found"
    echo "Run ./scripts/clone-sources.sh then ./scripts/build.sh first"
    exit 1
fi

if [ ! -f graphify-out/graph.json ]; then
    echo "ERROR: graphify-out/graph.json not found — build failed?"
    exit 1
fi

STAGING=$(mktemp -d)
trap 'rm -rf "$STAGING"' EXIT

BUNDLE_DIR="$STAGING/ckb-graph"
mkdir -p "$BUNDLE_DIR"

echo "Staging release to $BUNDLE_DIR..."

# Copy graph artifacts
cp -r graphify-out "$BUNDLE_DIR/graphify-out"

# Copy sources (largest component) — excluding any leftover .git
rsync -a --exclude='.git' --exclude='node_modules' --exclude='build' --exclude='target' \
    sources/ "$BUNDLE_DIR/sources/"

# Copy README, LICENSE, and scripts (for reproducibility)
cp README.md LICENSE "$BUNDLE_DIR/"
mkdir -p "$BUNDLE_DIR/scripts"
cp scripts/*.sh "$BUNDLE_DIR/scripts/" 2>/dev/null || true
cp -r server "$BUNDLE_DIR/server" 2>/dev/null || true

# Generate per-repo LICENSES.md
echo "Generating sources/LICENSES.md..."
{
    echo "# Source Repo Licenses"
    echo ""
    echo "Each included source repository retains its original license."
    echo "Below is a best-effort summary generated at release time."
    echo ""
    echo "If you spot a mistake, open an issue at:"
    echo "https://github.com/toastmanAu/ckb-knowledge-graph/issues"
    echo ""
    echo "| Repo | License | Evidence |"
    echo "|------|---------|----------|"

    find "$BUNDLE_DIR/sources" -maxdepth 3 -iname "LICENSE*" -type f | sort | while read -r lic; do
        rel=$(echo "$lic" | sed "s|$BUNDLE_DIR/sources/||")
        repo=$(dirname "$rel")
        # Detect license from first 40 lines
        license="unknown"
        head -40 "$lic" 2>/dev/null | grep -qi "MIT" && license="MIT"
        head -40 "$lic" 2>/dev/null | grep -qi "Apache License" && license="Apache-2.0"
        head -40 "$lic" 2>/dev/null | grep -qi "BSD " && license="BSD"
        head -40 "$lic" 2>/dev/null | grep -qi "GPL" && license="GPL"
        head -40 "$lic" 2>/dev/null | grep -qi "ISC" && license="ISC"
        head -40 "$lic" 2>/dev/null | grep -qi "Mozilla Public" && license="MPL-2.0"
        echo "| $repo | $license | sources/$rel |"
    done
} > "$BUNDLE_DIR/sources/LICENSES.md"

echo "Creating tarball..."
TARBALL="$ROOT/ckb-graph-${VERSION}.tar.gz"
tar -C "$STAGING" -czf "$TARBALL" ckb-graph

SIZE=$(du -h "$TARBALL" | cut -f1)
echo ""
echo "Done: $TARBALL ($SIZE)"
echo ""
echo "Next steps:"
echo "  gh release create $VERSION $TARBALL \\"
echo "    --title 'CKB Knowledge Graph $VERSION' \\"
echo "    --notes-file scripts/release-notes-${VERSION}.md"
