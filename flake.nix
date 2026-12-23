{
  description = "WASI-NN PoC (CPE-202 COA): one image-classification inference via Wasmtime + OpenVINO";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # nixpkgs' rustc has no wasm32-wasip1 standard library, so the Rust
    # toolchain comes from rust-overlay (the version is pinned in flake.lock).
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, rust-overlay }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ (import rust-overlay) ];
      };
      rust = pkgs.rust-bin.stable.latest.minimal.override {
        targets = [ "wasm32-wasip1" ];
      };
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          rust
          pkgs.wasmtime
          pkgs.openvino
          pkgs.curl
          pkgs.coreutils # sha256sum
        ];
        # wasmtime loads libopenvino_c.so at runtime (openvino-rs "runtime-linking");
        # it searches OPENVINO_INSTALL_DIR, INTEL_OPENVINO_DIR and LD_LIBRARY_PATH.
        shellHook = ''
          export LD_LIBRARY_PATH="${pkgs.openvino.lib}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        '';
      };
    };
}
