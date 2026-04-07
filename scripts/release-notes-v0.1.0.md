# CKB Knowledge Graph v0.1.0

First public release. A pre-built knowledge graph of the Nervos CKB developer ecosystem — protocol, SDKs, contracts, dApps, wallets, hardware signers, and L2 protocols — bundled into a single queryable artifact for AI coding agents.

## What's in the tarball (`ckb-graph-v0.1.0.tar.gz`, 75 MB)

- `graphify-out/graph.json` — full graph (~47k nodes, ~89k edges, 1,084 communities)
- `graphify-out/GRAPH_REPORT.md` — god nodes, hyperedges, surprising connections
- `graphify-out/cache/` — semantic chunk cache for cheap incremental updates
- `sources/` — all source repos used to build the graph (redistributable subset)
- `sources/LICENSES.md` — per-repo license inventory

## Coverage (~36 repos)

- **Protocol**: ckb, rfcs, molecule, ckb-vm, ckb-sdk-rust, ckb-cli, ckb-auth, MMR
- **L2 / Bridges**: Fiber Network, Perun channels, RGB++, Bitcoin SPV
- **Tokens**: Spore / DOB, sUDT, CoTA, cobuild PoCs
- **Wallets / Hardware**: Neuron, Ledger app-nervos, JoyID
- **SDKs**: Lumos, CCC, ckb-sdk-go
- **Indexers / Frontends**: ckb-explorer, NervDAO, Mobit, iCKB

## Top god nodes

1. `ChannelActorState` — 183 edges (Fiber channel state machine)
2. `react.tsx` — 151
3. `app.tsx` — 126
4. `Options` — 120
5. `MockRPCClient` — 107

## Usage

```bash
curl -L https://github.com/toastmanAu/ckb-knowledge-graph/releases/download/v0.1.0/ckb-graph-v0.1.0.tar.gz | tar -xz
cd ckb-graph
# point your agent at graphify-out/graph.json
```

A FastAPI query server is included in the repo under `server/` for HTTP/mobile-friendly access.

## Build it yourself

```bash
./scripts/clone-sources.sh
./scripts/build.sh
./scripts/package-release.sh v0.1.0
```

Built with [Graphify](https://github.com/toastmanAu/graphify). Graph artifacts released under CC0; source repos retain their original licenses (see `sources/LICENSES.md`).
