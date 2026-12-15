# 0004. Headless Match Engine and 2D Pitch

**Date**: 2026-12-12
**Status**: Accepted

## Summary

Football Glory will run a complete 11v11 match inside a headless simulation engine (game logic that runs without a screen) and display it on a live vertical 2D pitch. Players hold their formation shapes, chase loose balls, kick forward, and score past goalkeepers while a deterministic clock and scoreboard track every second from kickoff to full time. Separating pure math simulation from the 2D pitch view guarantees identical replays from a match seed and lets automated tests run thousands of ticks without opening a window.

## Requirements

**User stories**:
- As a manager, I want to watch two built in clubs play a complete 11v11 match from kickoff through half time and full time on a vertical 2D pitch so that I can follow the flow of play and scoreline.
- As a manager, I want to pause, change match speed (`1x`, `2x`, `3x`, `4x`), swap clubs, and replay the exact same match seed so that I can inspect match behavior reliably.
- As a simulation engineer, I want the match engine to run deterministically and headlessly in `src/sim/` so that automated GUT tests can verify match outcomes without rendering.

**Acceptance criteria**:
- **AC-1**: `MatchRunner` accepts a `MatchConfigData` kickoff snapshot and steps a complete 11v11 match headlessly at 30 Hz sim and 10 Hz AI ticks through `pre_kickoff`, `kickoff_ready`, `first_half`, `goal_scored` (2 second pause before kickoff reset), `half_time` (pauses until `resume_from_halftime()`), `second_half` (teams swap ends), and `full_time`, emitting `MatchEventData` for `kickoff`, `goal`, `half_time`, and `full_time`.
- **AC-2**: Running two separate matches (headless vs rendered, or two headless runs) with identical `MatchConfigData` and `master_seed` produces bit identical `MatchStateData` (ball position, ball velocity, ball owner, all 22 player positions, velocities, stamina, states, scores, and clock) and `MatchEventData` sequences at every tick.
- **AC-3**: Ball physics in `src/sim/` simulates continuous 2D velocity with turf drag (`MatchTuningData.ball_drag = 0.85`), elastic boundary bounce (`MatchTuningData.ball_bounce = 0.78`) off touchlines (`X = 0` or `68 m`) and non goal endlines (`Y = 0` or `105 m`), goal mouth detection (`7.32 m` centered goal width at `Y < 0` or `Y > 105`), and deterministic radius based possession capture (`ball_capture_radius_m = 1.35`, `ball_max_control_speed_mps = 16.0`, `kick_cooldown_ticks = 8`) with slot/player ID tie breaking.
- **AC-4**: Placeholder player movement in `src/sim/` keeps outfielders tethered to formation anchors (resolved from `MatchConfigData.home_formation` / `away_formation` and `home_setup` / `away_setup` `custom_anchor` overrides, mapped to vertical pitch meters and clamped to own half at kickoff), moves the closest player per team to chase (`player_chase_speed_mps = 7.2`) or kick (`kick_speed_pass_mps = 14.5`, `kick_speed_shot_mps = 23.0`), and moves each goalkeeper (`role_group == "GK"`, `gk_lateral_speed_mps = 5.6`) to track the ball laterally while advancing from `gk_base_offset_m` (`3.5 m`) up to `gk_max_advance_m` (`28.0 m`) in proportion to their team's attack depth when in possession, retreating on turnover.
- **AC-5**: `PlayerMatchData` (`facing_dir`, `shirt_number`, `role_group`) and `BallSnapshotData` (`last_touch_team_id`, `kick_cooldown_ticks`) carry full renderable state under `src/data/` with zero presentation imports (`Node2D`, `Control`, `CanvasItem`, `DisplayServer`, `AudioServer`, `src/render`, `src/ui`, `addons/`).
- **AC-6**: `PitchView` (`Node2D`) renders a vertical 2D pitch (Home attacking up toward `Y = 0` in the first half) fitted inside the viewport with aspect ratio scaling, procedural turf and pitch markings, a `BallView`, and 22 pooled `PlayerTokenView` instances driven solely by `MatchStateData`.
- **AC-7**: The match screen boots directly into a live vertical match between two default built in clubs, with a floating translucent scoreboard (club badges, scores, `MM:SS` clock, phase label), bottom speed controls (`Pause`, `1x`, `2x`, `3x`, `4x` mapped to `Space` and `1` through `4` via `UiInputConfig`), a quick match bar (club swap, seed input or randomize, restart), a Half Time `Continue` overlay, and a Full Time summary overlay (`Replay Same Seed`, `New Match`, and `TeamMatchStatsData` summary).
- **AC-8**: All new scripts under `src/sim/`, `src/data/`, `src/render/`, and `src/ui/` pass `gdlint`, `gdformat --check`, Godot headless boot check, and a GUT test suite (`tests/test_match_engine.gd`) verifying phase transitions, goal detection, boundary bounce, deterministic replay, speed multiplier clamping, and `PitchView` snapshot binding.

