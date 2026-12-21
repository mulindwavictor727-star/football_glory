# 0005. Player Perception and Utility AI

**Date**: 2026-12-13
**Status**: Accepted

## Summary

Football Glory will replace placeholder ball chasing with autonomous player intelligence inside the headless simulation engine (game logic that runs without a screen). Each of the 22 players will sense teammates, opponents, and space through a limited forward vision cone and close awareness bubble, score candidate actions with Utility AI (a math scoring system that picks the best move for the moment), and execute them through a clean state machine shaped by individual attributes and personality. Keeping perception, scoring, duels, and movement in small single purpose modules makes match play readable, deterministic, and easy to tune without scripted plays.

## Requirements

**User stories**:
- As a manager, I want my footballers to perceive their surroundings, choose between passing, shooting, dribbling, clearing, pressing, marking, and supporting, and execute based on their attributes and personality so that matches look like real autonomous football.
- As a simulation engineer, I want perception, Utility AI scoring, duels, and stamina to run deterministically at 10 Hz AI and 30 Hz sim ticks inside `src/sim/` so that seeded headless matches remain bit identical and verifiable.

**Acceptance criteria**:
- **AC-1**: `PlayerPerception` builds a deterministic `PerceptionFrame` per player at each 10 Hz AI tick using a forward vision cone (`vision_cone_half_deg` scaled by `vision_range_base_m` to `vision_range_max_m` from `OutfieldAttrsData.vision`), a 360 degree close awareness bubble (`awareness_radius_m`), and short term memory decay (`memory_decay_sec`) stored in private `PlayerBrainState` inside `src/sim/`, resetting cleanly on kickoff and half time.
- **AC-2**: `UtilityAi` scores candidate actions on each 10 Hz AI tick (`pass`, `shoot`, `dribble`, `clear` when in possession; `press`, `mark`, `support`, `hold_shape` when out of possession; `save`, `distribute_short`, `distribute_clear` for `GK`) using `PerceptionFrame`, `OutfieldAttrsData` or `GoalkeeperAttrsData`, `PersonalityData`, and a hysteresis bonus plus commit cooldown on the active intent so decisions do not oscillate between adjacent ticks.
- **AC-3**: Out of possession coordination prevents ball clumping by capping primary ball pressing to the best positioned challenger per team while remaining defenders and midfielders mark nearby threats, move into passing support lanes, or hold their formation anchor.
- **AC-4**: `PlayerFsm` and `PlayerSteer` execute the chosen intent at 30 Hz sim ticks with attribute driven speed, pass/shoot accuracy error via `MatchRng.ai()`, stamina drain during sprints and presses (`stamina_drain_rate`), and stamina recovery when holding shape (`stamina_recovery_rate`), visibly degrading sprint pace and execution quality when `stamina` is low.
- **AC-5**: `DuelResolver` resolves one on one ball challenges deterministically using `tackling`, `strength`, `dribbling`, `composure`, and `MatchRng.ball()`, winning possession cleanly and applying a short `stagger_cooldown_ticks` recovery window to the beaten player, and resolves goalkeeper shot saves (`catch` versus `parry`) using `GoalkeeperAttrsData.reflexes`, `GoalkeeperAttrsData.handling`, and `gk_save_reach_m`.
- **AC-6**: `MatchTuningData` (`src/data/match_tuning_data.gd` and `data/tuning/match_tuning.json`) holds typed, `DataRegistry` validated fields for perception, stamina, duels, and goalkeeper reach, while `PlayerMatchData` (`src/data/player_match_data.gd`) exposes lightweight read only `intent` (`String`) and `target_position` (`Vector2`) snapshot fields with zero presentation imports.
- **AC-7**: Seeded headless 10 minute matches between two equal sample clubs run deterministically from kickoff to full time with balanced football flow (roughly 1.5 to 4.0 total goals, 12 to 28 total shots, 65% to 85% pass completion, and zero permanent ball deadlocks), and swapping high versus low attribute squads measurably changes pass completion, shot conversion, and duel win rates.
- **AC-8**: All new and updated scripts pass `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd` boundary checks, and a new GUT test suite (`tests/test_player_ai.gd`) covering perception cone/memory, Utility AI scoring and hysteresis, duel/save resolution, stamina effects, determinism, and seeded match balance.

