#!/usr/bin/env bash
#
# build.sh — run the full graph build pipeline
#
# Reproduces the AST + semantic extraction + clustering pipeline documented
# in the README. Expects sources/ to exist (run clone-sources.sh first).
#
# Usage:
#   ./scripts/build.sh
#
# Environment:
#   GRAPHIFY_PYTHON  Override Python interpreter (default: autodetect)
#
# Expect 30-60 minutes on a modern CPU for 60k+ node graphs. Most time is
# spent in the Leiden community-detection step which is single-threaded.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [ ! -d sources ]; then
    echo "ERROR: sources/ directory not found"
    echo "Run ./scripts/clone-sources.sh first"
    exit 1
fi

# ── Detect Python with graphify installed ───────────────────────────────────

if [ -n "${GRAPHIFY_PYTHON:-}" ]; then
    PY="$GRAPHIFY_PYTHON"
elif command -v graphify >/dev/null 2>&1; then
    PY=$(head -1 "$(command -v graphify)" | tr -d '#!')
else
    PY="python3"
fi

echo "Checking Python deps (non-destructive)..."

have_import() {
    "$PY" -c "import $1" 2>/dev/null
}

get_version() {
    "$PY" -c "
import importlib.metadata
try:
    print(importlib.metadata.version('$1'))
except Exception:
    print('')
" 2>/dev/null
}

NEED_INSTALL=()

if have_import graphify; then
    echo "  have: graphify $(get_version graphifyy)"
else
    NEED_INSTALL+=(graphifyy)
fi

if have_import networkx; then
    NX_VER=$(get_version networkx)
    NX_MAJOR=$(echo "$NX_VER" | cut -d. -f1)
    if [ "$NX_MAJOR" -ge 3 ] 2>/dev/null; then
        echo "  have: networkx $NX_VER"
    else
        echo "  old:  networkx $NX_VER (need >= 3.0) — will upgrade"
        NEED_INSTALL+=("networkx>=3.0")
    fi
else
    NEED_INSTALL+=(networkx)
fi

if [ ${#NEED_INSTALL[@]} -gt 0 ]; then
    echo "  installing: ${NEED_INSTALL[*]}"
    pip install --quiet --upgrade "${NEED_INSTALL[@]}"
else
    echo "  all deps present — skipping install"
fi

mkdir -p graphify-out

# ── Step 1: Detect files ────────────────────────────────────────────────────

echo ""
echo "[1/4] Detecting files..."
"$PY" -c "
import json
from graphify.detect import detect
from pathlib import Path
result = detect(Path('sources'))
Path('.graphify_detect.json').write_text(json.dumps(result))
print(f'  Total: {result[\"total_files\"]} files, ~{result[\"total_words\"]:,} words')
print(f'  Code:  {len(result[\"files\"].get(\"code\", []))}')
print(f'  Docs:  {len(result[\"files\"].get(\"document\", []))}')
"

# ── Step 2: AST extraction (free, deterministic) ────────────────────────────

echo ""
echo "[2/4] AST extraction (tree-sitter, no LLM tokens)..."
"$PY" -c "
import json
from graphify.extract import collect_files, extract
from pathlib import Path

detect = json.loads(Path('.graphify_detect.json').read_text())
code_files = []
for f in detect.get('files', {}).get('code', []):
    p = Path(f)
    code_files.extend(collect_files(p) if p.is_dir() else [p])

print(f'  Extracting {len(code_files)} code files...')
result = extract(code_files)
Path('.graphify_ast.json').write_text(json.dumps(result, indent=2))
print(f'  AST: {len(result[\"nodes\"])} nodes, {len(result[\"edges\"])} edges')
"

# ── Step 3: Semantic extraction ─────────────────────────────────────────────

echo ""
echo "[3/4] Semantic extraction"
echo ""
echo "  NOTE: Semantic extraction requires Claude Code subagents or a"
echo "  compatible LLM integration. This script does not run semantic"
echo "  extraction automatically — see docs/build-semantic.md for the"
echo "  manual subagent dispatch process."
echo ""
echo "  If you have a pre-built .graphify_semantic.json from a previous"
echo "  run, it will be used. Otherwise the graph will be code-only (AST"
echo "  nodes without the semantic doc layer)."
echo ""

if [ ! -f .graphify_semantic.json ]; then
    echo "  No .graphify_semantic.json found — building AST-only graph."
    echo '{"nodes":[],"edges":[],"hyperedges":[],"input_tokens":0,"output_tokens":0}' > .graphify_semantic.json
fi

# ── Merge AST + semantic ────────────────────────────────────────────────────

"$PY" -c "
import json
from pathlib import Path

ast = json.loads(Path('.graphify_ast.json').read_text())
sem = json.loads(Path('.graphify_semantic.json').read_text())

seen = {n['id'] for n in ast['nodes']}
merged_nodes = list(ast['nodes'])
for n in sem['nodes']:
    if n['id'] not in seen:
        merged_nodes.append(n)
        seen.add(n['id'])

node_ids = {n['id'] for n in merged_nodes}
sem_edges = [e for e in sem['edges'] if e.get('source') in node_ids and e.get('target') in node_ids]

merged = {
    'nodes': merged_nodes,
    'edges': ast['edges'] + sem_edges,
    'hyperedges': sem.get('hyperedges', []),
    'input_tokens': 0,
    'output_tokens': 0,
}
Path('.graphify_extract.json').write_text(json.dumps(merged, indent=2))
print(f'  Merged: {len(merged_nodes)} nodes, {len(merged[\"edges\"])} edges')
"

# ── Step 4: Build graph, cluster, export ────────────────────────────────────

echo ""
echo "[4/4] Building graph + Leiden clustering (this can take 30-60 min)..."
"$PY" -c "
import json
from graphify.build import build_from_json
from graphify.cluster import cluster, score_all
from graphify.analyze import god_nodes, surprising_connections, suggest_questions
from graphify.report import generate
from graphify.export import to_json, to_html
from pathlib import Path

extraction = json.loads(Path('.graphify_extract.json').read_text())
detection  = json.loads(Path('.graphify_detect.json').read_text())

print('  Building networkx graph...')
G = build_from_json(extraction)
print(f'  Graph: {G.number_of_nodes()} nodes, {G.number_of_edges()} edges')

print('  Running Leiden community detection...')
communities = cluster(G)
print(f'  Communities: {len(communities)}')

cohesion = score_all(G, communities)
gods = god_nodes(G)
surprises = surprising_connections(G, communities)
labels = {cid: 'Community ' + str(cid) for cid in communities}
questions = suggest_questions(G, communities, labels)

report = generate(G, communities, cohesion, labels, gods, surprises, detection, {'input':0,'output':0}, 'sources', suggested_questions=questions)
Path('graphify-out/GRAPH_REPORT.md').write_text(report)
to_json(G, communities, 'graphify-out/graph.json')

# HTML only if graph small enough
if G.number_of_nodes() <= 5000:
    to_html(G, communities, 'graphify-out/graph.html', community_labels=None)
    print('  graph.html written')
else:
    print(f'  graph.html skipped ({G.number_of_nodes()} nodes > 5000 limit)')

print()
print('=== TOP GOD NODES ===')
for g in gods[:15]:
    print(f'  {g[\"label\"]} ({g[\"edges\"]} edges)')
print()
print(f'FINAL: {G.number_of_nodes()} nodes, {G.number_of_edges()} edges, {len(communities)} communities')
print()
print('Outputs: graphify-out/graph.json, graph.html (if small), GRAPH_REPORT.md')
"

echo ""
echo "Build complete."
