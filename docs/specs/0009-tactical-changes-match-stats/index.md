# 0009. Tactical Changes and Match Stats

**Date**: 2026-12-22
**Status**: In Progress
**Companion docs**: [Rationale](rationale.md)

## Summary

Football Glory will let you adjust tactics and queue substitutions during a match from a slide over drawer that pauses play automatically while open. Substitutions are capped at 5 per team and execute cleanly at the next ball out of play stoppage (set piece restart, goal kickoff, or half time), including simple fatigue substitutions for the Away team after minute 60. A live stats view, expanded Full Time team stats, per player match ratings, and optional report saving reuse the existing headless data models and local save repository.

## Requirements

**User stories**:
- As a manager, I want to open a paused in match drawer at any time or from Half Time to edit team sliders, formation presets, slot roles, duties, flags, and custom anchors, then Apply or Cancel cleanly so that my tactical plan adapts to the match.
- As a manager, I want to queue and cancel substitutions (up to 5 per team) that execute at the next ball out of play stoppage so that fresh players enter the match realistically without breaking simulation determinism.
- As a manager, I want the opposing Away team to make simple fatigue substitutions after minute 60 so that full matches feel competitive and balanced.
- As a manager, I want to see live team stats during play, expanded team stats and 1.0 to 10.0 per player ratings at Full Time, and optionally save a match report locally so that I can judge performance and compare tactical changes.

