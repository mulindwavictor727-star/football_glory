# 0007. Essential Set Piece Restarts

**Date**: 2026-12-15
**Status**: Accepted

## Summary

Football Glory will detect when the ball leaves the pitch across a touchline or non goal endline and restart play with autonomous throw ins, corners, and goal kicks. Instead of bouncing off pitch walls, the match transitions into a live setup phase where the assigned taker moves to the spot, teammates and opponents take role aware positions, and play resumes cleanly without deadlocks. Adding real restarts completes the core match loop inside the headless simulation (game logic that runs without a screen) and keeps every restart deterministic for seeded replays.

## Context

In the current match engine, `BallPhysics` bounces the ball back onto the pitch whenever it crosses a touchline or an endline outside the goal mouth. While this prevented the ball from getting lost during early development, it creates unrealistic pinball rebounds along the sidelines and denies teams natural territorial resets, attacking corners, and goalkeeper distribution from goal kicks.

The simulation already tracks `BallSnapshotData.last_touch_team_id`, runs at a fixed 30 Hz physics step and 10 Hz AI step, and decouples rendering so `PitchView` and `MatchScreen` read only `MatchStateData`. Any restart system must preserve deterministic seeded replay, never stall or deadlock if a player is slow or blocked, and keep all tuning values data driven in `MatchTuningData`.

## Requirements

**User stories**:
- As a manager, I want balls that cross the touchline or non goal endline to trigger throw ins, corners, and goal kicks so that matches flow like real football.
- As a manager, I want players to move into realistic set piece shapes and pick sensible restart targets autonomously while the scoreboard shows the active restart type.
- As a simulation engineer, I want set piece detection, positioning, and timeout safeguards to run deterministically inside `src/sim/` with data driven tuning in `MatchTuningData`.

**Acceptance criteria**:
- **AC-1**: `BallPhysics.step_with_result()` detects touchline exits (`X < 0` or `X > pitch_width_m`) and non goal endline exits (`Y < 0` or `Y > pitch_length_m` outside `goal_width_m`) instead of bouncing, updates `last_touch_team_id` on captures, kicks, tackles, and goalkeeper saves or parries (falling back to the defending team if empty), awards `corner` when `last_touch_team_id == defending_team_id` and `goal_kick` otherwise on endline exits, and returns a 4 key `Dictionary` (`scoring_team_id`, `exit_type`, `restart_team_id`, `spot_pos`, defaulted to `""` / `Vector2.ZERO`) while preserving `BallPhysics.step() -> String` as a backward compatible wrapper.
- **AC-2**: `MatchFlow` and `MatchEngine` transition active play into a live set piece phase (`throw_in`, `corner`, or `goal_kick`) stored in `MatchStateData.phase` and `MatchStateData.set_piece` (`SetPieceStateData`), keeping the match clock running during setup and ending the half immediately (`half_time` or `full_time`) if `clock_seconds >= half_duration_sec` is reached before the restart executes.
- **AC-3**: `SetPieceLogic` selects the restart taker (same flank `FB` within `15.0 m` over nearest outfielder for throw ins, `GK` or nearest player fallback for goal kicks, highest `passing + shooting` outfielder in the attacking third or nearest outfielder fallback for corners) and computes role aware target positions (taker at `spot_pos` exempt from `PlayerSteer` edge clamping, `GoalkeeperLogic` target override on goal kicks, box attackers and defenders on corners, short and long outlets on goal kicks and throw ins, and opponents clamped beyond `throw_in_opponent_clearance_m`, `corner_opponent_clearance_m`, or outside the `40.32 m` by `16.5 m` penalty area on goal kicks) while players steer into place.
- **AC-4**: Once the taker reaches `spot_pos` and `set_piece_ready_delay_sec` elapses, or when `set_piece_setup_timeout_sec` expires (snapping the taker to `spot_pos` as a deadlock safeguard), `SetPieceLogic` launches the ball from `0.15 m` inward of `spot_pos` toward a live passing target (clamping post variance direction inward so it never re exits immediately), applies `kick_cooldown_ticks` to prevent immediate self capture, resets `_gk_save_resolved`, emits a `MatchEventData` (`throw_in`, `corner`, or `goal_kick`), clears `set_piece.active`, and restores the active half phase (`first_half` or `second_half`).
- **AC-5**: `MatchTuningData` (`src/data/match_tuning_data.gd`, including `from_dict` and `to_dict`, plus `data/tuning/match_tuning.json`, validated by `DataRegistry._validate_tuning()`) adds data driven set piece tuning fields (`set_piece_setup_timeout_sec`, `set_piece_ready_delay_sec`, `throw_in_speed_mps`, `corner_kick_speed_mps`, `goal_kick_speed_mps`, `corner_opponent_clearance_m`, `throw_in_opponent_clearance_m`, `goal_kick_spot_offset_m`) with safe defaults and bounds.
- **AC-6**: `MatchScreen` displays `THROW IN`, `CORNER`, and `GOAL KICK` phase labels on the scoreboard during set pieces, `PitchView` renders the ball at the restart spot and players moving into set piece positions from `MatchStateData`, and `TeamTactics`, `PlayerPerception`, and `UtilityAi` resolve half attack direction via `state.half_number == 2 or state.phase == "second_half"` accurately during and after set piece phases.
- **AC-7**: All new and updated scripts pass `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd` headless boundary checks, and a new GUT test suite (`tests/test_set_pieces.gd`) verifying exit classification, last touch attribution, deterministic seeded replay (`900` to `1,800` ticks), setup timeout recovery, half clock expiry during setup, and a fast multi seed sweep (`half_duration_sec = 120.0`) with zero deadlocks; slice verification runs `-gselect=test_set_pieces.gd` first and runs the full GUT suite once at completion.

