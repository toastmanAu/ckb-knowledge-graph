"""
CKB Knowledge Graph Server — single-file FastAPI app for querying the graph.

Run:
    pip install fastapi uvicorn networkx
    python server.py [--graph PATH] [--host 0.0.0.0] [--port 8080]

Then open http://<your-ip>:8080 from any device on your network.

The server loads graph.json once at startup and serves:
  GET  /                          → mobile-friendly search/browse UI
  GET  /node/{id}                 → node detail page (label, sources, neighbors, backlinks)
  GET  /community/{cid}           → list nodes in a community
  GET  /search?q=...              → JSON search results
  GET  /api/query?q=...&depth=2   → BFS traversal (returns subgraph as JSON)
  GET  /api/path?from=A&to=B      → shortest path between two node IDs
  GET  /api/random                → random node (for serendipity browsing)
  GET  /api/stats                 → graph stats summary
  GET  /viz                       → embedded graph.html if it exists, else community grid

No build step. No database. No node_modules. ~400 lines.
"""

import argparse
import html
import json
import random
import re
from collections import Counter, defaultdict
from pathlib import Path

import networkx as nx
from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import HTMLResponse, JSONResponse, FileResponse, RedirectResponse
import uvicorn

# ─────────────────────────────────────────────────────────────────────────────
# Graph loading
# ─────────────────────────────────────────────────────────────────────────────

GRAPH: nx.Graph = nx.Graph()
NODES: dict = {}                 # id → node attrs
COMMUNITIES: dict = {}           # community_id → [node_ids]
NODE_TO_COMMUNITY: dict = {}     # node_id → community_id
COMMUNITY_LABELS: dict = {}      # community_id → human label (if available)


def load_graph(graph_path: Path):
    """Load graph.json (Graphify's node-link format) into a networkx Graph."""
    global GRAPH, NODES, COMMUNITIES, NODE_TO_COMMUNITY, COMMUNITY_LABELS

    print(f"Loading graph from {graph_path}...")
    with open(graph_path) as f:
        data = json.load(f)

    G = nx.Graph()
    for n in data.get("nodes", []):
        G.add_node(n["id"], **{k: v for k, v in n.items() if k != "id"})
        NODES[n["id"]] = n

    edges = data.get("links", data.get("edges", []))
    for e in edges:
        src = e.get("source") or e.get("src")
        tgt = e.get("target") or e.get("dst")
        if src and tgt:
            G.add_edge(src, tgt, **{k: v for k, v in e.items()
                                    if k not in ("source", "target", "src", "dst")})

    # Communities — Graphify writes them as a top-level dict {cid: [node_ids]}
    raw_comms = data.get("communities", {})
    if isinstance(raw_comms, dict):
        for cid, members in raw_comms.items():
            cid_int = int(cid)
            COMMUNITIES[cid_int] = members
            for nid in members:
                NODE_TO_COMMUNITY[nid] = cid_int

    # Community labels — Graphify may include these as part of the node attrs
    for nid, attrs in NODES.items():
        cid = attrs.get("community")
        if cid is not None and nid in NODE_TO_COMMUNITY:
            pass  # already mapped

    GRAPH = G
    print(f"Loaded: {G.number_of_nodes()} nodes, {G.number_of_edges()} edges, "
          f"{len(COMMUNITIES)} communities")


def get_neighbors(node_id: str, depth: int = 1) -> set:
    """BFS neighbors up to a given depth."""
    if node_id not in GRAPH:
        return set()
    visited = {node_id}
    frontier = {node_id}
    for _ in range(depth):
        next_frontier = set()
        for n in frontier:
            for nb in GRAPH.neighbors(n):
                if nb not in visited:
                    visited.add(nb)
                    next_frontier.add(nb)
        frontier = next_frontier
    visited.discard(node_id)
    return visited


def search_nodes(query: str, limit: int = 50) -> list:
    """Case-insensitive substring search across node labels and IDs."""
    q = query.lower().strip()
    if not q:
        return []
    matches = []
    for nid, attrs in NODES.items():
        label = (attrs.get("label") or "").lower()
        if q in label or q in nid.lower():
            matches.append((nid, attrs))
    matches.sort(key=lambda x: (
        0 if (x[1].get("label") or "").lower() == q else
        1 if (x[1].get("label") or "").lower().startswith(q) else 2,
        len(x[1].get("label") or x[0]),
    ))
    return matches[:limit]


# ─────────────────────────────────────────────────────────────────────────────
# FastAPI app
# ─────────────────────────────────────────────────────────────────────────────

app = FastAPI(title="CKB Knowledge Graph", docs_url="/api/docs")