**Acceptance criteria**:
- **AC-1**: `MatchScreen` provides a live Stats chip on the scoreboard bar, a Tactics drawer toggle button (renaming the existing `"Tactics"` back button to `"Squad"` to avoid label collision), and a Half Time quick button that open a slide over drawer with `[Tactics | Subs | Stats]` tabs while automatically pausing `MatchRunner` and locking speed/pause controls and hotkeys until closed (restoring the prior speed index when closed, and keeping the Half Time overlay visible if opened at `half_time`); `Tactics` supports full editing matching pre match (`6` team sliders, formation presets, slot `role_id`, `duty`, `stay_back` / `get_forward` / `press_more` / `roam` flags with the `stay_back` vs `get_forward` conflict guard using shared `ROLE_CATALOG` / `MUTUALLY_EXCLUSIVE_FLAGS` constants, and `TacticsPitchControl` dragging with slot `0` GK locked) inside a working draft committed only on **Apply** via `TacticalChangeCommand` (showing inline errors without closing on failure), while **Cancel** discards edits without mutating the running match; `Subs` queues and cancels pending substitutions immediately against `pending_subs`.
- **AC-2**: `MatchRunner` exposes `apply_tactical_change(command: TacticalChangeCommand, formation: FormationData = null)`, `queue_substitution(command: SubstitutionCommand)`, `cancel_pending_substitution(team_id: String, out_player_id: String)`, and `get_active_setup(team_id: String)` using `"home"` / `"away"` selectors (rejecting empty `team_id`), validated against live `_config.*_setup`, `active_lineup`, `substitution_history`, `pending_subs`, `phase != "full_time"`, and `MatchTuningData.max_substitutions` (`5` per team), returning structured error arrays on invalid requests; when `formation` is supplied, `MatchEngine` validates `formation.id == new_setup.formation_id` and 11 slots, updates `_config.home_formation`/`away_formation` and `_config.home_setup`/`away_setup` in place, and immediately refreshes `brain.anchor_position` and `player.role_group`.
- **AC-3**: Queued substitutions sit in `MatchStateData.pending_subs` and execute deterministically right before play resumes at the next stoppage (`throw_in`, `corner`, `goal_kick`, goal kickoff reset, or `half_time` transition, plus flushing any subs queued during Half Time inside `resume_from_halftime()` before `_reset_for_kickoff()`): the incoming player replaces `state.players[i]` in place (preserving deterministic slot order), inherits the outgoing player's slot (`position_code`, `role_id`, `duty`, flags, custom anchor) and current pitch position, registers its real attrs and `shirt_number` in `PlayerSteer._attr_cache`, swaps `_brains` keys in place, clears `out_player_id` from `GoalkeeperLogic._target_positions`, rewrites `set_piece.taker_player_id` / `ball.owner_player_id` / `ball.last_touch_player_id` if pointing to `out_player_id`, enters with `stamina = 100.0` (intentionally fresh) and cleared kick/tackle/stagger cooldowns, updates `_config.*_setup` (without returning `out_player_id` to `bench_player_ids`), `active_lineup`, and `subs_used_home` / `subs_used_away`, and emits a `substitution` `MatchEventData` (`team_id = club_id`, `primary_player_id = in_player_id`, `secondary_player_id = out_player_id`, `pitch_pos = out_player.position`); any unexecuted pending subs drop cleanly when entering `full_time` (from any phase, including set pieces).
- **AC-4**: On 10 Hz AI ticks during `second_half` once overall elapsed match ratio `((half_number - 1) * half_duration_sec + clock_seconds) / (half_duration_sec * 2.0) >= MatchTuningData.ai_sub_minute_ratio` (`0.67`, approximately minute 60 of 90), the Away team queues at most 1 deterministic fatigue substitution per AI tick when an active non GK Away starter (not already in `pending_subs`) has stamina below `MatchTuningData.ai_sub_stamina_threshold` (`40.0`) and `subs_used_away + pending_away < 5`: pick the lowest stamina starter (tie break: lowest `slot_index`, then `player_id`) and the first unused non GK Away bench player in `bench_player_ids` order matching `role_group` (derived from `natural_position`), else the first unused non GK bench player (skip if only GK remains), routed through `queue_substitution`.
- **AC-5**: `PlayerMatchSummaryData` adds `passes_attempted: int`, `shots_on_target: int`, `saves: int`, and `minutes_played: float` (with safe `from_dict` defaults of `0` / `0.0` and optional type checks in `SaveRepository._validate_report_dict`), seeded with all 22 starters at `start_match` and appending substitutes on execution; `MatchEngine` updates per player stats live (`pending_pass` records `passer_id`, player `passes_completed` and assists require `owner.player_id != passer_id`, `pass` and `distribute_short` count consistently, `shots_on_target` reuses `PlayerFsm._shot_on_target()`, `goals_conceded_gk` stays internal and charges the active opposing `role_group == "GK"`, and assist chains clear on opponent ownership, tackle, GK save/parry, `begin_set_piece`, goal, or kickoff reset), accumulates `minutes_played` during all clock advancing phases (`first_half`, `second_half`, `throw_in`, `corner`, `goal_kick`), and computes `rating = snappedf(clampf(..., 1.0, 10.0), 0.1)` starting at `6.0`.
- **AC-6**: `MatchStateData` exposes read only snapshot views of `player_summaries: Array[PlayerMatchSummaryData]` and `pending_subs: Array[SubstitutionCommand]`; the live `Stats` tab displays `TeamMatchStatsData` comparisons plus `subs_used` (from `MatchStateData`) and `corners`, `throw_ins`, `goal_kicks` (counted from emitted `MatchEventData` and reset in `_launch_config()`), while the widened scrolled Full Time overlay displays expanded team stats (including `subs_used` and set piece counts), the per player ratings table (`Home` then `Away`, ordered by slot/entry, columns `Player | Min | G | A | Pass | Sh | Tkl | Sv | Rtg`), and a **Save Report** button (with `var save_root_dir: String = "user://"` for tests, UTC timestamp filled via `Time.get_datetime_string_from_system(true, true)` in `MatchScreen`, and inline error reporting if `match_id` fails `_valid_slug`) wired to `MatchRunner.build_match_report()` (which stores `goal`, `substitution`, `half_time`, and `full_time` in `key_events` and fires `match_report_ready` once at `full_time` from any phase) with duplicate save protection per `match_id`.
- **AC-7**: All new and updated scripts keep strict GDScript typing and layer boundaries (`src/sim/` and `src/data/` carry zero presentation or addon references), preserve deterministic seeded replay (including live tactical changes and queued substitutions applied at identical ticks), and pass `gdlint`, `gdformat --check`, Godot headless boot check, and GUT tests (`tests/test_tactical_changes_stats.gd`) covering validation errors, draft Apply vs Cancel, queued stoppage execution, Away AI fatigue subs, per player stat accumulation, rating bounds, and report persistence.