## Options considered

### Option 1: Instant snap reposition on out of play

When the ball crosses a boundary, immediately teleport the taker to the restart spot, snap teammates and opponents to preset offsets, pause briefly like a goal kickoff, and launch the kick or throw.

**Pros**:
- Simplest state machine with minimal steering code.
- Zero risk of a taker getting stuck on the way to the ball.

**Cons**:
- Sudden player teleports look jarring on a live 2D pitch during frequent throw ins.
- Breaks the visual continuity of open play flowing into set piece shapes.

### Option 2: Dedicated `SetPieceLogic` helper with live setup phase and timeout safeguard

Add a `SetPieceLogic` (`RefCounted`) helper in `src/sim/` paired with a typed `SetPieceStateData` on `MatchStateData` and tuning fields in `MatchTuningData`. When `BallPhysics` reports a boundary exit, `MatchFlow` enters the matching restart phase while players steer live to role aware set piece positions, guarded by a setup timeout that snaps and executes if a taker is delayed.

**Pros**:
- Smooth, believable player movement into throw in, corner, and goal kick shapes without teleports.
- Cleanly isolates restart geometry, taker selection, and target scoring from `MatchEngine` and `BallPhysics`.
- Typed `SetPieceStateData` on `MatchStateData` keeps `PitchView`, `MatchScreen`, and future highlight replays decoupled.

**Cons**:
- Requires careful coordination with `MatchFlow` half numbers so helpers checking `state.phase` do not misread second half direction.
- Slightly more steering and state transition logic to test than instant snap restarts.

### Option 3: Handle set piece states inline inside `MatchEngine` and `MatchFlow`

Keep all boundary classification, taker selection, and positioning inside `MatchEngine` and store transient restart fields as private member variables without a dedicated `SetPieceStateData` model.

**Pros**:
- Fewer new files in `src/sim/` and `src/data/`.

**Cons**:
- Bloats `MatchEngine` beyond its orchestration role.
- Hides restart state from `MatchStateData`, making future debug overlays and highlight replays harder to build.

## Decision

**Chosen option**: Option 2: Dedicated `SetPieceLogic` helper with live setup phase and timeout safeguard.

Out of play exits will trigger a live setup phase managed by `SetPieceLogic` in `src/sim/`, backed by `SetPieceStateData` on `MatchStateData` and data driven tuning in `MatchTuningData`.

## Rationale

Football Glory relies on watching autonomous players react believably on a live 2D pitch. Instant teleports (Option 1) would feel abrupt on every touchline throw in, whereas inline engine state (Option 3) would couple presentation and replay needs into `MatchEngine` internals. A dedicated `SetPieceLogic` helper with a typed `SetPieceStateData` snapshot keeps `src/sim/` modular, preserves strict headless decoupling, and guarantees deadlock free completion via a data driven setup timeout.

