# CKB Knowledge Graph

A pre-built knowledge graph of the entire Nervos CKB developer ecosystem — protocol specs, SDKs, contracts, dApps, wallets, hardware signers, and L2 protocols — bundled into a single queryable artifact for AI coding agents.

**Current snapshot:** ~60,000 nodes, ~120,000 edges, ~1,000 communities across ~36 repositories.

Drop it in, point your AI agent at it, and your agent suddenly knows how every major piece of CKB connects.

---

## Why this exists

Asking an AI assistant about CKB usually gets you one of two bad outcomes:

1. **Hallucinated answers** from outdated training data (cell model confused with ETH accounts, deprecated syscalls, wrong SDK names)
2. **Slow, expensive grep** through thousands of files trying to find the one example that matches your question

This graph fixes both. It encodes the structural and semantic relationships across the CKB ecosystem as a navigable graph that agents can query in a single hop instead of reading hundreds of files.

Concretely: an agent asking *"how do I write a type script that validates against a Bitcoin SPV proof?"* gets a path through the graph from `Bitcoin SPV Verifier → ckb-bitcoin-spv-contracts → load_cell_data syscall → ckb_std::high_level → RGB++ lockscript design → working test cases`. No file reads needed to plan the answer.

## What you save by using a pre-built graph

Building this graph from scratch costs:

- **~30–45 minutes of CPU time** for AST extraction + Leiden community detection on a 60k-node graph
- **~250,000 LLM tokens** for the semantic extraction layer (Claude subagents reading every RFC, design doc, and SDK README to build cross-document concept relationships)
- **~6 GB of git clones** during the source-fetching phase (deduplicated to ~250 MB after stripping `.git` and build artifacts)
- **Time spent figuring out which repos matter** — this is the hidden cost. Knowing that Fiber lives in `nervosnetwork/fiber`, that the canonical Ledger integration is in `nervosnetwork/neuron/packages/neuron-wallet/src/services/hardware/ledger.ts`, and that RGB++ design lives in `utxostack/RGBPlusPlus-design` is non-obvious until you've spent days exploring.

**By downloading the release, you skip all of it.** You get a graph that already encodes ~250k tokens of LLM extraction work plus ~130k AST relationships. Your agent's first query lands in microseconds instead of triggering a half-hour build pipeline.

### Token savings on every query

Without the graph, an agent answering *"how does sUDT validate ownership?"* typically:

- Greps ~5–15 files to find candidates (~20–50k tokens of file reading)
- Reads 2–4 of them in full to confirm (~10–30k tokens)
- Generates an answer that may still be wrong if the right file wasn't found

**With the graph**, the same query traverses 4–8 graph nodes (~1–3k tokens), pulls in only the precisely-relevant code references, and produces a grounded answer.

Realistic measured savings: **20–70× token reduction per query** on architectural questions, **5–10×** on code-specific questions. Across a typical CKB development session, this is the difference between burning a $5 quota in an hour and burning it in a day.

---

## What's in the box

The graph covers (roughly grouped):

### Protocol layer
- `nervosnetwork/ckb` — full node implementation
- `nervosnetwork/rfcs` — all 12 canonical CKB RFCs
- `nervosnetwork/molecule` — binary encoding spec + SDK
- `nervosnetwork/ckb-vm` — RISC-V VM implementation
- `nervosnetwork/ckb-sdk-rust` — official Rust SDK
- `nervosnetwork/ckb-cli` — command-line tooling
- `nervosnetwork/ckb-standalone-debugger` — script development debugger
- `nervosnetwork/ckb-auth` — multi-chain signature verification (Bitcoin, Ethereum, Solana, Cardano, Tron, etc.)
- `nervosnetwork/merkle-mountain-range` — MMR primitive

### L2 & cross-chain
- `nervosnetwork/fiber` — Fiber Network (Lightning-equivalent)
- `perun-network/perun-ckb-*` — Perun state channels
- `axonweb3/axon` — Axon EVM L2
- `ckb-cell/rgbpp-sdk` + `utxostack/rgbpp` + `RGBPlusPlus-design` — Bitcoin↔CKB UTXO bridge
- `nervina-labs/ckb-bitcoin-spv-contracts` + service — trustless Bitcoin SPV verification on CKB

### Token standards & assets
- `jordanmack/script-examples` — canonical sUDT, hashlock, omnilock, datacap, counter, double-counter examples
- `sporeprotocol/spore-sdk` + `spore-docs` — Spore protocol + DOB
- `appfi5/cota-smt` + `cota-aggregator` — CoTA NFT compact tokens
- `cryptape/ckb-*-cobuild-poc` — three transaction cobuild reference implementations

### Wallets & auth
- `nervosnetwork/neuron` — official Neuron wallet (with full Ledger hardware integration)
- `obsidiansystems/ledger-app-nervos` — Ledger CKB device firmware (Obsidian Systems)
- `LedgerHQ/app-nervos` — official LedgerHQ fork
- `nervina-labs/joyid-mini-app-demo` + `joyid-sdk-js` — JoyID examples