## Decision

**Chosen option**: Option 2: Dedicated `MatchStatsTracker` and stoppage substitution queue inside `MatchEngine` paired with a paused slide over drawer in `MatchScreen`.

Keep simulation authority inside `src/sim/` by tracking active setups, live lineups, pending substitutions, and per player summaries inside `MatchEngine` via a small `MatchStatsTracker` helper, and render a paused `[Tactics | Subs | Stats]` slide over drawer in `MatchScreen` reusing the existing `TacticsPitchControl` and `ActionButton` components.

**Implementation skills**: `godot-gdscript` (`.agents/skills/godot-gdscript/`) · `godot-ui-control` (`.agents/skills/godot-ui-control/`) · `godot-signals-groups` (`.agents/skills/godot-signals-groups/`)

## Rationale

Reasoning and options: see [rationale.md](rationale.md).

## Feature design

**Data model sketch**:
- `PlayerMatchSummaryData` (`src/data/player_match_summary_data.gd`, extended):
  - Existing: `player_id: String`, `team_id: String`, `rating: float = 6.0`, `goals: int = 0`, `assists: int = 0`, `passes_completed: int = 0`, `shots: int = 0`, `tackles: int = 0`
  - New: `passes_attempted: int = 0`, `shots_on_target: int = 0`, `saves: int = 0`, `minutes_played: float = 0.0` (all defaulted in `from_dict` for backward compatibility)
- `TeamMatchStatsData` (`src/data/team_match_stats_data.gd`, unchanged):
  - Keeps `possession_percent`, `passes`, `passes_completed`, `passes_short`, `passes_long`, `shots`, `shots_on_target`, `goals`, `tackles`, `saves`
- `MatchStateData` (`src/data/match_state_data.gd`, extended):
  - Add `pending_subs: Array[SubstitutionCommand] = []`
  - Add `player_summaries: Array[PlayerMatchSummaryData] = []`
- `MatchReportData` (`src/data/match_report_data.gd`, unchanged):
  - Reuses `home_stats`, `away_stats`, `player_ratings: Array[PlayerMatchSummaryData]`, `key_events: Array[MatchEventData]`
- `MatchTuningData` (`src/data/match_tuning_data.gd` and `data/tuning/match_tuning.json`, extended):
  - Add `ai_sub_minute_ratio: float = 0.67` (bounded `0.0..1.0` in `DataRegistry`)
  - Add `ai_sub_stamina_threshold: float = 40.0` (bounded `0.0..100.0` in `DataRegistry`)
  - Reuse `max_substitutions: int = 5` (per team cap)
- `SubstitutionCommand` (`src/data/substitution_command.gd`, extended validation):
  - Existing fields: `team_id`, `out_player_id`, `in_player_id`
  - Optional parameter `pending_subs: Array[SubstitutionCommand] = []` on `validate(...)` to reject double queueing the same player or exceeding `max_substitutions` when pending subs are counted
- `TacticalChangeCommand` (`src/data/tactical_change_command.gd`, unchanged contract):
  - Validated against the team's live `active_setup` (updated whenever a substitution executes)

**State transitions**:
- Substitution entry lifecycle: `idle` → `validated` → `queued` (in `MatchStateData.pending_subs`) → `executed` (at next stoppage: `throw_in`, `corner`, `goal_kick`, `goal_scored` to `kickoff_ready`, `half_time`, or `resume_from_halftime()` for subs queued during Half Time) → recorded in `substitution_history` with `MatchEventData(event_type = "substitution", team_id = club_id, primary_player_id = in_player_id, secondary_player_id = out_player_id, pitch_pos = out_player.position)`.
- Alternate exits: `queued` → `cancelled` (via `cancel_pending_substitution(...)` before stoppage); `queued` → `dropped` (when entering `full_time` from any phase if never executed).
- Drawer lifecycle: `closed` (running at prior speed) → `open` (auto paused, speed/pause controls locked, working draft cloned from `_config.*_setup`) → `Tactics` tab commits via **Apply** or discards on **Cancel**; `Subs` tab queues/cancels `SubstitutionCommand` immediately; closing restores prior speed (and keeps the Half Time overlay visible if `phase == "half_time"`).

