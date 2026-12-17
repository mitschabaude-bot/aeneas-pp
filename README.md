# aeneas-pp

`aeneas-pp` is zkSecurity's fork of [AeneasVerif/aeneas](https://github.com/AeneasVerif/aeneas), maintained for the formal soundness proof of Leap's Rust kernel (`leap-kernel`, in [zksecurity/leap](https://github.com/zksecurity/leap)).

In Leap's verification pipeline, `aeneas-pp` translates the LLBC output of [zksecurity/charon-pp](https://github.com/zksecurity/charon-pp) for the `leap-kernel` crate into warning-free Lean 4.36.0 (`Kernel.Types`, `Kernel.Funs`, and external declaration templates) with explicit recursion structure and preserved call occurrences. Its `backends/lean` directory also supplies the `Aeneas` Lean standard library that `Kernel` and Leap's refinement proofs build against.

## Relationship to upstream and Leap pins

- **Upstream base:** `d1e177bb9fdc17fa62e730d524ac905ba19776ed`
- **Commit pinned by Leap:** `9197b3f6554f9e376013ce15a65cf3917d6ff401` (134 non-merge commits over `d1e177bb`, reachable from `main`)
- **Pinned Charon fork:** `charon-pin` points to `zksecurity/charon-pp` commit `90d3f8dc4cce1bfc0be93af508ead6afee833492`

Leap's `kernel/verification/refinement/lakefile.toml` and `lake-manifest.json` pin `zksecurity/aeneas-pp` at `9197b3f6554f9e376013ce15a65cf3917d6ff401` (`subDir = "backends/lean"`). Leap's `kernel/verification/aeneas/translate.sh` checks that the 7-to-40-character revision prefixes reported by `aeneas -version` and `charon version` match that 40-character pin and `charon-pin` in the pinned checkout, refusing to run when either reported prefix does not match.

> [!NOTE]
> `flake.nix` and `flake.lock` were not updated for this fork and still reference upstream `AeneasVerif/charon` `a58d15921`. Build with `opam` and `make setup-charon` rather than Nix.

## Changes over upstream

The 134 non-merge commits in `d1e177bb..9197b3f6` fall into five areas:

1. **Charon fork integration (`charon-pin`, `scripts/check-charon-install.sh`, `scripts/update-charon-pin.sh`):** points `charon-pin` and `make setup-charon` at `zksecurity/charon-pp` commit `90d3f8dc4cce1bfc0be93af508ead6afee833492`.
2. **Symbolic interpreter extensions (`src/interp/`, `src/llbc/`, `src/PrePasses.ml`, `src/symbolic/`):**
   - **Nested and shared borrows:** mutable borrows below shared borrows, frozen borrows and join-specific matching, depth-2 nested borrows and sub-abstraction handoff, reserved borrows, and shared-loan projectors at joins.
   - **Closures and function items:** `Fn`/`FnMut` closures with `&mut` arguments, translation of `charon-pp`'s specialized `&mut`-capturing closure helpers, joining closure states with shared captures across loops, mutual recursion between functions and closures, and late-bound function items as closures.
   - **Control flow and globals:** multi-exit loops, Charon forward-break scopes without code duplication, early returns without tail joins, minimal loop and join inputs and outputs, constant arrays, and static-borrow globals.
3. **Pure micro-passes and call preservation (`src/pure/PureMicroPasses.ml`, `PureMicroPassesGeneral.ml`, `PureMicroPassesLoops.ml`, `Pure.ml`):** removes `simplify_duplicate_calls` from the pass list in `src/pure/PureMicroPasses.ml` (`2b744668`, leaving the unreferenced definition in `PureMicroPassesGeneral.ml`), stopping that pass from combining repeated calls. On every Leap extraction, `check-two-read-control.sh` runs two control examples (direct opaque and through a transparent wrapper) to confirm their repeated calls remain distinct monadic binds. Also adds `?` unfolding on `Result`/`Option`, merging of identical match branches, and clean `OWrap` wrapping arithmetic across the interpreter, pure AST, Lean extraction, and Lean library.
4. **Lean 4 backend and kernel-proof extraction flags (`src/Config.ml`, `src/Main.ml`, `src/Translate.ml`, `src/extract/`):**
   - **`-lean-factor-mutual MODULE`:** factors eligible monomorphic mutually recursive groups (in Leap, the 147-member evaluator group) into open body definitions, an explicit ordered fixpoint pack built with `aeneas_fix%`, projection getters, and per-member one-step unfolding theorems via `derive_fix_eq`, importing the supplied monotonicity module (`Kernel.Monotonicity`).
   - **`-lean-seal ITEM`:** emits sealed Lean stand-ins (`ITEM.source`, opaque `ITEM.sealed`, `ITEM`, and `ITEM.eq_source`) directly from the AST without post-processing scripts.
   - **Warning-free Lean 4.36.0 output:** emits no `set_option maxHeartbeats` or linter switches, binds unused parameters, generics, and clause binders as `_`, qualifies shadowed primitives and namespaces, avoids `dupNamespace` and `nameCheck` collisions, and adds support for arbitrary string literals, character-width pretty-printing, boolean comparisons, opaque default methods, and closure monotonicity axioms for opaque helpers.
5. **Lean 4.36.0 library port and stdlib models (`backends/lean/`):** ports the Lean library and tactics to Lean 4.36.0 and sets `preferReleaseBuild := false` in `backends/lean/lakefile.lean` so Lake builds from the pinned source. Standalone `backends/lean/lean-toolchain` and `backends/lean/lakefile.lean` still name `v4.36.0-rc2`, which Leap's root `v4.36.0` manifest overrides. Adds and updates models including `Arc` (`backends/lean/Aeneas/Std/Alloc/Sync.lean`), `Core/Borrow.lean`, `Core/FnMono.lean`, wrapping arithmetic operations (`Scalar/WrappingOps/{Neg,Shl,Shr}.lean`), `Vec.insert` and `Vec.insert_spec` (`Alloc/Vec.lean`), `Alloc/Vec/IntoIter.lean`, and `#decompose` past tuple destructurings.

## Building and running with Leap

To reproduce Leap's pinned extraction, check out commit `9197b3f6554f9e376013ce15a65cf3917d6ff401`. Install OCaml 5 and opam dependencies, fetch and build the pinned `charon-pp` binary, then build `aeneas`:

```bash
opam install src --deps-only --with-test
make setup-charon
make
```

The built binary is at `bin/aeneas`. To run Leap's extraction against the pinned binaries, follow `kernel/verification/aeneas/REPRODUCE.md` in `zksecurity/leap`. Leap's `kernel/verification/aeneas/translate.sh` invokes `aeneas` with:

```bash
aeneas -backend lean -max-recdepth 512 -split-files -strict-joins -loops-to-rec \
  -filter-trait-methods -sequential -subdir Kernel -namespace Kernel \
  -lean-factor-mutual Kernel.Monotonicity
```

plus one `-lean-seal` flag per `seal` line in `kernel/verification/aeneas/selection.txt`. Leap copies the generated `Types.lean`, `Funs.lean`, `TypesExternal_Template.lean`, and `FunsExternal_Template.lean` verbatim into `kernel/verification/refinement/generated/Kernel/` with no post-processing rewrites.

## Upstream project, papers, and license

For general Aeneas documentation and design, see [AeneasVerif/aeneas](https://github.com/AeneasVerif/aeneas) and the ICFP 2022 ([Aeneas: Rust verification by functional translation](https://dl.acm.org/doi/abs/10.1145/3547647)) and ICFP 2024 ([Sound Borrow-Checking for Rust via Symbolic Semantics](https://dl.acm.org/doi/abs/10.1145/3674640)) papers. Licensed under the Apache License, Version 2.0 ([LICENSE.md](LICENSE.md)).