## Decision

**Chosen option**: Option 1: Modular perception, Utility AI, FSM, and duel helpers in `src/sim/` with lightweight snapshot hooks.

Split player intelligence into focused `RefCounted` helpers (`PlayerPerception`, `UtilityAi`, `PlayerFsm`, `DuelResolver`) driven by `MatchEngine` at 10 Hz AI ticks, keep 30 Hz movement and stamina in `PlayerSteer` and `GoalkeeperLogic`, store perception memory privately in `PlayerBrainState`, and add typed tuning and lightweight `intent`/`target_position` snapshot fields under `src/data/`.

**Implementation skills**: `godot-gdscript` (`godotengine/godot`, `.agents/skills/godot-gdscript/`) · `godot-gdscript-patterns` (`godotengine/godot`, `.agents/skills/godot-gdscript-patterns/`) · `godot-testing` (`godotengine/godot`, `.agents/skills/godot-testing/`)

## Rationale

Reasoning and options: see [rationale.md](rationale.md).

## Feature design

**Data model sketch**:
- `MatchTuningData` (extended in `src/data/match_tuning_data.gd` and `data/tuning/match_tuning.json`): adds `vision_range_base_m` (`float`, `18.0`), `vision_range_max_m` (`float`, `36.0`), `vision_cone_half_deg` (`float`, `65.0`), `awareness_radius_m` (`float`, `6.0`), `memory_decay_sec` (`float`, `3.0`), `stamina_drain_rate` (`float`, `1.8`), `stamina_recovery_rate` (`float`, `0.9`), `tackle_cooldown_ticks` (`int`, `15`), `stagger_cooldown_ticks` (`int`, `18`), and `gk_save_reach_m` (`float`, `2.2`).
- `PlayerMatchData` (extended in `src/data/player_match_data.gd`): adds `intent` (`String`, default `""`) and `target_position` (`Vector2`, default `Vector2.ZERO`) with backward compatible `to_dict()` / `from_dict()` support.
- `PlayerBrainState` (`src/sim/player_brain_state.gd`, internal `RefCounted`): keyed 1:1 by `player_id` inside `MatchEngine`; holds `memory_positions` (`Dictionary`), `memory_ages_sec` (`Dictionary`), `ball_last_seen_pos` (`Vector2`), `ball_memory_age_sec` (`float`), `action_cooldown_ticks` (`int`), `stagger_ticks` (`int`), `fsm_state` (`String`), `current_intent` (`String`), `target_position` (`Vector2`), and `pass_target_id` (`String`).
- `PerceptionFrame` (`src/sim/perception_frame.gd`, transient `RefCounted`): per player per 10 Hz AI tick; holds `visible_teammates` (`Array`), `visible_opponents` (`Array`), `nearest_opponent_dist_m` (`float`), `pressure_score` (`float`), `open_space_dir` (`Vector2`), `ball_visible` (`bool`), and `known_ball_pos` (`Vector2`).

**State transitions**:
- Outfield FSM (`PlayerFsm`): `hold_shape` <-> `press` <-> `tackle` <-> `stagger` (expires after `stagger_cooldown_ticks` back to `hold_shape`) | `support` | `mark` | `control` <-> `dribble` | `pass` | `shoot` | `clear`.
- Goalkeeper FSM: `gk_guard` <-> `gk_dive_save` -> `gk_hold` -> (`distribute_short` | `distribute_clear`) -> `gk_guard`.

**API surface**:

