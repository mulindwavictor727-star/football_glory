# Match Simulation

## Overview

Holds the headless match simulation tree for Football Glory. All match time, deterministic random streams, kinematics, and autonomous player AI live here, isolated from rendering and menus.

## Key files

| File | Owns |
|---|---|
| `src/sim/match_runner.gd` | Fixed timestep simulation loop (30 Hz sim, 10 Hz AI cadence) and tick signals |
| `src/sim/match_rng.gd` | Deterministic PCG32 master seed container deriving isolated `ai`, `ball`, and `events` streams |

## Conventions

- Keep this layer strictly headless: never reference `Node2D`, `Control`, `CanvasItem`, `DisplayServer`, `AudioServer`, `src/render`, `src/ui`, or `addons/`.
- Advance simulation state only through `MatchRunner.step_tick()` or `advance_frame()`; never implement `_process()` or `_physics_process()` in `src/sim/`.
- Use strict static typing on every variable, parameter, and return type (`project.godot` enforces `untyped_declaration=2`).
- Derive all randomness from `MatchRng` child generators; never instantiate ad hoc `RandomNumberGenerator` objects inside simulation loops.
- Expose read only snapshots and signals for render and UI observers rather than mutating presentation state directly.

## Gotchas

- `tests/test_scaffold.gd` scans simulation scripts for forbidden presentation tokens; keep new scripts under `src/sim/` free of those references.
- `MatchRunner.advance_frame()` clamps incoming frame deltas at `MAX_FRAME_DELTA` (0.25 seconds) and clamps negative speed multipliers to `0.0` (paused).

## Related specs

- [0001 Stack and Architecture Foundation](../../docs/specs/0001-stack-and-architecture/index.md)

_Drafted by /audit from the repo, worth a quick human pass. Edit freely: once a line stops matching this draft, later runs treat it as curated and will flag rather than overwrite it._
