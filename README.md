# WASI-NN PoC

## What this is

A minimal proof of concept for the CPE-202 COA course project: one MobileNet v2
image-classification inference run through WASI-NN. A Rust guest compiled to
`wasm32-wasip1` loads an OpenVINO IR model, runs it on one pre-processed input tensor
and prints the top-5 classes; Wasmtime provides WASI-NN and forwards the calls to the
OpenVINO CPU backend. The hypothesis and the metrics are in the proposal.
There are no benchmarks yet: the only measurement is the wall-clock time of one run.

TODO: link proposal

## Requirements

Nix with flakes enabled (`x86_64-linux`). Nothing else: the dev shell provides Rust,
Wasmtime, OpenVINO and curl. Nix flakes only see files that git tracks, so run this
from a git checkout (files added with `git add` or `git add -N` are enough).

## Run

```sh
nix develop
scripts/fetch-model.sh
scripts/run.sh
```

Or without entering the shell:

```sh
nix develop -c scripts/fetch-model.sh && nix develop -c scripts/run.sh
```

## Expected output

Real output of `nix develop -c scripts/run.sh` (2026-12-13, after a fresh
`scripts/fetch-model.sh`; the build lines appear only on the first run):

```
   Compiling wasi-nn v0.1.0
   Compiling classify v0.1.0 (.../poc/guest)
    Finished `release` profile [optimized] target(s) in 0.40s
Top-5 (class index, score):
  885	0.395826
  904	0.364647
  84	0.010480
  911	0.008229
  741	0.007245

real	0m0.229s
user	0m0.356s
sys	0m0.242s
```

The indices and scores match the output listed in the README of Wasmtime's own wasi-nn
example (885 0.3958254, 904 0.36464655, 84 0.010480323, 911 0.0082290955,
741 0.007244849). Indices skip MobileNet's leading background output, as in that
example: index 0 is the first ImageNet class. The `time` figure includes Wasmtime
start-up, OpenVINO initialisation, model load and one inference; it will vary by machine.

## Versions

| Part | Version | Source |
|---|---|---|
| Wasmtime | 51.0.0 | nixpkgs, `github:NixOS/nixpkgs/nixos-26.11` locked to `ff8c1669a92f2e940794464130164ea73ed8c9a6` (`flake.lock`) |
| OpenVINO | 2026.4.0 | same nixpkgs; `libopenvino_c.so` from the `lib` output |
| Rust | rustc 1.100.1, cargo 1.100.1, target `wasm32-wasip1` | `rust-overlay` (`github:oxalica/rust-overlay` locked to `620b6d10bec8609fc1978eeab96076a56cbf8221`), `rust-bin.stable.latest` |
| `wasi-nn` crate | 0.1.0 (`=0.1.0`, `guest/Cargo.lock`) | crates.io; same crate and version as Wasmtime v51.0.0's classification example |
| Model | MobileNet v2 1.0 224, OpenVINO IR | `https://download.01.org/openvinotoolkit/fixtures/mobilenet/` (`mobilenet.xml`, `mobilenet.bin`, `tensor-1x224x224x3-f32.bgr`) |

Model files (stored locally as `model.xml`, `model.bin`, `tensor.bgr`), SHA-256:

```
b28eafd9f8cdf3e265dae4be2eacc4849c0d4693fde584ceca3541bcb4d79e6f  model.xml
8371f708ef167a783ed01fc6635f4f05e76f720db95e954aff3cba3ed4f29924  model.bin
8a35e84a8f37349ee85a07a376edbd84ea0d277beb00743381e7ce31e8234fbd  tensor.bgr
```

## Layout

```
poc/
├── README.md            # this file
├── flake.nix            # dev shell: Rust (+ wasm32-wasip1), wasmtime, openvino, curl, sha256sum
├── flake.lock           # pinned nixpkgs and rust-overlay
├── .gitignore           # target/ and the downloaded model files
├── guest/
│   ├── Cargo.toml       # package "classify", dependency wasi-nn =0.1.0
│   ├── Cargo.lock
│   └── src/main.rs      # load model, set input, compute, print top-5
├── models/
│   └── SHA256SUMS       # checksums of the downloaded files (the files are not committed)
└── scripts/
    ├── fetch-model.sh   # download into models/, then sha256sum -c (idempotent)
    └── run.sh           # build guest (release, wasm32-wasip1), run under wasmtime, print time
```

## Known issues

- **nixpkgs `rustc` cannot build for `wasm32-wasip1`.** Its sysroot has std only for
  `wasm32-unknown-unknown`, `wasm32v1-none` and the host. The Rust toolchain therefore
  comes from the `rust-overlay` flake input instead of nixpkgs (the spec allowed this
  as a fallback). `pkgsCross.wasi32.rustc` is not usable as a host toolchain either
  (evaluation fails with an unsupported-system error). Wasmtime and OpenVINO still
  come from nixpkgs.
- **OpenVINO is found through `LD_LIBRARY_PATH`.** Wasmtime loads `libopenvino_c.so`
  at runtime; the dev shell's `shellHook` prepends the OpenVINO `lib` output to
  `LD_LIBRARY_PATH` (openvino-rs also looks at `OPENVINO_INSTALL_DIR` and
  `INTEL_OPENVINO_DIR`). Outside `nix develop`, `scripts/run.sh` will not find it.
- **Flake needs git.** `nix develop` fails with "not tracked by Git" for files git
  does not know about. `nix` also prints "Git tree is dirty" while changes are
  uncommitted; this is harmless.
- **Flag spelling.** Wasmtime's own example README uses `--wasi=nn`; `-S nn` (as in
  the spec) works with 51.0.0 and is what `scripts/run.sh` uses.
- **Single run only.** The reported time is one run, not a benchmark.