## Decision

**Chosen option**: Option 1: Modular `RefCounted` simulation helpers driven by `MatchRunner` and procedural `PitchView`.

Drive modular `RefCounted` simulation helpers (`MatchEngine`, `BallPhysics`, `PlayerSteer`, `GoalkeeperLogic`, `MatchFlow`) from `MatchRunner` at 30 Hz sim and 10 Hz AI ticks, extend `PlayerMatchData` and `BallSnapshotData` for decoupled rendering, and draw the vertical 2D pitch procedurally in `PitchView` inside a full viewport match screen.

## Feature design

**Data model sketch**:
- `MatchConfigData` (extended in `src/data/match_config_data.gd` and `MatchConfigBuilder`): holds `match_id`, `master_seed`, `home_club_id`, `away_club_id`, `tuning_id`, `tuning` (`MatchTuningData`), `home_club`, `away_club`, `home_setup`, `away_setup` (`TacticalSetupData`), `home_kit_resolved`, `away_kit_resolved`, `use_away_kit_for_away`, plus **`home_formation`** and **`away_formation`** (`FormationData` snapshots cloned by `MatchConfigBuilder.build()` with optional trailing parameters to stay compatible with Spec 0002 tests).
- `MatchTuningData` (extended in `src/data/match_tuning_data.gd` and `data/tuning/match_tuning.json`): sets `ball_drag` (`0.85`), `ball_bounce` (`0.78`), `ball_capture_radius_m` (`1.35`), `ball_max_control_speed_mps` (`16.0`), `kick_speed_pass_mps` (`14.5`), `kick_speed_shot_mps` (`23.0`), `kick_cooldown_ticks` (`8`), `player_base_speed_mps` (`6.4`), `player_chase_speed_mps` (`7.2`), `gk_lateral_speed_mps` (`5.6`), `gk_base_offset_m` (`3.5`), `gk_max_advance_m` (`28.0`), and `gk_goal_track_half_width_m` (`6.5`).
- `MatchStateData` (existing): `match_id`, `tick_index`, `phase`, `clock_seconds`, `home_score`, `away_score`, `possession_team_id`, `subs_used_home`, `subs_used_away`, `ball` (`BallSnapshotData`), `players` (`Array[PlayerMatchData]`, length `22`), `home_stats` (`TeamMatchStatsData`), `away_stats` (`TeamMatchStatsData`).
- `BallSnapshotData` (extended): `position` (`Vector2`, meters `0..68` x `0..105`), `velocity` (`Vector2`, m/s), `owner_player_id` (`String`), plus **`last_touch_team_id`** (`String`) and **`kick_cooldown_ticks`** (`int`).
- `PlayerMatchData` (extended): `player_id`, `team_id`, `position` (`Vector2`, meters), `velocity` (`Vector2`, m/s), `stamina` (`float`), `state` (`String`), plus **`facing_dir`** (`Vector2`), **`shirt_number`** (`int`), and **`role_group`** (`String`).
- `MatchEventData` (existing): `tick_index`, `minute`, `event_type` (`kickoff`, `goal`, `half_time`, `full_time`), `team_id`, `player_id`, `detail`.