| Class | Method | Key inputs | Key outputs | Notes |
|---|---|---|---|---|
| `PlayerPerception` | `build_frame(player, brain, state, config)` | `PlayerMatchData`, `PlayerBrainState`, `MatchStateData`, `MatchConfigData` | `PerceptionFrame` | Updates `PlayerBrainState` memory and builds visible/known pitch view |
| `UtilityAi` | `choose_action(player, roster_player, brain, frame, state, config, is_primary_presser)` | player data, `PerceptionFrame`, `MatchStateData`, presser flag | `Dictionary` (`intent`, `target_pos`, `target_player_id`, `score`) | Scores candidate actions with attribute/personality bias and hysteresis |
| `PlayerFsm` | `apply_decision(player, brain, decision, state, config, rng)` | decision `Dictionary`, `MatchStateData`, `MatchRng` | updates `PlayerBrainState` + executes kick/pass/clear when triggered | Emits kick velocity changes and updates `TeamMatchStatsData` |
| `DuelResolver` | `resolve_tackle(challenger, carrier, challenger_data, carrier_data, tuning, rng)` | both players, roster data, `MatchTuningData`, `MatchRng` | `bool` (tackler won ball) | Applies `stagger_cooldown_ticks` and `tackle_cooldown_ticks` |
| `DuelResolver` | `resolve_gk_save(gk_player, gk_data, ball, tuning, rng)` | GK data, `BallSnapshotData`, `MatchTuningData`, `MatchRng` | `String` (`none`, `catch`, `parry`) | Checks `gk_save_reach_m`, `reflexes`, and `handling` |
| `PlayerSteer` | `step_movement(players, brains, config, delta_seconds)` | `players`, `brains`, `MatchConfigData`, `delta_seconds` | updated positions, velocities, `stamina`, and snapshot `intent`/`target_position` | Enforces stagger freeze and stamina pace scaling |

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Vision cone & memory | `PerceptionFrame` visible sets and `known_ball_pos` | `OutfieldAttrsData.vision`, `PlayerMatchData.facing_dir`, and `MatchTuningData` (`vision_range_base_m`, `vision_range_max_m`, `vision_cone_half_deg`, `awareness_radius_m`, `memory_decay_sec`) |
| Utility AI scores | Winning `intent`, `target_pos`, `target_player_id` | `PerceptionFrame`, `OutfieldAttrsData` / `GoalkeeperAttrsData`, `PersonalityData`, `PlayerBrainState.current_intent` hysteresis, and `MatchConfigData` formation anchor |
| Pass & shot velocity | `BallSnapshotData.velocity`, kick error angle | `MatchTuningData` (`kick_speed_pass_mps`, `kick_speed_shot_mps`), `OutfieldAttrsData` (`passing`, `shooting`, `composure`) / `GoalkeeperAttrsData.distribution`, `stamina`, and `MatchRng.ai()` |
| Tackle duel & stagger | Possession transfer, `stagger_ticks`, `tackles` stat | `OutfieldAttrsData` (`tackling`, `strength`, `dribbling`, `composure`), `MatchTuningData` (`tackle_cooldown_ticks`, `stagger_cooldown_ticks`), and `MatchRng.ball()` |
| Goalkeeper save | `catch` vs `parry` outcome, `saves` stat | `GoalkeeperAttrsData` (`reflexes`, `handling`), `MatchTuningData.gk_save_reach_m`, ball speed, and `MatchRng.ball()` |
| Stamina drain & pace | `PlayerMatchData.stamina`, effective speed | `OutfieldAttrsData.stamina`, `OutfieldAttrsData.pace`, `MatchTuningData` (`stamina_drain_rate`, `stamina_recovery_rate`, `player_base_speed_mps`, `player_chase_speed_mps`) |
| Debug snapshot fields | `PlayerMatchData.intent`, `PlayerMatchData.target_position` | Copied from `PlayerBrainState` inside `MatchEngine` per tick |

**Key invariants**:
- All perception, Utility AI, duel, and stamina randomness derives exclusively from `MatchRng.ai()` and `MatchRng.ball()`; zero ad hoc `RandomNumberGenerator` instances exist in `src/sim/`.
- `PlayerPerception`, `UtilityAi`, `PlayerFsm`, and `DuelResolver` iterate players in deterministic slot/ID order so identical seeds produce bit identical `MatchStateData` at every tick.
- At most one outfielder per team holds the `press` primary challenger role against the ball carrier on any 10 Hz AI tick, preventing 11 player swarming.
- `PlayerBrainState` resets completely on `kickoff_ready` and `half_time` transitions so stale ball memory never leaks across restarts.
- `src/sim/` and `src/data/` remain strictly headless with zero presentation imports.