**API surface**:
| Method / Signal | Owner | Key inputs | Key outputs | Key errors / edge cases |
|---|---|---|---|---|
| `apply_tactical_change(command, formation)` | `MatchRunner` → `MatchEngine` | `command: TacticalChangeCommand`, `formation: FormationData = null` | `Array[String]` (empty on success) | Rejects null, empty or invalid `team_id` (`"home"`/`"away"`), wrong `club_id`, invalid sliders `1..5`, missing GK slot `0`, mismatched `formation.id`, or altered active XI / bench |
| `queue_substitution(command)` | `MatchRunner` → `MatchEngine` | `command: SubstitutionCommand` | `Array[String]` (empty on success) | Rejects during `full_time`, when `subs_used + pending >= 5`, duplicate out/in player, player not on pitch, or not unused bench player |
| `cancel_pending_substitution(team_id, out_player_id)` | `MatchRunner` → `MatchEngine` | `team_id: String` (`"home"`/`"away"`), `out_player_id: String` | `bool` (true if removed) | Returns false if already executed or not found |
| `get_active_setup(team_id)` | `MatchRunner` → `MatchEngine` | `team_id: String` (`"home"`/`"away"`) | `TacticalSetupData` (deep clone) | Returns null for unknown team |
| `build_match_report()` | `MatchRunner` → `MatchEngine` | none | `MatchReportData` (`played_at_utc = ""`) | Includes `goal`, `substitution`, `half_time`, and `full_time` in `key_events`, plus ratings for all players with `minutes_played > 0` |
| `match_report_ready(report)` | `MatchRunner` signal | `report: MatchReportData` | emitted once at `full_time` | Fires when transitioning into `full_time` from any phase |

**Value sourcing**:
| Action / UI element | Value produced / displayed | Source |
|---|---|---|
| Live drawer `Tactics` tab draft | Current active XI, slots, custom anchors, 6 team sliders, formation ID | `MatchRunner.get_active_setup("home")` cloned on drawer open |
| Live drawer `Subs` tab eligible lists | On pitch players with live stamina; unused bench players; queued pending subs | `MatchStateData.players` (filtered by `home`), `active_setup.bench_player_ids` minus `substitution_history` and `pending_subs`, `MatchStateData.pending_subs` |
| Live `Stats` tab team metrics | Possession, passes, short/long split, shots, shots on target, goals, tackles, saves | `MatchStateData.home_stats`, `MatchStateData.away_stats` |
| Live `Stats` tab `subs_used` and set pieces | Subs used (`0..5` per team), corners, throw ins, goal kicks | `MatchStateData.subs_used_home` / `subs_used_away`; event counters incremented in `MatchScreen` from emitted `MatchEventData` (reset in `_launch_config()`) |
| Per player rating (`1.0..10.0`) | Base `6.0` + `1.0 * goals` + `0.6 * assists` + `0.25 * shots_on_target` + `0.04 * passes_completed` + `0.15 * tackles` + `0.35 * saves` - `0.30 * goals_conceded_gk`, clamped `1.0..10.0` and `snappedf(..., 0.1)` | `MatchStatsTracker` (`goals_conceded_gk` internal only, charged to active opposing `role_group == "GK"`; `pass` and `distribute_short` counted consistently; `PlayerFsm._shot_on_target()`) |
| `minutes_played` per player | Accumulated `delta_seconds / (half_duration_sec * 2.0) * 90.0` while on pitch in `first_half`, `second_half`, `throw_in`, `corner`, `goal_kick` | `MatchEngine.step_tick()` using `MatchTuningData.half_duration_sec` |
| Assist attribution | Last teammate who completed a pass (`owner.player_id != passer_id`) before a goal (`scorer_id != passer_id`) | `pending_pass` carries `passer_id`; `_last_passer_id` tracked in `MatchStatsTracker` and cleared on opponent ownership, tackle, GK save/parry, `begin_set_piece`, goal, or kickoff reset |
| Away AI fatigue sub choice | Stamina `< ai_sub_stamina_threshold`, elapsed ratio `((half_number - 1) * half_duration_sec + clock_seconds) / (half_duration_sec * 2.0) >= ai_sub_minute_ratio`, unused non GK bench player preferring matching `role_group` (from `natural_position`) | `MatchStateData.players`, `MatchStateData.half_number`, `MatchStateData.clock_seconds`, `MatchTuningData` |
| Saved report timestamp & filename | `played_at_utc` + `user://reports/<match_id>.json` | `Time.get_datetime_string_from_system(true, true)` in `MatchScreen`; `MatchReportData.match_id` validated by `SaveRepository._valid_slug` |

