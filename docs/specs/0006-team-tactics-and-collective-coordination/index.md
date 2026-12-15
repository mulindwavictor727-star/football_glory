# 0006. Team Tactics and Collective Coordination

**Date**: 2026-12-13
**Status**: Accepted

## Summary

Football Glory will connect each club's formation anchors, six team tactical sliders, and per slot player instructions to coordinated team play inside the headless match simulation (game logic that runs without a screen). A new team tactics helper will compute dynamic pitch anchors, pressing triggers, cover assignments, and wide overlaps once per AI tick before individual players score their actions. This makes tactical choices visibly reshape team spacing, pressing traps, and attacking runs while keeping individual decisions autonomous and deterministic.

## Requirements

**User stories**:
- As a manager, I want my formation anchors, team sliders (`mentality`, `passing_style`, `attacking_width`, `pressing_intensity`, `defensive_line`, `compactness`), and slot instructions (`duty`, `stay_back`, `get_forward`, `press_more`, `roam`) to drive collective pressing, cover, support runs, and overlaps so that my tactical choices visibly change how the team plays.
- As a simulation engineer, I want collective coordination computed deterministically at 10 Hz AI ticks inside `src/sim/` with data driven tuning in `MatchTuningData` so that tactical contrast is measurable across seeded headless matches.

**Acceptance criteria**:
- **AC-1**: `TeamTactics` computes a `TeamTacticsContext` per team on each 10 Hz AI tick in `MatchEngine`, shifting dynamic formation anchors based on `ball_zone_progress` (`0.0..1.0` from `state.ball.position.y` along `MatchSides.attack_direction`), team phase (`attack`, `defend`, `transition`), `mentality`, `defensive_line`, `attacking_width`, `compactness`, and slot `duty` and flags (`stay_back`, `get_forward`, `roam`, with slot `0` `GK` excluded from outfield shifts), while resetting cleanly to base anchors during `kickoff_ready` and `half_time`.
- **AC-2**: Collective pressing responds to `pressing_intensity`, slot `press_more`, and pressing triggers (`pressing_intensity >= 3` with the ball within `press_trigger_radius_m` of `defensive_line_y` and either carrier within `10.0` m of a touchline, loose ball from an opponent touch, or ball moving backward toward the opponent goal) by keeping one primary presser on the ball and assigning up to `press_support_cap` (`2`) nearby teammates to `cover_targets` blocking passing lanes, while disqualifying players with `stamina < 25.0` inside `TeamTactics` (unless all outfielders are exhausted) so fresher teammates step up.
- **AC-3**: Off ball attacking coordination triggers wide overlaps (`overlap_runner_id` and `overlap_target` for wide `FB` or `W` slots when the carrier is in the attacking half and `attacking_width >= 3`) and third man support runs (`third_man_runner_id` and `third_man_target` for `CM` or `AM` slots with `get_forward` or `roam`), with `stay_back` taking strict precedence over `get_forward` if both are set on a slot.
- **AC-4**: `UtilityAi.choose_action` accepts an optional `team_context: TeamTacticsContext = null` parameter (preserving backward compatibility with existing unit tests), uses `team_context.dynamic_anchors` directly without double applying `_defensive_anchor` drops, applies weighted utility modifiers from `passing_style` (`1` = direct/long, `5` = short/possession) and `mentality` (forward progression and shot appetite), and scales dynamic anchor adherence (`0.65..1.0`) by `PersonalityData.tactical_awareness`.
- **AC-5**: `MatchTuningData` (`src/data/match_tuning_data.gd` and `data/tuning/match_tuning.json`) adds `DataRegistry` validated tactical tuning fields (`tactical_line_step_m`, `tactical_width_step_scale` and `tactical_compactness_step_scale` bounded in `0.0..0.30`, `press_trigger_radius_m`, `press_support_cap`, `overlap_lead_m`) with safe `from_dict` defaults, and `data/tactics/iron_vale_442.json` plus `redwood_athletic_433.json` are tuned to provide a true compact low block counter preset (`defensive_line = 2`, `mentality = 2`).
- **AC-6**: Across a 6 seed batch of 10 minute headless matches, contrasting tactical setups (high press wide attacking versus compact low block direct counter) produce measurable, statistically separated differences sampled by `tests/test_team_tactics.gd` in average defensive line height, team width, possession share, short versus long pass ratio, shots, and presses without introducing ball deadlocks or breaking deterministic replay.
- **AC-7**: All new and updated scripts pass `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd` boundary checks, and a new GUT test suite (`tests/test_team_tactics.gd`) covering anchor shifts, pressing triggers and support caps, overlaps, `tactical_awareness` scaling, conflicting slot flag guardrails, and multi seed tactical separation.