# ── Mobile-friendly HTML UI ─────────────────────────────────────────────────

CSS = """
* { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
body {
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro", system-ui, sans-serif;
  margin: 0; padding: 0; background: #0d1117; color: #c9d1d9;
  font-size: 16px; line-height: 1.5;
}
header {
  position: sticky; top: 0; background: #161b22; padding: 12px 16px;
  border-bottom: 1px solid #30363d; z-index: 10;
  display: flex; gap: 8px; align-items: center;
}
header h1 { margin: 0; font-size: 17px; font-weight: 600; color: #f0f6fc; }
header h1 a { color: inherit; text-decoration: none; }
main { padding: 16px; max-width: 800px; margin: 0 auto; }
input[type="search"] {
  width: 100%; padding: 12px 16px; border-radius: 10px;
  border: 1px solid #30363d; background: #0d1117; color: #c9d1d9;
  font-size: 16px; -webkit-appearance: none;
}
input[type="search"]:focus { outline: none; border-color: #58a6ff; }
.card {
  background: #161b22; border: 1px solid #30363d; border-radius: 10px;
  padding: 14px 16px; margin: 10px 0;
}
.card a { color: #58a6ff; text-decoration: none; display: block; }
.card .label { font-weight: 600; font-size: 16px; margin-bottom: 4px; }
.card .meta { font-size: 13px; color: #8b949e; }
.card .badge {
  display: inline-block; padding: 2px 8px; border-radius: 4px;
  background: #21262d; color: #8b949e; font-size: 11px; margin-right: 4px;
}
.card .badge.code { background: #1f6feb33; color: #58a6ff; }
.card .badge.document { background: #1a7f3733; color: #3fb950; }
nav.bottom {
  position: fixed; bottom: 0; left: 0; right: 0;
  background: #161b22; border-top: 1px solid #30363d;
  display: flex; justify-content: space-around; padding: 8px 0;
  padding-bottom: max(8px, env(safe-area-inset-bottom));
}
nav.bottom a {
  color: #8b949e; text-decoration: none; font-size: 12px; text-align: center;
  padding: 4px 12px; min-width: 60px;
}
nav.bottom a.active { color: #58a6ff; }
nav.bottom a span { display: block; font-size: 18px; margin-bottom: 2px; }
.hero {
  text-align: center; padding: 24px 0;
}
.hero .stat {
  display: inline-block; padding: 12px 18px; margin: 4px;
  background: #161b22; border-radius: 10px; border: 1px solid #30363d;
}
.hero .stat .num { font-size: 22px; font-weight: 700; color: #f0f6fc; }
.hero .stat .lbl { font-size: 12px; color: #8b949e; text-transform: uppercase; }
.section-title {
  font-size: 13px; text-transform: uppercase; color: #8b949e;
  margin: 24px 0 8px; letter-spacing: 0.5px;
}
.neighbor-list { padding: 0; margin: 0; list-style: none; }
.neighbor-list li { padding: 8px 0; border-bottom: 1px solid #21262d; }
.neighbor-list li:last-child { border-bottom: none; }
.neighbor-list li a { color: #58a6ff; text-decoration: none; }
.neighbor-list li .rel {
  display: inline-block; padding: 1px 6px; border-radius: 3px;
  background: #21262d; font-size: 11px; margin-right: 6px; color: #8b949e;
}
pre {
  background: #0d1117; border: 1px solid #21262d; border-radius: 6px;
  padding: 10px; overflow-x: auto; font-size: 13px;
}
.empty { text-align: center; padding: 40px 20px; color: #8b949e; }
body { padding-bottom: 70px; }
"""

NAV = """
<nav class="bottom">
  <a href="/" class="nav-home"><span>⌕</span>Search</a>
  <a href="/communities" class="nav-comms"><span>◇</span>Topics</a>
  <a href="/random" class="nav-random"><span>↻</span>Random</a>
  <a href="/viz" class="nav-viz"><span>◯</span>Graph</a>
</nav>
"""


def page(title: str, body: str) -> str:
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=5">
<meta name="theme-color" content="#0d1117">
<title>{html.escape(title)} — CKB Knowledge Graph</title>
<style>{CSS}</style>
</head>
<body>
<header><h1><a href="/">CKB Knowledge Graph</a></h1></header>
<main>{body}</main>
{NAV}
</body>
</html>
"""


def node_card(nid: str, attrs: dict) -> str:
    label = html.escape(attrs.get("label") or nid)
    file_type = attrs.get("file_type", "")
    src = attrs.get("source_file", "") or ""
    badge_class = "code" if file_type == "code" else "document" if file_type == "document" else ""
    badge = f'<span class="badge {badge_class}">{file_type}</span>' if file_type else ""
    src_html = f'<div class="meta">{html.escape(src)}</div>' if src else ""
    return f"""