**State transitions**:
`pre_kickoff` -> `kickoff_ready` -> `first_half` <-> `goal_scored` (2.0 s timer, resets to `kickoff_ready`) -> `half_time` (paused until `resume_from_halftime()`) -> `kickoff_ready` -> `second_half` <-> `goal_scored` -> `full_time`.

**API surface**:

| Symbol | Method / Signal | Key inputs | Key outputs | Notes |
|---|---|---|---|---|
| `MatchRunner` | `start_match(config: MatchConfigData)` | `config` (required) | initializes `MatchStateData` | Deep copies config; resets `MatchRng` |
| `MatchRunner` | `resume_from_halftime()` | none | transitions `half_time` to `kickoff_ready` | Ignored if not in `half_time` |
| `MatchRunner` | `get_match_state() -> MatchStateData` | none | current `MatchStateData` snapshot | Read only observer access |
| `MatchRunner` | `signal state_updated(state: MatchStateData)` | emitted per sim tick | `MatchStateData` | Drives `PitchView` and scoreboard |
| `MatchRunner` | `signal event_emitted(event: MatchEventData)` | emitted on phase/goal | `MatchEventData` | Drives goal banner and stats |
| `PitchView` | `apply_state(state: MatchStateData, config: MatchConfigData)` | `state`, `config` | updates `BallView` and 22 `PlayerTokenView`s | Maps meters to fitted `Rect2` |

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Clock tick & `MM:SS` | `clock_seconds`, formatted `MM:SS`, phase badge | Derived from `tick_count / SIM_HZ` per half (`MatchTuningData.half_duration_sec`) |
| Scoreboard & goal | `home_score`, `away_score`, `MatchEventData` | `BallPhysics` goal mouth check (`Y < 0` or `Y > 105`, centered `7.32 m`) + half time end swap |
| Player token visual | `shirt_number`, `role_group`, primary/secondary kit colors | `MatchConfigData.home_club` / `away_club`, `home_setup` / `away_setup`, `home_formation` / `away_formation` (`position_code` mapped to `GK`/`DEF`/`MID`/`FWD`), and `home_kit_resolved` / `away_kit_resolved` |
| Kickoff & anchor positions | Starting and formation anchor `(x, y)` in meters | `TacticalSlotData.custom_anchor` (if `has_custom_anchor`) else `FormationSlotData.anchor`, mapped from horizontal normalized `(depth, width)` to vertical meters (`0..68` x `0..105`), clamped to own half at `kickoff_ready` with one kicker at `(34.0, 52.5)` |
| Match stats | `possession` %, `shots`, `passes` in `TeamMatchStatsData` | Accumulated in `MatchEngine` per tick from `owner_player_id` and kick actions |
| Physics & movement tuning | Capture radius, kick speeds, cooldown, player speeds, drag, bounce | `MatchConfigData.tuning` (`MatchTuningData` loaded from `data/tuning/match_tuning.json`) |
| Goalkeeper target position | Lateral `X` and attack depth `Y` offset (`3.5 m` to `28.0 m`) | `GoalkeeperLogic`: `lerpf(gk_base_offset_m, gk_max_advance_m, clampf((team_attack_depth - 0.35) / 0.55, 0.0, 1.0))` when team has possession; `gk_base_offset_m` otherwise |
| 2D pitch coordinates | Pixel position on screen | Linear transform from sim meters (`0..68`, `0..105`) to viewport fitted `Rect2` |