## Decision

**Chosen option**: Option 2: Dedicated `TeamTactics` and `TeamTacticsContext` helpers alongside `UtilityAi`.

Compute team phase, dynamic anchors, pressing triggers, cover assignments, and overlap runners in a transient `TeamTactics` helper per 10 Hz AI tick inside `src/sim/`, pass the resulting `TeamTacticsContext` into `UtilityAi.choose_action` as an optional parameter, and store tactical multipliers in `MatchTuningData`.

**Implementation skills**: `godot-gdscript` (`godotengine/godot`, `.agents/skills/godot-gdscript/`) · `godot-gdscript-patterns` (`godotengine/godot`, `.agents/skills/godot-gdscript-patterns/`) · `godot-testing` (`godotengine/godot`, `.agents/skills/godot-testing/`)

## Rationale

Reasoning and options: see [rationale.md](rationale.md).

## Feature design

**Data model sketch**:

| Entity | Location | Key / Ownership | Key Fields and Types | Bounds and Notes |
|---|---|---|---|---|
| `TeamTacticsContext` | `src/sim/team_tactics_context.gd` | Transient `RefCounted` per team (`team_id: String`) | `phase: String`, `ball_zone_progress: float`, `defensive_line_y: float`, `pressing_trigger_active: bool`, `primary_presser_id: String`, `cover_targets: Dictionary`, `overlap_runner_id: String`, `overlap_target: Vector2`, `third_man_runner_id: String`, `third_man_target: Vector2`, `dynamic_anchors: Dictionary` | Recomputed each 10 Hz AI tick; `dynamic_anchors` and `cover_targets` map `player_id` to `Vector2` pitch meters (`UtilityAi.PITCH_MARGIN_M` `2.0` clamp); never persisted |
| `MatchTuningData` | `src/data/match_tuning_data.gd` and `data/tuning/match_tuning.json` | Extended existing config (`id: String`) | `tactical_line_step_m: float` (`6.0`), `tactical_width_step_scale: float` (`0.12`), `tactical_compactness_step_scale: float` (`0.10`), `press_trigger_radius_m: float` (`16.0`), `press_support_cap: int` (`2`), `overlap_lead_m: float` (`12.0`) | Validated by `DataRegistry` (`0.0..0.30` for width and compactness scales); safe defaults in `from_dict` for backward compatibility |
| `TacticalSetupData` | `data/tactics/*.json` | Existing setup (`id: String`, `club_id: String`) | Existing `6` sliders (`1..5`, `passing_style` `1` = direct to `5` = short) and `11` `TacticalSlotData` duties and flags | `iron_vale_442.json` tuned to compact low block (`defensive_line = 2`, `mentality = 2`) and conflicting `stay_back`/`get_forward` flags cleaned |

**State transitions**:
- `TeamTacticsContext.phase`: transitions per 10 Hz AI tick between `attack` (team owns ball OR `last_touch_team_id == team_id` while pass is in flight, preventing every pass flicker), `defend` (opponent owns ball), and `transition` (loose ball with `last_touch_team_id != team_id`). During `kickoff_ready` and `half_time`, `MatchEngine` clears `TeamTacticsContext` pressing triggers and resets `dynamic_anchors` to base formation positions.