### SDKs
- `ckb-js/lumos` — Lumos JavaScript SDK + 9 example apps
- `ckb-devrel/ccc` + `ckb-ecofund/ccc` — CCC TypeScript SDK (the modern standard)
- `nervosnetwork/ckb-sdk-go` — Go SDK
- `toastmanAu/fiber-rpc-js` — first Node.js Fiber RPC client

### Indexers & explorers
- `Magickbase/ckb-explorer` — reference indexer architecture
- `Magickbase/ckb-explorer-frontend` — explorer UI patterns

### dApps (reference implementations)
- `SpectreMercury/nervdao-new` — Nervos DAO frontend
- `unistate-io/mobit` — RGB++ asset tracker
- `ickb/v1-core` + `whitepaper` — iCKB liquid staking

### Hardware & embedded
- `toastmanAu/ckb-light-esp` — CKB light client on ESP32
- `toastmanAu/CKB-ESP32` — RPC library for ESP32
- `toastmanAu/WyVault` / `wyvault-lite` / `ckb-esp32-signer` — open hardware wallets
- `toastmanAu/wyEspAgentPay` — x402 Fiber micropayments for ESP32
- `toastmanAu/WyAuth` — JoyID embedded auth

### Bitcoin reference
- `pocketnode/pocketnode` — JavaScript Bitcoin lite node (light client patterns)

### Author's stack (for cross-referencing)
- ~24 `toastmanAu/*` repos: FiberQuest, CellNames, JIDSDR, ckb-mldsa-lock (post-quantum), key-vault-wasm, quantum-purse, ckbfs-browser, ckb-stratum-proxy, nervos-launcher, ckb-chess, fiberquest-agent, and more

**Total**: ~36 repos, ~6,500 source files, ~50,000 functions/structs/concepts, ~120,000 relationships.

---

## Quick start

### 1. Install Graphify

```bash
pip install graphifyy
graphify install
```

### 2. Download the graph

Grab the latest release from GitHub Releases (~80–150 MB, single file, everything included):

```bash
curl -L https://github.com/toastmanAu/ckb-knowledge-graph/releases/latest/download/ckb-graph.tar.gz -o ckb-graph.tar.gz
tar xzf ckb-graph.tar.gz
cd ckb-graph
```

You now have:

```
ckb-graph/
├── graphify-out/
│   ├── graph.json          # The graph (queryable, ~70 MB raw)
│   ├── graph.html          # Interactive visualization (open in browser)
│   ├── GRAPH_REPORT.md     # Human-readable analysis
│   └── cache/              # Per-file SHA256 extraction cache (for incremental updates)
├── sources/                # All source files (kept for "explain" / lookups / cross-referencing)
└── README.md
```

**Why a single tarball, not tiers?** 80 MB is small. Splitting into Lite/Standard/Full just creates decisions you don't need to make. Download once, get everything, every feature works.

### 3. Query it

In any directory with this graph available:

```bash
# Plain English questions — agent traverses the graph for context
/graphify query "how does Fiber Network handle channel disputes?"
/graphify query "what's the transaction structure for an sUDT mint?"
/graphify query "how do I integrate Ledger with a CKB wallet?"

# Find shortest path between two concepts
/graphify path "RGB++ Lockscript" "Bitcoin SPV Verifier"

# Plain-language explanation of any node
/graphify explain "ChannelActorState"

# Cap output tokens
/graphify query "how do script groups work" --budget 1500
```

### 4. Add your own code on top

This is the killer feature. Drop your own dApp into `sources/` and run:

```bash
/graphify sources/your-dapp --update
```

Graphify hashes each file, skips everything in the cache, and only extracts the new/changed files. Your dApp's functions and concepts get merged into the existing CKB ecosystem graph. Now your agent has context for *both* the ecosystem *and* your specific code.

Example: add your token contract, then ask *"does my mint logic match the canonical sUDT pattern?"* — the agent traverses from your contract → ecosystem-equivalents → identifies divergences.

---

## Browse it without installing

Open `graphify-out/graph.html` in any browser. Zero setup, no server needed. Pan, zoom, click nodes, follow edges.

(For huge graphs >5,000 nodes, the HTML viz is omitted — use the JSON or generate an Obsidian vault with `--obsidian`.)

---

## How the graph was built

This isn't hand-curated. It's reproducible from source.

1. **AST extraction (free, deterministic)**: Tree-sitter parses every Rust, Go, JS, TS, Python, C, and C++ file. Function signatures, struct definitions, calls, imports, and module relationships become nodes and edges with `confidence: EXTRACTED`. Zero LLM tokens.

2. **Semantic extraction (token cost)**: For markdown docs, RFCs, and protocol specs, parallel Claude subagents extract concepts, rationale ("WHY this design"), and cross-document relationships. Edges are tagged `EXTRACTED` (explicit citation), `INFERRED` (reasonable derivation, with confidence score 0.4–0.95), or `AMBIGUOUS` (flagged for review).