<div class="card">
  <a href="/node/{html.escape(nid)}">
    <div class="label">{label}</div>
    {badge}
    {src_html}
  </a>
</div>
"""


@app.get("/", response_class=HTMLResponse)
def home():
    n = GRAPH.number_of_nodes()
    e = GRAPH.number_of_edges()
    c = len(COMMUNITIES)
    body = f"""
<div class="hero">
  <div class="stat"><div class="num">{n:,}</div><div class="lbl">nodes</div></div>
  <div class="stat"><div class="num">{e:,}</div><div class="lbl">edges</div></div>
  <div class="stat"><div class="num">{c}</div><div class="lbl">topics</div></div>
</div>
<form action="/search" method="get">
  <input type="search" name="q" placeholder="Search concepts, functions, files…"
         autocomplete="off" autofocus>
</form>
<div class="section-title">Try</div>
<div class="card"><a href="/search?q=fiber">Fiber Network</a></div>
<div class="card"><a href="/search?q=rgbpp">RGB++ / Bitcoin Bridge</a></div>
<div class="card"><a href="/search?q=ledger">Ledger Hardware Wallet</a></div>
<div class="card"><a href="/search?q=spore">Spore Protocol / DOB</a></div>
<div class="card"><a href="/search?q=script">Script Validation</a></div>
"""
    return page("Home", body)


@app.get("/search", response_class=HTMLResponse)
def search_page(q: str = ""):
    if not q:
        return RedirectResponse("/")
    matches = search_nodes(q, limit=100)
    if not matches:
        body = f"""
<form action="/search" method="get">
  <input type="search" name="q" value="{html.escape(q)}" placeholder="Search…">
</form>
<div class="empty">No matches for "{html.escape(q)}"</div>
"""
        return page(f"No results: {q}", body)

    cards = "".join(node_card(nid, attrs) for nid, attrs in matches)
    body = f"""
<form action="/search" method="get">
  <input type="search" name="q" value="{html.escape(q)}" placeholder="Search…">
</form>
<div class="section-title">{len(matches)} results</div>
{cards}
"""
    return page(f"Search: {q}", body)


@app.get("/node/{node_id}", response_class=HTMLResponse)
def node_page(node_id: str):
    if node_id not in NODES:
        raise HTTPException(404, f"Node not found: {node_id}")
    n = NODES[node_id]
    label = html.escape(n.get("label") or node_id)
    file_type = n.get("file_type", "")
    src = n.get("source_file", "") or ""
    cid = NODE_TO_COMMUNITY.get(node_id)

    # Neighbors with edge relations
    neighbors = []
    for nb in GRAPH.neighbors(node_id):
        edge = GRAPH[node_id][nb]
        rel = edge.get("relation", "related")
        conf = edge.get("confidence", "")
        nb_label = NODES.get(nb, {}).get("label") or nb
        neighbors.append((nb, nb_label, rel, conf))

    neighbor_html = ""
    if neighbors:
        items = "".join(
            f'<li><span class="rel">{html.escape(rel)}</span>'
            f'<a href="/node/{html.escape(nid)}">{html.escape(label)}</a></li>'
            for nid, label, rel, _ in neighbors[:50]
        )
        neighbor_html = f"""
<div class="section-title">Connected to ({len(neighbors)})</div>
<ul class="neighbor-list">{items}</ul>
"""

    src_html = f'<div class="meta">{html.escape(src)}</div>' if src else ""
    type_html = f'<span class="badge {file_type}">{file_type}</span>' if file_type else ""
    cid_html = (f'<a href="/community/{cid}" class="badge">topic {cid}</a>'
                if cid is not None else "")

    body = f"""
<h2 style="margin-top:0;font-size:22px;color:#f0f6fc;">{label}</h2>
<div style="margin-bottom:16px;">{type_html} {cid_html}</div>
{src_html}
{neighbor_html}
"""
    return page(label, body)


@app.get("/community/{cid}", response_class=HTMLResponse)
def community_page(cid: int):
    if cid not in COMMUNITIES:
        raise HTTPException(404, f"Community not found: {cid}")
    members = COMMUNITIES[cid]
    cards = "".join(
        node_card(nid, NODES.get(nid, {"label": nid}))
        for nid in members[:200]
    )
    label = COMMUNITY_LABELS.get(cid, f"Topic {cid}")
    body = f"""
