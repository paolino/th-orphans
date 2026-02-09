{
  description = "Repro: fgl fails to cross-compile to Windows with GHC 9.8.4 (ANN pragmas crash iserv-proxy)";

  inputs = {
    haskellNix.url = "github:input-output-hk/haskell.nix";
    nixpkgs.follows = "haskellNix/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, haskellNix, flake-utils }:
    flake-utils.lib.eachSystem [ "x86_64-linux" ] (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          inherit (haskellNix) config;
          overlays = [ haskellNix.overlay ];
        };

        pkgsCross = import nixpkgs {
          inherit system;
          inherit (haskellNix) config;
          overlays = [ haskellNix.overlay ];
          crossSystem = nixpkgs.lib.systems.examples.ucrt64;
        };

        compiler-nix-name = "ghc984";

        project-cross = pkgsCross.haskell-nix.cabalProject' {
          src = ./.;
          inherit compiler-nix-name;
        };

        project-native = pkgs.haskell-nix.cabalProject' {
          src = ./.;
          inherit compiler-nix-name;
        };

      in {
        packages = {
          # Native build — should succeed
          native = project-native.hsPkgs.fgl-cross-repro.components.library;

          # Cross to Windows — expected to fail:
          #   fgl's {-# ANN #-} pragmas crash the external interpreter
          win = project-cross.hsPkgs.fgl-cross-repro.components.library;
        };

        devShells.default = project-native.shellFor {
          tools = { cabal = "latest"; };
        };
      }
    );

  nixConfig = {
    extra-substituters = [ "https://cache.iog.io" ];
    extra-trusted-public-keys = [
      "hydra.iohk.io:f/Ea+s+dFdN+3Y/G+FDgSq+a5NEWhJGzdjvKNGv0/EQ="
    ];
    allow-import-from-derivation = true;
  };
}
