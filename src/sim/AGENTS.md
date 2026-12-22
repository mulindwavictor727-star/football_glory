# Match Simulation

## Overview

Holds the headless match simulation tree for Football Glory. All match time, deterministic random streams, kinematics, and autonomous player AI live here, isolated from rendering and menus.

## Key files

| File | Owns |
|---|---|
| `src/sim/match_runner.gd` | Fixed timestep simulation loop (30 Hz sim, 10 Hz AI cadence) and tick signals |
| `src/sim/match_rng.gd` | Deterministic PCG32 master seed container deriving isolated `ai`, `ball`, and `events` streams |
| `src/sim/match_engine.gd` | Orchestrates match flow, player perception, Utility AI decisions, movement, duels, saves, and set pieces |
| `src/sim/match_flow.gd` | Match phase state machine (`kickoff_ready`, halves, `goal_scored`, set pieces, `half_time`, `full_time`) |
| `src/sim/match_sides.gd` | Resolves team attacking direction and defending goal line across halves |
| `src/sim/ball_physics.gd` | Ball drag, capture tie breaking, goal detection, and boundary exit classification |
| `src/sim/player_steer.gd` | Formation anchor mapping, 30 Hz steering movement, and stamina drain or recovery |
| `src/sim/goalkeeper_logic.gd` | Goalkeeper positioning and set piece target override |
| `src/sim/player_perception.gd` | Builds each player's vision cone, awareness bubble, and short term ball memory |
| `src/sim/perception_frame.gd` | Transient per player perception snapshot for one AI tick |
| `src/sim/player_brain_state.gd` | Per player AI state, commit cooldowns, and ball memory |
| `src/sim/utility_ai.gd` | Scores and selects outfield and goalkeeper intents with attribute, personality, and tactical biases |
| `src/sim/player_fsm.gd` | Executes chosen intents (pass, shoot, dribble, clear, press, tackle, recover) |
| `src/sim/duel_resolver.gd` | Resolves tackle possession transfers and goalkeeper catch or parry outcomes |
| `src/sim/team_tactics.gd` | Computes per team dynamic anchors, pressing traps, cover, overlaps, and third man runs |
| `src/sim/team_tactics_context.gd` | Transient per team tactical context snapshot for one AI tick |
| `src/sim/set_piece_logic.gd` | Set piece taker selection, restart shapes, opponent clearance, and timeout safeguard |
| `src/sim/match_stats_tracker.gd` | Live per player stats, assist chains, minutes played, deterministic ratings, and match report building |
| `src/sim/diagnostic_logger.gd` | In memory ring buffer of diagnostic log entries for opt in AI debug capture and JSONL export |

## Conventions

- Keep this layer strictly headless: never reference `Node2D`, `Control`, `CanvasItem`, `DisplayServer`, `AudioServer`, `src/render`, `src/ui`, or `addons/`.
- Advance simulation state only through `MatchRunner.step_tick()` or `advance_frame()`; never implement `_process()` or `_physics_process()` in `src/sim/`.
- Use strict static typing on every variable, parameter, and return type (`project.godot` enforces `untyped_declaration=2`).
- Derive all randomness from `MatchRng` child generators; never instantiate ad hoc `RandomNumberGenerator` objects inside simulation loops.
- Expose read only snapshots and signals for render and UI observers rather than mutating presentation state directly.

## Gotchas

- `tests/test_scaffold.gd` scans simulation scripts for forbidden presentation tokens; keep new scripts under `src/sim/` free of those references.
- `MatchRunner.advance_frame()` clamps incoming frame deltas at `MAX_FRAME_DELTA` (0.25 seconds) and clamps negative speed multipliers to `0.0` (paused).
- AI debug capture is opt in via `MatchRunner.set_debug_capture_enabled()` and survives `start_match()` restarts; `DiagnosticLogger` only buffers entries in memory and never writes to disk on its own.

## Related specs

- [0001 Stack and Architecture Foundation](../../docs/specs/0001-stack-and-architecture/index.md)

_Drafted by /audit from the repo, worth a quick human pass. Edit freely: once a line stops matching this draft, later runs treat it as curated and will flag rather than overwrite it._
