# fgl cross-compilation failure with GHC 9.8.4

Minimal repro: `fgl-5.8.3.0` fails to cross-compile from Linux to Windows
with GHC 9.8.4 via haskell.nix.

## The problem

`fgl` uses `{-# ANN #-}` pragmas (HLint annotations) which require
Template Haskell evaluation at compile time. When cross-compiling, this
runs through `iserv-proxy` + Wine, which crashes:

```
fgl-lib-fgl-x86_64-w64-mingw32> Data/Graph/Inductive/Monad.hs:23:1: error: [GHC-87897]
    • Exception when trying to run compile-time code:
        External interpreter terminated (-15)
    • In the annotation: {-# ANN module "HLint: ignore Redundant lambda" #-}

fgl-lib-fgl-x86_64-w64-mingw32> Data/Graph/Inductive/Query/Dominators.hs:24:1: error: [GHC-87897]
    • Exception when trying to run compile-time code:
        getBin: Not a valid Unicode code point!
    • In the annotation: {-# ANN iDom "HLint: ignore Use ***" #-}
```

Native Linux compilation works fine.

## Reproduce

```bash
# Native build — succeeds
nix build .#native

# Cross to Windows — fails
nix build .#win
```

## Context

This blocks the GHC 9.8.4 bump for [cardano-wallet](https://github.com/cardano-foundation/cardano-wallet/pull/5093) —
the Windows test bundle cross-compilation fails because `fgl` is a transitive
dependency (via `graphviz` → `quickcheck-state-machine`).