## Feature design

**Data model sketch**:
- `SetPieceStateData` (`src/data/set_piece_state_data.gd`, `RefCounted`):
  - `active: bool` (default `false`)
  - `restart_type: String` (`""`, `"throw_in"`, `"corner"`, `"goal_kick"`)
  - `team_id: String` (restarting club ID)
  - `taker_player_id: String` (assigned taker ID)
  - `spot_pos: Vector2` (exact restart spot in pitch meters)
  - `setup_elapsed_sec: float` (elapsed setup time for timeout guard)
  - `ready_elapsed_sec: float` (elapsed pause once taker reaches `spot_pos`)
  - `substate: String` (`""`, `"moving"`, `"ready"`)
- `MatchStateData` (`src/data/match_state_data.gd`):
  - Add `half_number: int = 1` (maintained by `MatchFlow` across `initialize()` and `resume_from_halftime()`).
  - Add `set_piece: SetPieceStateData = null` (initialized in `MatchFlow.initialize()` so standalone flow tests never null deref).
  - Extend `phase` values to include `"throw_in"`, `"corner"`, and `"goal_kick"` alongside existing match phases.
- `MatchEventData` (`src/data/match_event_data.gd`):
  - Support `event_type` values `"throw_in"`, `"corner"`, and `"goal_kick"` with `team_id`, `primary_player_id` (taker), and `pitch_pos` (`spot_pos`).
- `MatchTuningData` (`src/data/match_tuning_data.gd` and `data/tuning/match_tuning.json`, serialized in both `from_dict` and `to_dict`, validated in `DataRegistry._validate_tuning()`):
  - `set_piece_setup_timeout_sec: float = 6.0` (must be `> 0.0`)
  - `set_piece_ready_delay_sec: float = 0.45` (must be `>= 0.0`)
  - `throw_in_speed_mps: float = 12.5` (must be `> 0.0`)
  - `corner_kick_speed_mps: float = 17.5` (must be `> 0.0`)
  - `goal_kick_speed_mps: float = 20.5` (must be `> 0.0`)
  - `corner_opponent_clearance_m: float = 9.15` (must be `>= 0.0`)
  - `throw_in_opponent_clearance_m: float = 2.0` (must be `>= 0.0`)
  - `goal_kick_spot_offset_m: float = 5.5` (bounded in `1.0..16.5`)

**State transitions**:
- `first_half` or `second_half` -> `"throw_in"` / `"corner"` / `"goal_kick"` (`substate = "moving"`) when `BallPhysics` detects a non goal boundary exit; immediately sets `ball.position = spot_pos`, `ball.velocity = Vector2.ZERO`, `ball.owner_player_id = ""`, clears `state.ext["pending_pass"]`, and resets `_gk_save_resolved = false`. During setup, `MatchEngine` runs `SetPieceLogic.step_setup()` plus `PlayerSteer` (with `taker_player_id` exempt from the `0.75 m` edge clamp) and `GoalkeeperLogic` at 30 Hz while skipping `BallPhysics` and `_update_possession_stats()`.
- `"moving"` -> `"ready"` when the assigned taker is within `0.8 m` of `spot_pos` (or immediately on `setup_elapsed_sec >= set_piece_setup_timeout_sec`, snapping the taker to `spot_pos`).
- `"ready"` -> `first_half` or `second_half` (via `MatchFlow.complete_set_piece()`) once `ready_elapsed_sec >= set_piece_ready_delay_sec`, launching the ball from `0.15 m` inward of `spot_pos`, applying `kick_cooldown_ticks`, resetting `_gk_save_resolved`, clearing `set_piece.active` (resetting fields), and emitting `MatchEventData` (resuming `BallPhysics` on the next tick).
- Any set piece phase -> `"half_time"` (half 1) or `"full_time"` (half 2) immediately when `clock_seconds >= half_duration_sec`, clearing `set_piece.active`.

