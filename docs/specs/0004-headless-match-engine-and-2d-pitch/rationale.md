# Rationale: 0004 Headless Match Engine and 2D Pitch

Decision history for spec [0004](index.md). Not build input.

## Context

Specs 0001, 0002, and 0003 established the Godot 4.7.2 layer boundaries, the `src/data/` schemas (`MatchConfigData`, `MatchStateData`, `BallSnapshotData`, `PlayerMatchData`, `MatchTuningData`), the `MatchRunner` 30 Hz fixed timestep driver, and the `PlayerTokenView` and `UiTheme` presentation primitives. Right now, however, `MatchRunner` only increments a tick counter and `main.tscn` has no live match loop or pitch view.

Before building full player perception and Utility AI (Feature 6) or set piece restarts (Feature 8), the project needs a working vertical slice (Tracer Bullet) that connects kickoff configuration, 22 player physics, ball movement, goal detection, and a live 2D pitch. Without this slice, AI behaviors cannot be tested visually or measured across full matches.

## Options considered

### Option 1: Modular `RefCounted` simulation helpers driven by `MatchRunner` and procedural `PitchView`

Split `src/sim/` into focused `RefCounted` modules (`MatchEngine`, `BallPhysics`, `PlayerSteer`, `GoalkeeperLogic`, `MatchFlow`) orchestrated by `MatchRunner`, extend `PlayerMatchData` and `BallSnapshotData` with render ready fields, and draw the vertical pitch procedurally in `PitchView` (`Node2D`).

**Pros**:
- Pure math `RefCounted` classes have zero scene tree overhead, run fast headlessly, and are easy to unit test in isolation.
- Extending `0002` snapshot classes keeps `PitchView` completely decoupled from `src/sim/` internals.
- Procedural `_draw()` markings scale crisply at any desktop or mobile viewport size without texture blurring.

**Cons**:
- Requires maintaining clean interfaces across four small helper classes instead of one file.
- Placeholder steering in `PlayerSteer` will be replaced or upgraded when Feature 6 introduces Utility AI.

### Option 2: Scene tree child `Node` hierarchy under `MatchRunner` with static pitch sprite

Create 22 `PlayerNode` children and a `BallNode` child under `MatchRunner`, and render the pitch using a pre baked `Sprite2D` texture.

**Pros**:
- Familiar Godot scene tree inspection in the editor remote tree.
- Zero `_draw()` math needed for pitch lines once an image asset exists.

**Cons**:
- Scene tree node overhead slows down accelerated headless test sweeps.
- Pre baked textures blur or clip when fitted to varying desktop and narrow viewports.

### Option 3: Single monolithic `MatchSimulation` script inside `MatchRunner`

Place all physics, flow, goalkeeper logic, and steering directly inside `MatchRunner`.

**Pros**:
- Fewer files to navigate initially.

**Cons**:
- Harder to isolate physics bugs from phase state bugs, and creates merge friction when Feature 6 replaces steering with Utility AI.

## Rationale

Spec 0001 requires headless speed and bit identical determinism across platforms, which pure math `RefCounted` helpers deliver without Godot scene tree overhead. Splitting `MatchFlow`, `BallPhysics`, `GoalkeeperLogic`, and `PlayerSteer` cleanly isolates the placeholder movement so Feature 6 can swap in Utility AI without touching ball physics or match phase transitions. Procedural `_draw()` in `PitchView` guarantees sharp pitch lines at any resolution, matching the responsive scaling goals of Spec 0003.
