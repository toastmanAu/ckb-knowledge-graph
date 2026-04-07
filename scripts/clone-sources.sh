#!/usr/bin/env bash
#
# clone-sources.sh — fetch every source repo included in the CKB knowledge graph
#
# This script is the canonical, reproducible definition of what's included
# in the graph. To add or remove a repo from the graph, edit this script
# and re-run the build pipeline.
#
# Usage:
#   ./scripts/clone-sources.sh [target_dir]
#
# Default target: ./sources/
#
# Each repo is cloned with --depth 1 to save bandwidth, then the .git
# directory is removed to save disk. Build artifacts (node_modules, build/,
# target/, dist/) are also stripped aggressively.

set -euo pipefail

TARGET="${1:-sources}"
mkdir -p "$TARGET"
cd "$TARGET"

clone() {
    local org="$1"
    local repo="$2"
    local dest="${3:-$org/$repo}"

    if [ -d "$dest" ]; then
        echo "  skip: $dest (exists)"
        return 0
    fi

    mkdir -p "$(dirname "$dest")"
    echo "  clone: $org/$repo → $dest"
    if ! git clone --depth 1 --quiet "https://github.com/$org/$repo" "$dest" 2>&1; then
        echo "    WARN: failed to clone $org/$repo (skipping)"
        return 0
    fi
    # Strip .git immediately to save disk
    rm -rf "$dest/.git"
}

# ─────────────────────────────────────────────────────────────────────────────
# Protocol layer
# ─────────────────────────────────────────────────────────────────────────────
echo "[1/8] Protocol layer"
clone nervosnetwork ckb
clone nervosnetwork rfcs
clone nervosnetwork molecule
clone nervosnetwork ckb-vm
clone nervosnetwork ckb-sdk-rust
clone nervosnetwork ckb-cli
clone nervosnetwork ckb-standalone-debugger
clone nervosnetwork ckb-auth
clone nervosnetwork merkle-mountain-range
clone nervosnetwork ckb-indexer
clone nervosnetwork ckb-sdk-go

# ─────────────────────────────────────────────────────────────────────────────
# L2 & cross-chain
# ─────────────────────────────────────────────────────────────────────────────
echo "[2/8] L2 & cross-chain"
clone nervosnetwork fiber
clone perun-network perun-ckb-backend       perun/perun-ckb-backend
clone perun-network perun-ckb-contract      perun/perun-ckb-contract
clone perun-network perun-ckb-demo          perun/perun-ckb-demo
clone axonweb3 axon
clone ckb-cell rgbpp-sdk                    rgbpp/rgbpp-sdk
clone utxostack rgbpp                       rgbpp/rgbpp
clone utxostack RGBPlusPlus-design          rgbpp/RGBPlusPlus-design
clone nervina-labs ckb-bitcoin-spv-contracts
clone nervina-labs ckb-bitcoin-spv-service

# ─────────────────────────────────────────────────────────────────────────────
# Token standards & protocols
# ─────────────────────────────────────────────────────────────────────────────
echo "[3/8] Token standards & protocols"
clone jordanmack script-examples
clone sporeprotocol spore-sdk
clone sporeprotocol spore-docs
clone appfi5 cota-smt
clone appfi5 cota-aggregator
clone cryptape ckb-transaction-cobuild-poc
clone cryptape ckb-dao-cobuild-poc
clone cryptape ckb-multisig-cobuild-poc
clone ickb whitepaper
clone ickb v1-core                          ickb/v1-core

# ─────────────────────────────────────────────────────────────────────────────
# Wallets & hardware signers
# ─────────────────────────────────────────────────────────────────────────────
echo "[4/8] Wallets & hardware"
clone nervosnetwork neuron
clone obsidiansystems ledger-app-nervos     ledger/ledger-app-nervos
clone LedgerHQ app-nervos                   ledger/app-nervos
clone nervina-labs joyid-mini-app-demo
clone nervina-labs joyid-sdk-js

# ─────────────────────────────────────────────────────────────────────────────
# SDKs
# ─────────────────────────────────────────────────────────────────────────────
echo "[5/8] SDKs"
clone ckb-js lumos                          ckb-js/lumos
clone ckb-devrel ccc                        ckb-devrel/ccc

# ─────────────────────────────────────────────────────────────────────────────
# Indexers, explorers, dApps
# ─────────────────────────────────────────────────────────────────────────────
echo "[6/8] Indexers & dApps"
clone Magickbase ckb-explorer               magickbase/ckb-explorer
clone Magickbase ckb-explorer-frontend      magickbase/ckb-explorer-frontend
clone SpectreMercury nervdao-new            SpectreMercury/nervdao-new
clone unistate-io mobit                     unistate-io/mobit

# ─────────────────────────────────────────────────────────────────────────────
# Bitcoin reference (for light client / RGB++ patterns)
# ─────────────────────────────────────────────────────────────────────────────
echo "[7/8] Bitcoin reference"
clone pocketnode pocketnode                 bitcoin-light/pocketnode

# ─────────────────────────────────────────────────────────────────────────────
# Phill's (toastmanAu) CKB stack — author's own repos for cross-referencing
# ─────────────────────────────────────────────────────────────────────────────
echo "[8/8] Author's stack (toastmanAu)"
clone toastmanAu cellnames
clone toastmanAu jidsdr
clone toastmanAu ckb-mldsa-lock
clone toastmanAu key-vault-wasm
clone toastmanAu quantum-purse
clone toastmanAu wyseed
clone toastmanAu WyVault
clone toastmanAu wyvault-lite
clone toastmanAu ckb-esp32-signer
clone toastmanAu WyAuth
clone toastmanAu ckbfs-browser
clone toastmanAu ckbfs-viewer
clone toastmanAu ckb-dob-minter
clone toastmanAu spore-burner
clone toastmanAu ckb-light-esp
clone toastmanAu CKB-ESP32
clone toastmanAu ckb-chess
clone toastmanAu ckb-stratum-proxy
clone toastmanAu fiber-rpc-js
clone toastmanAu fiber-installer
clone toastmanAu fiberquest-agent
clone toastmanAu wyEspAgentPay
clone toastmanAu nervos-launcher
clone toastmanAu ckb-access
clone toastmanAu joyid-sdk-js
clone toastmanAu ckb-light-client-lite
clone toastmanAu NerdMiner_CKB

# ─────────────────────────────────────────────────────────────────────────────
# Strip build artifacts that would pollute AST extraction
# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "Stripping build artifacts..."
find . -type d \( \
    -name "node_modules" -o \
    -name "build" -o \
    -name "dist" -o \
    -name "target" -o \
    -name ".next" -o \
    -name "out" \
\) -prune -exec rm -rf {} + 2>/dev/null || true

# Remove stray .git dirs (from any repo we forgot to strip inline)
find . -type d -name ".git" -prune -exec rm -rf {} + 2>/dev/null || true

echo ""
echo "Done. Sources at: $(pwd)"
du -sh .
echo "Repos: $(find . -maxdepth 2 -type d | wc -l)"