**API surface**:
| Component / Method | Signature / Role | Key inputs | Key outputs | Auth | Key errors / guards |
|---|---|---|---|---|---|
| `MatchSides.defending_goal_y` | Resolves defending endline Y | `team_id: String`, `config: MatchConfigData`, `half_number: int` | `0.0` or `pitch_length_m` | internal sim | Invalid team falls back to `pitch_length_m` |
| `BallPhysics.step_with_result` (`step` kept as wrapper) | Detects goal or boundary exit | `ball`, `players`, `config`, `half_number`, `delta_seconds` | `Dictionary` (`scoring_team_id`, `exit_type`, `restart_team_id`, `spot_pos`) | internal sim | Null `ball`/`config` pushes error and returns empty defaults |
| `MatchFlow.begin_set_piece` | Enters restart phase and spots ball | `state`, `restart_type`, `team_id`, `taker_id`, `spot_pos` | Updates `state.phase`, `state.set_piece`, and `state.ball` | internal sim | Rejected outside active halves |
| `MatchFlow.complete_set_piece` | Restores active half and logs event | `state` | `MatchEventData` (`throw_in`, `corner`, `goal_kick`) | internal sim | Returns `null` if not in set piece phase |
| `SetPieceLogic.prepare_restart` | Selects taker and computes initial shape | `state`, `config`, `half_number`, `exit_result` | Taker ID and per player target positions | internal sim | Empty `last_touch_team_id` falls back to defending team |
| `SetPieceLogic.step_setup` | Advances timers, steers players, executes restart | `state`, `brains`, `config`, `half_number`, `delta_seconds`, `rng` | `bool` (`true` when ready to execute restart) | internal sim | Timeout at `set_piece_setup_timeout_sec` forces snap and execute |
| `MatchScreen._phase_text` | Formats scoreboard phase label | `phase: String` | `"THROW IN"`, `"CORNER"`, `"GOAL KICK"` | UI read only | Unknown phase falls back to `phase.to_upper()` |

**Value sourcing**:
| Action | Value produced / displayed | Source |
|---|---|---|
| Classify boundary exit | `exit_type` (`throw_in`, `corner`, `goal_kick`) and `restart_team_id` | Derived by `BallPhysics` checking `goal_team` first, then endline `Y` before touchline `X` on simultaneous crossing; on endline exits `last_touch_team_id == defending_team_id` awards `corner` to attacker, else `goal_kick` to defender (`MatchSides.defending_goal_y`) |
| Spot the ball for restart | `spot_pos: Vector2` | Touchline `X` (`0.0` or `pitch_width_m`) with `Y` clamped to `[1.0, pitch_length_m - 1.0]` for `throw_in`; corner `X` (`0.0` or `pitch_width_m`) closest to exit `X` and `defending_goal_y` for `corner`; `(pitch_width_m * 0.5, goal_kick_spot_offset_m` if `defending_goal_y == 0.0` else `pitch_length_m - goal_kick_spot_offset_m)` for `goal_kick` |
| Assign restart taker | `taker_player_id: String` | Derived by `SetPieceLogic`: `GK` (or nearest outfielder fallback) for `goal_kick`; same flank `FB` within `15.0 m` over nearest outfielder for `throw_in`; highest `passing + shooting` outfielder in attacking third (or nearest outfielder fallback) for `corner` |
| Resolve half direction during set piece | `half_number: int` | `MatchStateData.half_number` (kept in sync by `MatchFlow`) read via `state.half_number == 2 or state.phase == "second_half"` in `PlayerPerception`, `TeamTactics`, and `UtilityAi` |
| Execute restart kick or throw | Ball `velocity`, `kick_cooldown_ticks`, `last_touch_team_id` | Open teammate scored from all teammates (`UtilityAi` pass scoring without vision cone blindspot), falling back to nearest outfield teammate or forward wing clear; `MatchRng.ball` applies angular variance clamped inward; speed and `kick_cooldown_ticks` from `MatchTuningData` |
| Render scoreboard phase | Scoreboard phase text | `MatchStateData.phase` mapped in `MatchScreen._phase_text()` |