**Security model**:
Not applicable. Local single player simulation with no network endpoints, authentication, or regulated data.

**Critical test scenarios**:
- Perception cone and memory: verify an opponent inside the forward vision cone is visible, an opponent behind the player outside `awareness_radius_m` is hidden, and last seen ball position decays after `memory_decay_sec`; verifies **AC-1**, **AC-8**.
- Utility AI scoring and hysteresis: verify a player in shooting range with high `shooting` prefers `shoot`, a pressured carrier with an open teammate prefers `pass`, and close scores do not flip every 10 Hz tick; verifies **AC-2**, **AC-3**, **AC-8**.
- Duel, goalkeeper save, and stamina: verify `DuelResolver` transfers possession and sets `stagger_ticks` on successful tackles, `GoalkeeperLogic` catches or parries shots using `reflexes` and `handling`, and sprinting drains `stamina` while reducing effective pace; verifies **AC-4**, **AC-5**, **AC-6**, **AC-8**.
- Seeded match balance and attribute contrast: run seeded 10 minute headless matches and verify deterministic replay, balanced goals/shots/pass completion ranges without deadlocks, and measurable differences between high and low attribute squads; verifies **AC-7**, **AC-8**.

## Build plan

Ordered for Tracer Bullet delivery (schema and tuning first, then thin autonomous AI loop through `MatchEngine`, then duels/saves/stamina, then balance tuning and full verification):

1. Extend `MatchTuningData` (`data/tuning/match_tuning.json` and `DataRegistry` validation) and `PlayerMatchData` (`intent`, `target_position`) under `src/data/` with backward compatible serialization; satisfies **AC-6**.
2. Implement `PlayerBrainState`, `PerceptionFrame`, and `PlayerPerception` under `src/sim/` with vision cone, close awareness bubble, and memory decay; satisfies **AC-1**.
3. Implement `UtilityAi` and `PlayerFsm` under `src/sim/` (on ball pass/shoot/dribble/clear, off ball primary presser cap, mark/support/hold shape, hysteresis, and commit cooldowns) and wire them into `MatchEngine` and `PlayerSteer` at 10 Hz AI and 30 Hz movement ticks; satisfies **AC-2**, **AC-3**, **AC-4**.
4. Implement `DuelResolver` and stamina drain/recovery in `PlayerSteer` and `GoalkeeperLogic` (attribute driven tackles, stagger cooldowns, shot saves, and goalkeeper distribution); satisfies **AC-4**, **AC-5**.
5. Tune `data/tuning/match_tuning.json` against seeded 10 minute headless runs, add `tests/test_player_ai.gd`, and run `gdlint`, `gdformat --check`, Godot headless boot check, and the full GUT suite; satisfies **AC-7**, **AC-8**.

## Consequences

**Positive**:
- Matches become genuinely autonomous and readable, with attributes and personality producing visible differences in passing, shooting, pressing, and duels.
- Lightweight `intent` and `target_position` fields on `PlayerMatchData` prepare Feature 11's AI debug overlay without extra snapshot churn.

**Negative / tradeoffs**:
- Running perception and Utility AI scoring for 22 players at 10 Hz adds CPU work per AI tick compared to placeholder steering, requiring clean squared distance math and early exits.
- Without Feature 7's team wide pressing triggers and overlaps yet, teams hold basic formation shape and local support rather than coordinated tactical traps.

**Neutral**:
- Out of bounds rebounds from Spec 0004 remain until Feature 8 adds throw ins, corners, and goal kicks.

## Follow-up

- [ ] Feature 7 (`Team tactics and collective coordination`) will feed team mentality, pressing intensity, width, and defensive line modifiers directly into `UtilityAi` weights.
- [ ] Feature 11 (`AI debug overlay and diagnostic logs`) will render `PlayerMatchData.intent` and `PlayerMatchData.target_position` on the 2D pitch.