**API surface**:

| Class | Method | Key inputs | Key outputs | Notes |
|---|---|---|---|---|
| `TeamTactics` | `build_context(team_id, state, config, brains) -> TeamTacticsContext` | `team_id: String`, `MatchStateData`, `MatchConfigData`, `_brains: Dictionary` | Populated `TeamTacticsContext` | Deterministic iteration over `state.players` in slot order |
| `UtilityAi` | `choose_action(player, roster_player, brain, frame, state, config, is_primary_presser, claimed_marks = {}, team_context = null) -> Dictionary` | Existing inputs plus optional `team_context: TeamTacticsContext` | Decision `Dictionary` (`intent`, `target_pos`, `target_player_id`, `score`) | Falls back to base anchor behavior when `team_context` is `null` |
| `MatchEngine` | `_run_ai_tick() -> void` | Internal `_state`, `_config`, `_brains` | Builds home and away `TeamTacticsContext` and passes matching context to `UtilityAi` | Updates `PlayerBrainState` and `PlayerFsm` deterministically |

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Dynamic formation anchor | `TeamTacticsContext.dynamic_anchors[player_id]` | `TacticalSlotData.custom_anchor` or `FormationSlotData.anchor` (slot `0` `GK` excluded from outfield shifts), neutral baseline `(slider - 3)`, shifted by `ball_zone_progress`, `TacticalSetupData` (`mentality`, `defensive_line`, `attacking_width`, `compactness`), `TacticalSlotData` (`duty`, `stay_back`, `get_forward`, `roam` pull toward open half space near ball X), `MatchTuningData` tactical scales, and `PersonalityData.tactical_awareness` (`0.65..1.0` tracking fidelity), clamped to `UtilityAi.PITCH_MARGIN_M` (`2.0`) |
| Pressing trigger and cover | `pressing_trigger_active`, `primary_presser_id`, `cover_targets` | `TacticalSetupData.pressing_intensity` (`>= 3`), `TacticalSlotData.press_more`, ball within `press_trigger_radius_m` (`16.0`) of `defensive_line_y`, touchline (`10.0` m) or loose/backward ball state, `press_support_cap` (`2`), and `stamina >= 25.0` eligibility; cover targets route through `UtilityAi` `mark` or `support` |
| Wide overlap and third man runs | `overlap_runner_id`, `overlap_target`, `third_man_runner_id`, `third_man_target` | Ball carrier position, `TacticalSetupData.attacking_width` and `mentality`, `TacticalSlotData` (`position_code`, `duty`, `get_forward`, `roam`, `stay_back`), and `MatchTuningData.overlap_lead_m` (`12.0`) clamped inside half space margins |
| On ball tactical bias | `UtilityAi` pass and shoot score adjustments | `TacticalSetupData.passing_style` (`1` = direct/long, `5` = short/possession) and `mentality` (`1..5`), `OutfieldAttrsData`, and `PerceptionFrame` |

**Key invariants**:
- `stay_back` always overrides `get_forward` if both flags are enabled on the same `TacticalSlotData`.
- At most `1` primary presser and `press_support_cap` (`2`) cover pressers are assigned per team on any 10 Hz AI tick.
- Players with critically low stamina dampen pressing utility back toward `hold_shape` rather than sprinting indefinitely.
- `TeamTactics` and `TeamTacticsContext` remain strictly headless under `src/sim/` with zero presentation imports and zero ad hoc `RandomNumberGenerator` instances.
- When `team_context` is `null`, `UtilityAi.choose_action` preserves Spec 0005 behavior without breaking existing unit tests.

**Security model**:
Not applicable. Local single player headless simulation with no authentication, network endpoints, or personal data.