**Key invariants**:
- Goal detection in `BallPhysics` always runs before boundary out of play detection so shots inside `goal_width_m` still score goals.
- Every boundary exit outside the goal mouth triggers exactly one set piece (`throw_in`, `corner`, or `goal_kick`); the ball never bounces back into play off touchlines or endlines.
- A set piece setup never deadlocks: `setup_elapsed_sec >= set_piece_setup_timeout_sec` snaps the taker to `spot_pos` and executes the restart.
- If `clock_seconds >= half_duration_sec` during a set piece phase, `MatchFlow.step()` clears `set_piece.active` and transitions immediately to `half_time` or `full_time`.
- `last_touch_team_id` is updated on goalkeeper saves/parries and tackles as well as ball captures and kicks, ensuring accurate corner vs goal kick attribution.
- `src/sim/` remains strictly headless with zero presentation or `addons/` references, and deterministic `MatchRng` streams govern any target tie breaking or kick variance.

**Security model**:
Not applicable. Football Glory runs a local single player match simulation with no network endpoints, accounts, or external data access.

**Critical test scenarios**:
- Happy path (throw in, corner, goal kick): kicking the ball across each boundary transitions to the right phase, moves taker and teammates into role aware shapes, executes the restart toward a teammate, emits `MatchEventData`, and resumes play, verifies **AC-1**, **AC-2**, **AC-3**, **AC-4**, **AC-6**.
- Goalkeeper save attribution: a shot parried by the goalkeeper over the endline awards a `corner` to the attacking team rather than a `goal_kick`, verifies **AC-1**.
- Setup timeout deadlock safeguard: stalling the assigned taker beyond `set_piece_setup_timeout_sec` snaps the taker to `spot_pos` and executes the restart cleanly, verifies **AC-4**, **AC-7**.
- Half clock expiry during setup: reaching `half_duration_sec` during `throw_in`, `corner`, or `goal_kick` transitions directly to `half_time` or `full_time` and clears `set_piece.active`, verifies **AC-2**, **AC-7**.
- Deterministic multi seed sweep: running seeded matches with `half_duration_sec = 120.0` (and `900` to `1,800` tick replay checks) produces bit identical `MatchStateData` and `MatchEventData` sequences on replay and completes with zero deadlocks, verifies **AC-5**, **AC-7**.

## Build plan

Ordered in Tracer Bullet vertical slices through data, simulation, UI/pitch view, and verification:

1. Add `SetPieceStateData`, `MatchStateData.set_piece`, `MatchTuningData` set piece fields, `data/tuning/match_tuning.json` defaults, and `DataRegistry` validation, satisfies **AC-2**, **AC-5**.
2. Replace `BallPhysics` boundary bounce with out of play exit classification and `last_touch_team_id` updates on saves, parries, and tackles, plus `MatchFlow` set piece phase transitions, clock expiry handling, and `MatchEventData` emission, satisfies **AC-1**, **AC-2**, **AC-4**.
3. Implement `SetPieceLogic` in `src/sim/` (taker selection, role aware shapes, opponent clearance, live passing target execution, and setup timeout safeguard) and wire it into `MatchEngine`, ensuring `half_number` is preserved for `PlayerPerception`, `TeamTactics`, and `UtilityAi`, satisfies **AC-3**, **AC-4**, **AC-6**.
4. Update `MatchScreen._phase_text()` and verify `PitchView` rendering during set piece phases, then add `tests/test_set_pieces.gd` (using `half_duration_sec = 120.0` for multi seed sweeps and `900` to `1,800` ticks for replay determinism), verify with `-gselect=test_set_pieces.gd` first, and run `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd`, and the full GUT suite once at completion, satisfies **AC-6**, **AC-7**.

## Consequences

**Positive**:
- Matches flow naturally with authentic touchline and endline restarts instead of arcade wall bounces.
- Typed `SetPieceStateData` and `MatchEventData` entries give future highlight replays and audio cues clean hooks.
- Data driven `MatchTuningData` parameters let balancing happen in JSON without code edits.

**Negative / tradeoffs**:
- Live setup phases consume match clock seconds, which slightly reduces active open play time per half compared to wall bouncing.
- Adds a new `SetPieceStateData` object and `SetPieceLogic` class that must stay synchronized with `MatchFlow` half tracking.

**Neutral**:
- Existing `MatchFlow` and `BallPhysics` unit tests that assert boundary bounces will need updates to expect out of play restarts.

## Follow-up

- [ ] Update any existing `tests/test_match_engine.gd` boundary bounce test cases to verify the new out of play restart behavior when implementing Slice 2.
