#!/usr/bin/env bash
# Build the guest (wasm32-wasip1) and run one WASI-NN inference under Wasmtime.
# Run inside `nix develop` (needs cargo, wasmtime, OpenVINO on LD_LIBRARY_PATH).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

(cd guest && cargo build --release --target wasm32-wasip1 --locked)

wasm="guest/target/wasm32-wasip1/release/classify.wasm"

# `-S nn` enables WASI-NN; `--dir models::models` preopens models/ for the guest.
# `time` prints the wall-clock time of the run (the only measurement here).
time wasmtime run -S nn --dir models::models "$wasm"