**Key invariants**:
- Each team always has exactly `11` unique active players on the pitch; substitutions swap one out for one in atomically.
- `subs_used + pending_count <= MatchTuningData.max_substitutions` (`5`) holds independently for both `home` and `away`.
- Live tactical edits never alter active players or bench membership; they mutate tactical sliders, formation anchors, roles, duties, and slot instruction flags only.
- When a substitution executes at a stoppage, `active_setup` updates the slot's `player_id` to `in_player_id` and preserves the slot's `position_code`, `role_id`, `duty`, custom anchor, and flags.
- Incoming players enter at the outgoing player's position with `stamina = 100.0` and zeroed kick, tackle, and stagger cooldowns.
- All UI controls bind to read only snapshot clones; cancelling the Tactics drawer never touches `MatchEngine`.
- Duplicate Save Report clicks for the same `match_id` disable or guard the button so the file is not rewritten unnecessarily.

**Security model**:
- Single player offline desktop game with no accounts, network calls, or regulated data. Local report files pass `SaveRepository._valid_slug` path validation and atomic `.tmp` write with `.bak` fallback.

**Critical test scenarios**:
- Happy path: Open match, pause via Tactics drawer, change formation/sliders, press Apply, verify `active_setup` updates; queue a Home sub, advance to a throw in or half time, verify the incoming player replaces the outgoing player with `stamina = 100.0`, `subs_used_home == 1`, and a `substitution` event emits. Verifies **AC-1**, **AC-2**, **AC-3**.
- Failure case: Attempt to queue a 6th substitution (including pending subs), double queue the same outgoing or incoming player, submit a `TacticalChangeCommand` that swaps a starter without a sub, or close the drawer with Cancel; verify all return explicit errors or leave live state untouched. Verifies **AC-1**, **AC-2**.
- Stoppage edge cases: Queue a sub right before `full_time` with no stoppage; verify it drops cleanly without corrupting `subs_used` or `active_lineup`. Verifies **AC-3**.
- Away AI fatigue sub: Run a seeded match past minute 60 with a fatigued Away starter (`stamina < 40.0`); verify Away queues and executes a deterministic fatigue substitution capped at `5`. Verifies **AC-4**.
- Stats & ratings: Complete a seeded match, verify `PlayerMatchSummaryData` records `passes_attempted >= passes_completed`, `shots_on_target <= shots`, GK `saves`, `minutes_played > 0`, and ratings clamped to `1.0..10.0`; verify `build_match_report()` saves and reloads cleanly via `SaveRepository` using an isolated temp `user://` directory. Verifies **AC-5**, **AC-6**.
- Determinism & boundaries: Replay the same seed with identical timed tactical change and sub commands and verify bit identical final state and ratings; verify `src/sim/` and `src/data/` pass boundary checks, `gdlint`, `gdformat --check`, and headless boot. Verifies **AC-7**.

## Build plan

Ordered for **Tracer Bullet** delivery (thin end to end thread first through data, simulation, and match screen, then expanding full editing, AI subs, stats/ratings, and persistence):

