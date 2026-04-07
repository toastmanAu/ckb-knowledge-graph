# CKB Knowledge Graph Server

A single-file FastAPI app that turns the CKB knowledge graph into a mobile-friendly local web UI. Run it on any machine, open your phone browser, query the graph from anywhere on your network.

No build step. No database. No node_modules. ~400 lines of Python.

## Install

```bash
pip install -r requirements.txt
```

That's it — three packages: `fastapi`, `uvicorn`, `networkx`.

## Run

From a directory containing `graphify-out/graph.json`:

```bash
python server.py
```

Or point it at a graph elsewhere:

```bash
python server.py --graph /path/to/graph.json --port 8080
```

You'll see:

```
  CKB Knowledge Graph Server
  http://0.0.0.0:8080
  http://localhost:8080
```

Open `http://localhost:8080` in any browser. To access from your phone, use your machine's LAN IP instead of `localhost`:

```bash
# Find your LAN IP
ip addr show | grep "inet " | grep -v 127.0.0.1
# Then on phone:
http://192.168.x.x:8080
```

## What you get

| Path | What it does |
|------|--------------|
| `/` | Home — search bar + stats + quick links |
| `/search?q=...` | Search results page |
| `/node/{id}` | Node detail — label, metadata, all connected nodes with edge relations |
| `/community/{cid}` | List all nodes in a topic/community |
| `/communities` | All topics, sorted by size |
| `/random` | Jump to a random node (serendipity browsing) |
| `/viz` | Embedded vis.js visualization (if `graph.html` exists) |
| `/api/docs` | Swagger UI for the JSON API |

## JSON API

For programmatic use (your own scripts, agents, mobile app):

```bash
# Stats
curl http://localhost:8080/api/stats

# Search
curl "http://localhost:8080/api/search?q=fiber&limit=10"

# BFS subgraph around a query
curl "http://localhost:8080/api/query?q=ChannelActorState&depth=2"

# Shortest path between two nodes
curl "http://localhost:8080/api/path?from=channel_channelactorstate&to=02-scripts_script"

# Random node
curl http://localhost:8080/api/random
```

## Phone-friendly UI

The HTML pages use a mobile-first dark theme with:
- 16px+ touch targets
- Sticky search bar
- Bottom navigation (Search / Topics / Random / Graph)
- Safe-area insets for iPhone notches
- No JS required for the core flow (just plain HTML forms)

You can pin it to your phone home screen as a PWA-style shortcut. Future versions may add a manifest.json + offline cache.

## Why a server, not a static site?

Because the graph is **66,000 nodes**. Pre-rendering 66k HTML pages would be wasteful. The server holds the graph in memory (~150MB) and renders pages on-demand. First page load: ~30ms. Subsequent: ~5ms. Search: ~10ms.

## Deployment patterns

### Local-only (most common)
Run `python server.py` on your laptop or NUC. Access from phone on the same WiFi. Zero config.

### Home server with reverse proxy
Run behind nginx/caddy with TLS so you can access `https://ckb-graph.your-domain` from anywhere. The server has no auth — put it behind your VPN or basic auth at the proxy layer if exposed publicly.

### systemd service
```ini
[Unit]
Description=CKB Knowledge Graph Server
After=network.target

[Service]
Type=simple
User=phill
WorkingDirectory=/home/phill/ckb-knowledge-graph
ExecStart=/usr/bin/python3 server/server.py --port 8080
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

### Docker (minimal)
```dockerfile
FROM python:3.11-slim
WORKDIR /app
COPY server/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY server/server.py .
COPY graphify-out ./graphify-out
EXPOSE 8080
CMD ["python", "server.py", "--host", "0.0.0.0"]
```

## Known limitations

- **Single-process** — for high traffic use uvicorn workers or gunicorn. For one user on a phone this is fine.
- **No auth** — add a reverse proxy with auth if exposing publicly.
- **In-memory only** — restart loses any state, but there is no state. The graph file is the source of truth.
- **No incremental updates** — to refresh the graph, restart the server with the new graph.json.

## Roadmap

- [ ] PWA manifest + service worker for offline use
- [ ] Saved searches / favorites
- [ ] Markdown rendering for source file previews
- [ ] Optional code-snippet view (read source file at the line range from `source_location`)
- [ ] Streaming chat-style query interface (POST a question, get a graph-grounded answer streamed back)
- [ ] MCP server mode (expose the same API as MCP tools for any agent)
