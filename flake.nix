{
  description = "Cross-compile th-orphans 0.13.17 to Windows via haskell.nix";

  inputs = {
    haskellNix.url = "github:input-output-hk/haskell.nix";
    nixpkgs.follows = "haskellNix/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, haskellNix, flake-utils }:
    flake-utils.lib.eachSystem [ "x86_64-linux" ] (system:
      let
        # ── Native pkgs (for tooling / dev shell) ──────────────
        pkgs = import nixpkgs {
          inherit system;
          inherit (haskellNix) config;
          overlays = [ haskellNix.overlay ];
        };

        # ── Cross-compiling pkgs targeting Windows ─────────────
        # haskell.nix uses Wine + iserv-proxy to run TH splices
        pkgsCross = import nixpkgs {
          inherit system;
          inherit (haskellNix) config;
          overlays = [ haskellNix.overlay ];
          crossSystem = nixpkgs.lib.systems.examples.ucrt64;
        };

        # Pick a GHC version known to work with haskell.nix cross
        compiler-nix-name = "ghc984";

        # ── Approach 1: build th-orphans directly from Hackage ─
        #    This asks haskell.nix to fetch + build a single
        #    Hackage package (and all its deps) for the target.
        th-orphans-win = pkgsCross.haskell-nix.hackage-package {
          name = "th-orphans";
          version = "0.13.17";
          inherit compiler-nix-name;
          modules = [
            {
              # Wine + iserv-proxy is needed for TH during cross.
              # haskell.nix sets this up automatically, but we can
              # add extra flags / overrides here if needed.

              # If TH splices hang or segfault under Wine, you can
              # try bumping the timeout or patching specific pkgs:
              # packages.th-orphans.ghcOptions = [ "-fexternal-interpreter" ];
            }
          ];
        };

        # ── Approach 2: use cabalProject with our wrapper ──────
        #    Wraps th-orphans in a local cabal project so we get
        #    full control over the build plan and modules.
        project-cross = pkgsCross.haskell-nix.cabalProject' {
          src = ./.;
          inherit compiler-nix-name;
          modules = [
            {
              # Force TH packages to use the external interpreter
              # (Wine-based on mingwW64). haskell.nix normally does
              # this automatically, but being explicit can help debug.
              packages.th-orphans.ghcOptions = [
                # "-fexternal-interpreter"   # usually auto-set
              ];
            }
          ];
          # If cabal solver can't find 0.13.17 in the default index
          # state, you may need:
          # index-state = "2026-02-01T00:00:00Z";
        };

        # Also build natively for comparison / sanity check
        project-native = pkgs.haskell-nix.cabalProject' {
          src = ./.;
          inherit compiler-nix-name;
        };

      in {
        # ── Packages ───────────────────────────────────────────

        packages = {
          # Native build (sanity check)
          native = project-native.hsPkgs.th-orphans-cross.components.library;

          # Cross to Windows — direct from Hackage
          win-hackage = th-orphans-win.components.library;

          # Cross to Windows — via our wrapper project
          win-project = project-cross.hsPkgs.th-orphans-cross.components.library;
        };

        # ── Dev shell (native) ─────────────────────────────────
        devShells.default = project-native.shellFor {
          tools = {
            cabal = "latest";
            # haskell-language-server = "latest";  # optional
          };
        };
      }
    );

  nixConfig = {
    extra-substituters = [
      "https://cache.iog.io"
    ];
    extra-trusted-public-keys = [
      "hydra.iohk.io:f/Ea+s+dFdN+3Y/G+FDgSq+a5NEWhJGzdjvKNGv0/EQ="
    ];
    allow-import-from-derivation = true;
  };
}