1. Extend `PlayerMatchSummaryData`, `MatchStateData`, `MatchTuningData` (`data/tuning/match_tuning.json`, `DataRegistry` validation), and `SubstitutionCommand.validate(...)` for `pending_subs`, `player_summaries`, `passes_attempted`, `shots_on_target`, `saves`, `minutes_played`, and AI fatigue sub thresholds. Satisfies **AC-2**, **AC-4**, **AC-5**, **AC-6**.
2. Implement `MatchEngine` live `_config.*_setup` / `_config.*_formation` updates, `active_lineup`, `substitution_history`, `pending_subs` queue, stoppage execution (`throw_in`, `corner`, `goal_kick`, goal kickoff reset, `half_time`, and `resume_from_halftime()`), in place `state.players` / `_brains` / `PlayerSteer._attr_cache` swaps, `full_time` drop cleanup, and `MatchRunner` public command APIs (`apply_tactical_change`, `queue_substitution`, `cancel_pending_substitution`, `get_active_setup`). Satisfies **AC-2**, **AC-3**.
3. Implement `MatchStatsTracker` inside `src/sim/` wired into `MatchEngine` and `PlayerFsm` (`passer_id` on `pending_pass`, `distribute_short` parity, `owner != passer_id`, `_shot_on_target()`, internal `goals_conceded_gk`, assist chain clears) for live per player stat accumulation, `minutes_played` across all clock advancing phases, deterministic `snappedf(clampf(..., 1.0, 10.0), 0.1)` ratings, `key_events` retention, `MatchRunner.build_match_report()`, once only `match_report_ready` signal from any phase, and Away AI fatigue substitution scheduling using cumulative match elapsed ratio. Satisfies **AC-4**, **AC-5**, **AC-6**.
4. Extract shared `ROLE_CATALOG` / `MUTUALLY_EXCLUSIVE_FLAGS` constants and build the slide over `[Tactics | Subs | Stats]` drawer inside `MatchScreen` (rename back button to `"Squad"`, auto pause/resume with locked speed/pause controls, Half Time quick button, draft Apply/Cancel for `Tactics` reusing `TacticsPitchControl` and `ActionButton` controls, immediate Queue/Cancel for `Subs`), plus widened scrolled Full Time stats, per player ratings table (`Player | Min | G | A | Pass | Sh | Tkl | Sv | Rtg`), `save_root_dir`, UTC timestamp fill, and guarded **Save Report** action via `SaveRepository`. Satisfies **AC-1**, **AC-6**.
5. Add headless GUT test suite `tests/test_tactical_changes_stats.gd` covering command validation, stoppage execution, `full_time` drop cleanup, Away AI fatigue subs, stat/rating accuracy, determinism with live commands, and report save/reload round trips; verify `gdlint`, `gdformat --check`, and Godot headless boot. Satisfies **AC-7**.

## Consequences

**Positive**:
- Managers can react mid match using the exact same tactical controls and pitch widget already built for pre match setup.
- Stoppage based substitutions match real football flow while preserving fixed tick determinism and clean AI state resets.
- Extending `PlayerMatchSummaryData` and reusing `MatchReportData` / `SaveRepository` unlocks persistent post match reports with minimal schema churn.

**Negative / tradeoffs**:
- Queued substitutions can wait several game seconds if the ball stays in play with no stoppage until a set piece, goal, or half time.
- Reusing full tactical editing inside `MatchScreen` makes the drawer dense on narrow `< 900px` viewports, requiring clean scrolling inside each tab.
- Adding per player stat hooks touches `MatchEngine` and `PlayerFsm`, so existing AI regression tests must continue passing without altering gameplay RNG order.

**Neutral**:
- `TeamMatchStatsData` remains untouched so existing reports and UI bindings stay compatible; set piece counters live on the live view only for now.
- Existing `data/tuning/match_tuning.json` gains two new validated fields with backward compatible `from_dict` defaults.

## Follow-up

- [ ] Consider tuning the player rating weights inside `MatchStatsTracker` after a multi seed playtest sweep if attackers or goalkeepers skew too high or low.
- [ ] Consider adding a dedicated Match History viewer screen in a later slice to browse reports saved under `user://reports/`.