<h2 style="margin-top:0;font-size:22px;color:#f0f6fc;">{html.escape(label)}</h2>
<div class="meta">{len(members)} members</div>
<div class="section-title">Nodes</div>
{cards}
{f'<div class="empty">Showing first 200 of {len(members)}</div>' if len(members) > 200 else ''}
"""
    return page(label, body)


@app.get("/communities", response_class=HTMLResponse)
def communities_page():
    sorted_comms = sorted(COMMUNITIES.items(), key=lambda x: -len(x[1]))
    cards = "".join(
        f'<div class="card"><a href="/community/{cid}">'
        f'<div class="label">{html.escape(COMMUNITY_LABELS.get(cid, f"Topic {cid}"))}</div>'
        f'<div class="meta">{len(members)} nodes</div>'
        f'</a></div>'
        for cid, members in sorted_comms[:100]
    )
    body = f"""
<div class="section-title">Communities ({len(COMMUNITIES)})</div>
{cards}
"""
    return page("Topics", body)


@app.get("/random")
def random_node():
    if not NODES:
        raise HTTPException(404, "No nodes loaded")
    nid = random.choice(list(NODES.keys()))
    return RedirectResponse(f"/node/{nid}")


@app.get("/viz")
def viz_page():
    """Serve the graph.html if it exists; otherwise show community list."""
    viz_path = GRAPH_PATH.parent / "graph.html"
    if viz_path.exists():
        return FileResponse(viz_path)
    return RedirectResponse("/communities")


# ── JSON API ────────────────────────────────────────────────────────────────


@app.get("/api/stats")
def api_stats():
    return {
        "nodes": GRAPH.number_of_nodes(),
        "edges": GRAPH.number_of_edges(),
        "communities": len(COMMUNITIES),
        "density": nx.density(GRAPH) if GRAPH.number_of_nodes() else 0,
    }


@app.get("/api/search")
def api_search(q: str = Query(...), limit: int = 50):
    matches = search_nodes(q, limit=limit)
    return [{"id": nid, **attrs} for nid, attrs in matches]


@app.get("/api/query")
def api_query(q: str = Query(...), depth: int = 2, limit: int = 100):
    """BFS subgraph around the best-matching node for q."""
    matches = search_nodes(q, limit=1)
    if not matches:
        return {"matches": [], "subgraph": {"nodes": [], "edges": []}}
    seed = matches[0][0]
    neighbors = get_neighbors(seed, depth=depth)
    neighbors.add(seed)
    sub = GRAPH.subgraph(neighbors)
    return {
        "seed": seed,
        "subgraph": {
            "nodes": [{"id": n, **NODES.get(n, {})} for n in sub.nodes()][:limit],
            "edges": [
                {"source": u, "target": v, **sub[u][v]}
                for u, v in sub.edges()
            ][:limit * 2],
        },
    }


@app.get("/api/path")
def api_path(from_id: str = Query(..., alias="from"), to: str = Query(...)):
    """Shortest path between two nodes."""
    if from_id not in GRAPH or to not in GRAPH:
        raise HTTPException(404, "node not in graph")
    try:
        path = nx.shortest_path(GRAPH, from_id, to)
    except nx.NetworkXNoPath:
        return {"path": None, "error": "no path"}
    return {
        "path": [{"id": n, **NODES.get(n, {})} for n in path],
        "length": len(path) - 1,
    }


@app.get("/api/random")
def api_random():
    if not NODES:
        raise HTTPException(404, "no nodes")
    nid = random.choice(list(NODES.keys()))
    return {"id": nid, **NODES[nid]}


# ─────────────────────────────────────────────────────────────────────────────
# Entry point
# ─────────────────────────────────────────────────────────────────────────────


def main():
    parser = argparse.ArgumentParser(description="CKB Knowledge Graph Server")
    parser.add_argument("--graph", type=Path,
                        default=Path("graphify-out/graph.json"),
                        help="Path to graph.json (default: graphify-out/graph.json)")
    parser.add_argument("--host", default="0.0.0.0",
                        help="Bind address (default: 0.0.0.0 — accessible from LAN)")
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()

    if not args.graph.exists():
        raise SystemExit(f"Graph file not found: {args.graph}\n"
                         f"Run from a directory containing graphify-out/graph.json, "
                         f"or pass --graph PATH")

    global GRAPH_PATH
    GRAPH_PATH = args.graph
    load_graph(args.graph)

    print(f"\n  CKB Knowledge Graph Server")
    print(f"  http://{args.host}:{args.port}")
    print(f"  http://localhost:{args.port}\n")

    uvicorn.run(app, host=args.host, port=args.port, log_level="warning")


GRAPH_PATH: Path = Path("graphify-out/graph.json")  # set by main()

if __name__ == "__main__":
    main()