3. **Community detection**: Leiden algorithm clusters strongly-connected nodes into communities. Each community gets a plain-language label (e.g. "Script Validation Pipeline", "Fiber Channel State Machine", "Ledger Hardware Integration").

4. **God nodes & surprising connections**: The build identifies highly-connected hub nodes and cross-cluster bridge relationships that are non-obvious — these are often the most useful entry points for understanding a subsystem.

The full build takes ~30 minutes on a modern laptop and ~250k tokens of LLM time for the semantic layer (one-off cost). After that, `--update` is incremental and cheap.

---

## Limitations & honesty

- **The graph is a navigation aid, not a source of truth.** Agents should still read the actual source files for code generation. The graph tells them *which* files to read.
- **Edges marked INFERRED are inferences, not facts.** Trust EXTRACTED edges; verify INFERRED edges before relying on them.
- **The graph reflects the snapshot date.** CKB ecosystem moves fast — RGB++ specs, Fiber RPC surface, and CCC SDK all change frequently. Re-run quarterly or pull the latest release.
- **Semantic extraction has biases.** A subagent might miss a concept in a 5k-word RFC or over-merge two distinct ideas. The audit trail (EXTRACTED/INFERRED tags + confidence scores) lets you spot and correct these.
- **Not every CKB repo is included.** Selection prioritized canonical implementations, official SDKs, and battle-tested protocol code. PRs to add or remove repos welcome.

---

## What it's good at vs. what it's not

**Good at:**
- Onboarding new CKB devs (one command → full ecosystem map)
- Cross-protocol queries (how does RGB++ relate to Bitcoin SPV relate to omnilock?)
- Finding canonical implementation patterns ("show me how SUDT is supposed to be implemented")
- Bridging concept ↔ code (RFC says X, here are the 3 places X is implemented)
- Discovering non-obvious connections (the "surprising connections" in `GRAPH_REPORT.md`)

**Not good at:**
- Replacing the actual code (it's a map, not the territory)
- Real-time accuracy on a moving target (re-run regularly)
- Reasoning about runtime behavior (it's structural, not dynamic)
- Anything outside CKB (this is a curated artifact, not a general-purpose tool)

---

## Building from scratch

If you want to reproduce or modify:

```bash
git clone https://github.com/<owner>/ckb-knowledge-graph
cd ckb-knowledge-graph
./scripts/clone-sources.sh         # ~5 min, clones all source repos
./scripts/build.sh                 # ~30 min, runs full extraction + clustering
```

The `scripts/clone-sources.sh` is the canonical list of what's included — to add a repo, edit that script and re-run.

---

## License

The graph itself (graph.json, GRAPH_REPORT.md, cache) is released under **CC0** — public domain, do anything.

Source files in `sources/` retain their original licenses. Each repo's `LICENSE` file is preserved. Most are MIT or Apache 2.0; a few are dual-licensed. See `sources/LICENSES.md` for the per-repo summary.

If you redistribute, preserve the per-repo LICENSE files and credit the original authors.

---

## Contributing

The two most valuable contributions:

1. **Suggest a missing repo.** Open an issue with the repo URL and one sentence on why it should be included. PRs to `scripts/clone-sources.sh` welcome.
2. **Fix INFERRED edges.** If you find a wrong inference in `graph.json`, open an issue with the node IDs and the correct relationship. We'll re-run extraction with the fix.

Less valuable but still welcome:
- README improvements
- New query patterns / use cases worth documenting
- Better community labels

---

## Roadmap

- [ ] **Quarterly snapshots** — automated CI rebuild on a schedule
- [ ] **Web viewer on GitHub Pages** — browseable graph without downloading
- [ ] **Neo4j export** — for users who want a real graph database (Graphify supports `--neo4j-push` already)
- [ ] **MCP server mode** — expose the graph as an MCP tool any agent can call
- [ ] **Per-repo subgraphs** — generate focused graphs for "just RGB++" or "just Fiber" use cases
- [ ] **Diff between snapshots** — show what changed in the ecosystem month-over-month
- [ ] **Coverage metrics** — % of each subsystem with semantic extraction, gap reports

---

## Credits

Built with [Graphify](https://github.com/safishamsi/graphify) by Safi Shamsi — the underlying knowledge-graph extraction tool.

Curated and maintained by [@toastmanAu](https://github.com/toastmanAu).

The CKB ecosystem itself, of course, is the work of hundreds of developers across [Cryptape](https://github.com/cryptape), [Nervos Network](https://github.com/nervosnetwork), [ckb-cell](https://github.com/ckb-cell), [ckb-devrel](https://github.com/ckb-devrel), [Magickbase](https://github.com/Magickbase), [Spore Protocol](https://github.com/sporeprotocol), [UTXO Stack](https://github.com/utxostack), [Perun Network](https://github.com/perun-network), [Obsidian Systems](https://github.com/obsidiansystems), [LedgerHQ](https://github.com/LedgerHQ), and many independent contributors. This graph just makes their work navigable in one place.