**Critical test scenarios**:
- Anchor and line shifts: high `defensive_line` and `mentality` shift outfield anchors noticeably higher up the pitch than low `defensive_line` and `mentality`, and high `attacking_width` spreads wide slots farther toward the touchlines; verifies **AC-1**, **AC-5**.
- Pressing triggers and support cap: when `pressing_intensity` is high and a pressing trigger fires, `TeamTactics` assigns `1` primary presser and up to `press_support_cap` (`2`) cover pressers while remaining teammates hold shape or mark, and low stamina dampens pressing; verifies **AC-2**, **AC-5**.
- Overlap and conflicting flag guardrails: a wide defender or midfielder with `get_forward` overlaps a wide ball carrier when `stay_back` is false, whereas setting `stay_back = true` suppresses forward overlap runs; verifies **AC-3**.
- Awareness and passing style bias: higher `tactical_awareness` tightens anchor adherence, `passing_style` shifts short versus direct pass selection, and `UtilityAi` still runs cleanly when `team_context` is `null`; verifies **AC-4**.
- Multi seed tactical separation: across a multi seed batch of 10 minute headless matches, high press wide attacking setups produce measurably higher defensive line height, pressing actions, and wider average positioning than compact low block counter setups with deterministic replay; verifies **AC-6**, **AC-7**.

## Build plan

Ordered for **Tracer Bullet** delivery so the data tuning and thin `TeamTactics` anchor thread run end to end through `MatchEngine` and `UtilityAi` first, followed by pressing traps, overlaps, awareness scaling, club preset tuning, and full multi seed verification:

1. Extend `MatchTuningData`, `DataRegistry` validation, and `data/tuning/match_tuning.json` with the six tactical coordination tuning fields (`tactical_line_step_m`, `tactical_width_step_scale`, `tactical_compactness_step_scale`, `press_trigger_radius_m`, `press_support_cap`, `overlap_lead_m`), satisfies **AC-5**.
2. Implement `TeamTacticsContext` and `TeamTactics` in `src/sim/` for team phase detection and dynamic anchor shifting (`mentality`, `defensive_line`, `attacking_width`, `compactness`, `duty`, `stay_back`, `get_forward`, `roam`, and restart resets), and wire `TeamTactics` into `MatchEngine._run_ai_tick()` and `UtilityAi.choose_action(..., team_context = null)`, satisfies **AC-1**, **AC-3**, **AC-4**.
3. Implement collective pressing triggers, `press_support_cap` lane cover assignments, low stamina press dampening, wide overlap triggers, `passing_style` and `mentality` utility weights, and `tactical_awareness` fidelity scaling across `TeamTactics` and `UtilityAi`, satisfies **AC-2**, **AC-3**, **AC-4**.
4. Tune built in `data/tactics/*.json` presets for clear style contrast, add `tests/test_team_tactics.gd` covering unit invariants and multi seed separation thresholds, and verify `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd`, and the full GUT suite pass, satisfies **AC-5**, **AC-6**, **AC-7**.

## Consequences

**Positive**:
- Tactical sliders and player instructions become visibly and measurably connected to team shape, pressing traps, and attacking runs on the 2D pitch.
- Keeping `TeamTacticsContext` transient and `team_context` optional preserves clean boundaries and keeps all existing Spec 0005 tests working.

**Negative / tradeoffs**:
- Adding a per team `TeamTactics.build_context` pass at 10 Hz adds modest CPU work per AI tick and introduces more interacting tuning parameters to balance alongside `match_tuning.json`.
- Without Feature 8 (set piece restarts) and Feature 11 (AI debug overlay) yet, some tactical runs near touchlines still bounce off bounds and coordination roles are verified through tests rather than visual overlays.

**Neutral**:
- Existing `data/tactics/*.json` presets may receive slider adjustments so the four sample clubs demonstrate distinct styles out of the box.

## Follow-up

- [ ] Feature 8 (`Essential set piece restarts`) will coordinate throw in, corner, and goal kick positioning using `TeamTactics` anchors.
- [ ] Feature 11 (`AI debug overlay and diagnostic logs`) can optionally visualize `TeamTacticsContext` defensive line height and pressing trap targets on the pitch.
