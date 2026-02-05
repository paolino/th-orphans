# Cross-compiling th-orphans 0.13.17 to Windows with haskell.nix

## Overview

This project attempts to cross-compile `th-orphans-0.13.17` from
Linux (`x86_64-linux`) to Windows (`x86_64-w64-mingw32`) using
[haskell.nix](https://github.com/input-output-hk/haskell.nix).

## The Template Haskell + Cross-Compilation Problem

`th-orphans` provides orphan instances (`Ord`, `Lift`, `Show`, `Eq`)
for Template Haskell datatypes. It *uses* TH internally (via `th-lift`,
`th-reify-many`, etc.), which means TH splices must execute at compile
time.

When cross-compiling, GHC produces code for the *target* platform
(Windows), but TH splices need to *run* on the build platform (Linux).
GHC solves this with the **external interpreter** (`iserv`):

```
GHC (Linux) <--pipes--> iserv-proxy <--socket--> iserv.exe (Wine)
```

haskell.nix sets this up automatically for `mingwW64` targets, using
Wine to run the Windows-native `iserv.exe`.

## Build Targets

```bash
# Sanity check: build natively first
nix build .#native

# Cross-compile th-orphans directly from Hackage
nix build .#win-hackage

# Cross-compile via the wrapper cabal project
nix build .#win-project
```

## Prerequisites

- NixOS or Nix with flakes enabled
- `x86_64-linux` build machine
- IOG binary cache configured (speeds things up enormously):

```
# /etc/nix/nix.conf or ~/.config/nix/nix.conf
extra-substituters = https://cache.iog.io
extra-trusted-public-keys = hydra.iohk.io:f/Ea+s+dFdN+3Y/G+FDgSq+a5NEWhJGzdjvKNGv0/EQ=
```

## Known Issues and Workarounds

### 1. Wine/iserv hangs or segfaults

TH splices in `th-orphans` are *pure* (no `runIO`, no file-embed,
no git-rev), so they should work under Wine without issues. However,
if the iserv process hangs:

- Check that Wine is functional: `nix shell nixpkgs#wine64 -c wine64 --version`
- Try pinning a different GHC version (`ghc964`, `ghc982`, `ghc9101`)
- Some GHC versions have cross-TH bugs fixed in later releases

### 2. th-orphans 0.13.17 not found in index

If the Hackage index state doesn't include 0.13.17 yet:

```nix
# In the cabalProject' call:
index-state = "2026-02-05T00:00:00Z";
```

Or for hackage-package, ensure haskell.nix's Hackage snapshot is recent
enough (update your flake lock).

### 3. Dependencies failing to cross-compile

`th-orphans` 0.13.17 depends on:
- `base`
- `template-haskell`
- `th-compat`
- `th-lift`
- `th-reify-many`

All of these are pure Haskell with no C FFI, so they should
cross-compile cleanly. If any fail, add overrides in `modules`:

```nix
modules = [{
  packages.th-lift.ghcOptions = [ ... ];
  # or
  packages.th-reify-many.patches = [ ./fix-something.patch ];
}];
```

### 4. "Couldn't find a target code interpreter"

This means GHC isn't finding the external interpreter. haskell.nix
should configure this automatically. If it doesn't:

```nix
modules = [{
  packages.th-orphans.ghcOptions = [ "-fexternal-interpreter" ];
}];
```

### 5. Slow builds

The first build will compile a cross-targeting GHC from source if
there's no binary cache hit. This can take 1-2 hours. Use the IOG
cache (`cache.iog.io`) to avoid this.

## Alternative: Avoid cross-compilation entirely

If you just need `th-orphans` on Windows and don't strictly need
to cross-compile, consider:

1. **Native Windows build** via GHCup on Windows / WSL2
2. **GitHub Actions** with `windows-latest` runner
3. **Static Linux binary** via `pkgsMusl` (if Windows isn't the real target)

## Structure

```
.
├── flake.nix                  # haskell.nix flake with cross targets
├── th-orphans-cross.cabal     # wrapper project depending on th-orphans
├── src/
│   └── Lib.hs                 # minimal module importing th-orphans
└── README.md
```