**Key invariants**:
- Simulation coordinates use meters (`X` in `0.0..68.0`, `Y` in `0.0..105.0`), with Home attacking toward `Y = 0.0` in the first half and switching ends at half time.
- Exactly 22 active `PlayerMatchData` records exist per tick (11 per team, unique `player_id`).
- `BallSnapshotData.owner_player_id` is either `""` (loose ball) or matches one active `player_id`.
- Simultaneous ball capture ties break deterministically by sorted slot index and `player_id` order, never by iteration order or frame timing.
- `MatchRunner.advance_frame()` clamps frame delta to `MAX_FRAME_DELTA` (`0.25 s`) and speed multipliers to `>= 0.0`.

**Security model**:
Not applicable. Local single player simulation with no network endpoints, accounts, or regulated data.

**Critical test scenarios**:
- Happy path: run a full seeded 11v11 match headlessly from `pre_kickoff` through `half_time` (`resume_from_halftime()`) to `full_time`, verifying valid clock, 22 players, and `MatchEventData` emissions; verifies **AC-1**, **AC-4**, **AC-8**.
- Determinism: run two headless matches with the same `MatchConfigData` and `master_seed` and assert identical `MatchStateData` fields at sampled ticks and identical final score and events; verifies **AC-2**.
- Physics & boundaries: verify turf drag slows a kicked ball, touchline and non goal endline impacts bounce elastically inside bounds, and crossing `Y < 0` or `Y > 105` within `7.32 m` goal width triggers `goal_scored` and increments the right team score; verifies **AC-3**.
- Data boundary & view binding: verify `src/sim/` and `src/data/` contain zero presentation tokens, `PlayerMatchData` / `BallSnapshotData` serialize cleanly, and `PitchView.apply_state()` positions `BallView` and 22 `PlayerTokenView` nodes inside the fitted pitch rect; verifies **AC-5**, **AC-6**, **AC-7**, **AC-8**.

## Build plan

Ordered for Tracer Bullet delivery (thin end to end slice through data, sim, render, and UI, then hardened with tests):

1. Extend `MatchConfigData` (`home_formation`, `away_formation`, plus optional `MatchConfigBuilder.build()` formation parameters and validation), `MatchTuningData` (plus `data/tuning/match_tuning.json` and `DataRegistry` validation), `BallSnapshotData`, and `PlayerMatchData` under `src/data/` with the formation snapshot, physics, speed, goalkeeper tuning, and renderable snapshot fields; satisfies **AC-3**, **AC-4**, **AC-5**.
2. Implement `MatchFlow`, `BallPhysics`, `GoalkeeperLogic`, `PlayerSteer`, and `MatchEngine` under `src/sim/`, and wire `MatchRunner` (`start_match()`, `resume_from_halftime()`, `get_match_state()`, `state_updated`, `event_emitted`); satisfies **AC-1**, **AC-2**, **AC-3**, **AC-4**.
3. Build `PitchView` and `BallView` under `src/render/` to draw the vertical 2D pitch markings, fit the viewport aspect ratio, and pool 22 `PlayerTokenView` instances driven by `MatchStateData`; satisfies **AC-6**.
4. Build the Match Screen UI (`src/ui/match_screen.gd` and `scenes/main.tscn`) with floating translucent scoreboard, `1x`/`2x`/`3x`/`4x` speed and pause controls wired to `UiInputConfig`, quick club/seed/restart bar, Half Time `Continue` overlay, and Full Time summary overlay; satisfies **AC-7**.
5. Add `tests/test_match_engine.gd` and run `gdlint`, `gdformat --check`, Godot headless boot check, and full GUT test suite; satisfies **AC-8**.

## Consequences

**Positive**:
- A complete 11v11 match runs both headlessly and visually on day one, unblocking Feature 6 (Utility AI) and Feature 7 (Tactics).
- Bit identical seeded replayability makes AI tuning and bug reproduction fast and reliable.

**Negative / tradeoffs**:
- Elastic boundary bounce creates arcade like rebounds off touchlines until Feature 8 adds throw ins, corners, and goal kicks.
- Placeholder `PlayerSteer` will clump slightly around the ball compared to Feature 6 Utility AI.

**Neutral**:
- `main.tscn` will boot directly into the live match view until Feature 9 introduces the pre match Squad Selection screen.
