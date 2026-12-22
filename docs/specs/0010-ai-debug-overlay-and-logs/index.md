# 0010. AI Debug Overlay and Diagnostic Logs

**Date**: 2026-12-22
**Status**: Accepted
**Companion docs**: [Rationale](rationale.md)

## Summary

Football Glory will add a toggleable pitch debug overlay and a local diagnostic log recorder so you can inspect autonomous player decisions during a live match and export traces for playtest debugging. When you turn the overlay on with the `D` key, a lightweight read only layer draws player states, vision cones, passing lanes, and team tactical lines while letting you click any player to inspect their utility action scores and memory. Diagnostic logging captures match events, validation errors, and optional AI decision changes into a bounded 2000 entry circular buffer that exports on demand through `SaveRepository` to `user://logs/` as a compact JSONL file (one JSON object per line) with a reproducibility header.

## Requirements

**User stories**:
- As a developer or playtester, I want to press `D` during a match to toggle a pitch debug overlay with independent layer chips (`States`, `Cones`, `Lanes`, `Tactics`) so that I can verify why players and teams move, pass, press, and defend the way they do.
- As a developer or playtester, I want to click any player token on the pitch while the overlay is active to open a compact top left inspector showing their vision cone, utility action scores, stamina, pressure, and ball memory so that I can diagnose surprising decisions without guessing.
- As a developer or playtester, I want match events, validation errors, warnings, and optional AI decision changes recorded in a bounded circular buffer and exported on demand as a JSONL file under `user://logs/` so that I can share and inspect playtest logs offline.

**Acceptance criteria**:
- **AC-1**: `src/data/` defines pure `RefCounted` value models (`AiDebugSnapshotData`, `PlayerAiDebugData`, `TeamTacticsDebugData`, `DiagnosticLogEntryData`, `DiagnosticLogHeaderData`, and `AiDebugTraceData`) with `to_dict()` serialization (every `Vector2` encoded as `{"x": float, "y": float}`, matching `PlayerMatchData.to_dict()`) and zero presentation or addon imports, keeping `src/sim/` and `src/data/` strictly headless.
- **AC-2**: `MatchRunner` exposes `set_debug_capture_enabled(enabled: bool)`, `is_debug_capture_enabled() -> bool`, `get_ai_debug_snapshot() -> AiDebugSnapshotData`, `get_diagnostic_entries() -> Array[DiagnosticLogEntryData]` (returning a copy), `get_diagnostic_dropped_count() -> int`, `get_diagnostic_total_captured() -> int`, and `build_diagnostic_jsonl(exported_utc: String = "") -> String`; `MatchEngine` exposes matching capture flag and `consume_debug_log_entries() -> Array[DiagnosticLogEntryData]` (mirroring `consume_halftime_sub_events()`). When `debug_capture_enabled` is `false` (default), `MatchEngine` and `UtilityAi` allocate zero per player `PlayerAiDebugData` or `AiDebugTraceData` objects, and toggling capture or the overlay on or off produces bit identical `MatchStateData`, `MatchEventData`, and `MatchRng` streams for the same seed.
- **AC-3**: When `debug_capture_enabled` is `true`, `MatchEngine` populates an immutable copied `AiDebugSnapshotData` once per 10 Hz AI tick carrying `ai_tick_index` (counter in `MatchEngine`, reset on `start_match()`), all 22 `PlayerAiDebugData` frames (including staggered players where `brain.stagger_ticks > 0` with empty `utility_scores` and `candidate_passes`), and both `TeamTacticsDebugData` frames (mirrored from `TeamTacticsContext` with duplicated dictionaries). Each `PlayerAiDebugData` records `previous_intent` captured before `PlayerFsm.apply_decision()`, raw `utility_scores`, `hysteresis_bonus`, `commit_locked`, `winning_score`, `candidate_passes`, resolved `facing_dir`, `vision_cone_half_deg`, `vision_range_m`, `awareness_radius_m`, `ball_visible`, `ball_memory_age_sec`, `pressure_score`, `nearest_opponent_dist_m`, `stamina`, and `stagger_ticks`, updating cleanly after substitutions and half time resets.
- **AC-4**: `DiagnosticLogger` (pure in memory `RefCounted` owned by `MatchRunner`, reset on `start_match()`, using a fixed O(1) circular buffer capped at `2000` entries with `seq` starting at `1`) evicts the oldest entry on overflow and increments `dropped_count` plus `total_captured`. Entries separate `category` (`"event"`, `"system"`, `"ai_change"`, `"validation"`) from `level` (`"info"`, `"warning"`, `"error"`). It always records lifecycle and validation entries while a match runs (even when the overlay is closed): `start_match`, `start_match(null)`, `resume_from_halftime` (including flushed halftime sub events), every `MatchEventData` from `step_tick`, validation error arrays from `apply_tactical_change` / `queue_substitution`, and export failures reported back via `record_export_error`. It records `ai_change` entries whenever a player's `intent` or `pass_target_id` changes while `debug_capture_enabled` is `true`. Raw engine `push_error()` calls stay out of scope for capture.
- **AC-5**: `SaveRepository.save_diagnostic_log(match_id: String, jsonl_text: String)` writes `<root_dir>/logs/<match_id>.jsonl` atomically (creating `logs/` on init, reusing `_valid_slug()` and `_atomic_write()`), strictly rejecting empty or unsafe `match_id` values failing `^[a-z0-9][a-z0-9_-]{0,63}$` without rewriting them, and returning `SaveResultData` (`ok: bool`, `saved_path: String`, `errors: Array[String]`). Line 1 of the JSONL is compact `JSON.stringify(header.to_dict())` with no indentation (`schema_version = 1`, `match_id`, `master_seed`, `home_club_id`, `away_club_id`, `kickoff_home_formation_id`, `kickoff_away_formation_id`, `home_formation_id`, `away_formation_id`, `tuning_version` formatted as `"<tuning.id>:v<tuning.schema_version>"`, `exported_utc` left `""` if not passed, `dropped_count`, `total_captured`), followed by one compact JSON line per buffered `DiagnosticLogEntryData` in `seq` order.
- **AC-6**: Pressing `D` (`debug_toggle_overlay` in `UiInputConfig`) toggles the pitch debug overlay during live play, Half Time, and Full Time even when `MatchDrawer` is closed or open, while ignoring `D` whenever `get_viewport().gui_get_focus_owner()` is a `LineEdit` or `TextEdit`. A compact floating debug bar shows independent toggle chips (`States`, `Cones`, `Lanes`, `Tactics`), a `Log AI` pin chip (`_log_ai_pinned: bool`; opening the overlay turns capture on, closing it turns capture off only when `_log_ai_pinned` is `false`), and an `Export Log` button passing `MatchScreen.save_root_dir` and `Time.get_datetime_string_from_system(true, true)` with a status label showing saved path or inline errors; the Full Time overlay also exposes `Export Log` with its own status label. `MatchRunner.start_match()` preserves `debug_capture_enabled` across restarts so `Restart` / `Random` / `Swap Club` keeps an open overlay live.
- **AC-7**: `DebugOverlayView` (`Node2D` above `PitchView`, redraw gated on `ai_tick_index` changes or once per frame) uses `_unhandled_input()` with a public `PitchView.pick_player_id_at(local_pos: Vector2) -> String` helper (calling `set_input_as_handled()` only on a player token hit, clearing selection on empty pitch click). It draws: `States` (short state/intent badge and target line for all 22 players), `Cones` (low alpha vision cone arc and awareness bubble for the selected player, nothing drawn if none selected), `Lanes` (chosen pass line plus candidate pass lines colored by `lane_danger`: `0` green, `1` gold/amber, `>= 2` danger red using `UiTokens`), and `Tactics` (defensive line, dynamic anchor dots, primary presser ring, cover lines, overlap and third man arrows differentiated by Home vs Away kit hue). Clicking a player opens a compact top left corner inspector (clear of the right side `MatchDrawer`) showing player ID/name, `fsm_state`, `intent`, `previous_intent`, `winning_score`, `pass_target_id`, raw utility scores, `hysteresis_bonus` / `commit_locked`, stamina, pressure, `nearest_opponent_dist_m`, ball visibility, `ball_memory_age_sec`, and `stagger_ticks`. If the inspected player is substituted off, the inspector keeps a separate `_subbed_off_notice` string displaying `"Substituted off"` until dismissed or another player is clicked.
- **AC-8**: All new and updated scripts pass `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd` boundary checks, and a new GUT test suite (`tests/test_debug_overlay_and_logs.gd`) covering zero mutation determinism (capture on vs off), snapshot population (including staggered players and GK), substitution handling, circular buffer overflow and dropped count, compact JSONL header and entry format, strict `SaveRepository._valid_slug()` rejection and write error handling, and `DebugOverlayView` / hotkey focus guard / inspector wiring.

## Decision

**Chosen option**: Option 1: Opt in read only snapshot capture inside `MatchEngine` paired with a dedicated `DebugOverlayView`, top left corner inspector, in memory `DiagnosticLogger`, and `SaveRepository` JSONL export.

Capture rich AI debug frames in `MatchEngine` only when explicitly enabled using a nullable `AiDebugTraceData` object, keep `DiagnosticLogger` strictly in memory with an O(1) circular buffer, reuse `SaveRepository` for strict slug validation and atomic JSONL export under `user://logs/`, render all four toggleable visual layers in `DebugOverlayView` (`src/render/`), and drive the floating debug bar, corner inspector, and `Export Log` controls from `MatchScreen`.

**Implementation skills**: `godot-gdscript` (`football-glory`, `.agents/skills/godot-gdscript/`) · `godot-ui-control` (`football-glory`, `.agents/skills/godot-ui-control/`) · `godot-testing` (`football-glory`, `.agents/skills/godot-testing/`)

## Rationale

Reasoning and options: see [rationale.md](rationale.md).

## Feature design

**Data model sketch** (all `RefCounted` classes in `src/data/`, zero presentation imports; every `Vector2` serializes to `{"x": float, "y": float}`):

| Entity | Key fields & types | Relationship & rules |
|---|---|---|
| `AiDebugTraceData` | `utility_scores: Dictionary` (`action -> float`), `hysteresis_bonus: float`, `commit_locked: bool`, `winning_score: float`, `candidate_passes: Array[Dictionary]` (`target_player_id: String`, `target_pos: Vector2`, `score: float`, `lane_danger: int`, `in_cone: bool`, `from_memory: bool`) | Nullable `RefCounted` out object passed to `UtilityAi.choose_action`; `null` when capture is off (zero allocation) |
| `AiDebugSnapshotData` | `tick_index: int`, `ai_tick_index: int`, `clock_seconds: float`, `half_number: int`, `phase: String`, `players: Array[PlayerAiDebugData]`, `teams: Array[TeamTacticsDebugData]` | 1 per captured AI tick when `debug_capture_enabled == true`; frozen during set pieces, cleared on kickoff/half time reset |
| `PlayerAiDebugData` | `player_id: String`, `team_id: String`, `position: Vector2`, `facing_dir: Vector2`, `fsm_state: String`, `intent: String`, `previous_intent: String`, `winning_score: float`, `hysteresis_bonus: float`, `commit_locked: bool`, `utility_scores: Dictionary`, `target_position: Vector2`, `pass_target_id: String`, `candidate_passes: Array[Dictionary]`, `vision_cone_half_deg: float`, `vision_range_m: float`, `awareness_radius_m: float`, `ball_visible: bool`, `ball_memory_age_sec: float`, `pressure_score: float`, `nearest_opponent_dist_m: float`, `stamina: float`, `stagger_ticks: int` | 22 per `AiDebugSnapshotData` (1:N); keyed by `player_id`; staggered players included with empty `utility_scores`/`candidate_passes` |
| `TeamTacticsDebugData` | `team_id: String`, `phase: String`, `ball_zone_progress: float`, `defensive_line_y: float`, `pressing_trigger_active: bool`, `primary_presser_id: String`, `cover_targets: Dictionary` (`player_id -> Vector2`), `overlap_runner_id: String`, `overlap_target: Vector2`, `third_man_runner_id: String`, `third_man_target: Vector2`, `dynamic_anchors: Dictionary` (`player_id -> Vector2`) | 2 per `AiDebugSnapshotData` (1:N); duplicated copy of `TeamTacticsContext` |
| `DiagnosticLogEntryData` | `seq: int` (starts at `1`), `tick_index: int`, `half_number: int`, `clock_seconds: float`, `category: String` (`"event" \| "system" \| "ai_change" \| "validation"`), `level: String` (`"info" \| "warning" \| "error"`), `team_id: String`, `player_id: String`, `message: String`, `payload: Dictionary` | Fixed O(1) circular buffer (`max_entries = 2000`); oldest evicted when full; `dropped_count` incremented |
| `DiagnosticLogHeaderData` | `schema_version: int` (`1`), `match_id: String`, `master_seed: int`, `home_club_id: String`, `away_club_id: String`, `kickoff_home_formation_id: String`, `kickoff_away_formation_id: String`, `home_formation_id: String`, `away_formation_id: String`, `tuning_version: String`, `exported_utc: String`, `dropped_count: int`, `total_captured: int` | Compact JSONL line 1 on export; validated slug under `<root_dir>/logs/` |

**Small implementation calls settled here**:
- `UtilityAi` trace parameter: use nullable `debug_trace: AiDebugTraceData = null` instead of `Dictionary = {}` because GDScript 4 dictionaries are non nullable and default `{}` allocates 220 dicts per second when capture is off.
- Goalkeeper trace shape: `_choose_goalkeeper()` populates `utility_scores` with its evaluated active option (`save`, `distribute_short`, or `distribute_clear`) plus `winning_score`, leaving `hysteresis_bonus = 0.0`, `commit_locked = false`, and `candidate_passes = []` (unless `distribute_short` selects a target, recorded as one candidate entry).
- `Log AI` pin state: store `_log_ai_pinned: bool` separately from `_overlay_visible: bool`. Opening the overlay calls `set_debug_capture_enabled(true)`; closing calls `set_debug_capture_enabled(_log_ai_pinned)`.
- File I/O reuse: keep `DiagnosticLogger` strictly in memory and delegate disk writes to `SaveRepository.save_diagnostic_log()`, reusing `_valid_slug()` and `_atomic_write()` without duplicating I/O in `src/sim/`.

**API surface**:

| Surface | Signature | Key inputs | Key outputs | Access | Key errors |
|---|---|---|---|---|---|
| `MatchRunner` | `set_debug_capture_enabled(enabled: bool) -> void` | `enabled: bool` (req) | preserves flag across `start_match()` | UI / tests | none |
| `MatchRunner` | `is_debug_capture_enabled() -> bool` | none | `bool` | UI / tests | none |
| `MatchRunner` | `get_ai_debug_snapshot() -> AiDebugSnapshotData` | none | latest `AiDebugSnapshotData` or `null` | `MatchScreen` / tests | returns `null` when off |
| `MatchRunner` | `get_diagnostic_entries() -> Array[DiagnosticLogEntryData]` | none | duplicated ordered array | UI / tests | empty array if no match |
| `MatchRunner` | `get_diagnostic_dropped_count() -> int` | none | `int` | UI / tests | `0` if none |
| `MatchRunner` | `get_diagnostic_total_captured() -> int` | none | `int` | UI / tests | `0` if none |
| `MatchRunner` | `build_diagnostic_jsonl(exported_utc: String = "") -> String` | `exported_utc` (opt) | compact JSONL text | `MatchScreen` / tests | returns `""` before `start_match()` |
| `MatchRunner` | `record_export_error(message: String) -> void` | `message: String` | logs `system`/`error` entry | `MatchScreen` / tests | none |
| `MatchEngine` | `set_debug_capture_enabled(enabled: bool) -> void` | `enabled: bool` | sets internal flag | `MatchRunner` | none |
| `MatchEngine` | `get_ai_debug_snapshot() -> AiDebugSnapshotData` | none | latest snapshot or `null` | `MatchRunner` | none |
| `MatchEngine` | `consume_debug_log_entries() -> Array[DiagnosticLogEntryData]` | none | drains pending `ai_change` entries | `MatchRunner` | empty array |
| `SaveRepository` | `save_diagnostic_log(match_id: String, jsonl_text: String) -> SaveResultData` | `match_id`, `jsonl_text` | `SaveResultData` (`ok`, `saved_path`, `errors`) | `MatchScreen` / tests | invalid slug, empty text, mkdir/write error |
| `UtilityAi` | `choose_action(..., team_context: TeamTacticsContext = null, debug_trace: AiDebugTraceData = null)` | optional `AiDebugTraceData` | unchanged decision dict | `MatchEngine` | none |
| `PitchView` | `pick_player_id_at(local_pos: Vector2) -> String` | `local_pos: Vector2` | hit `player_id` or `""` | `DebugOverlayView` | `""` on miss |
| `DebugOverlayView` | `apply_debug_state(snapshot, pitch_view, layers, selected_player_id)` | snapshot, pitch mapper, layer flags, selected ID | draws enabled layers | `MatchScreen` | hides cleanly if `snapshot == null` |

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Build `AiDebugSnapshotData` | `tick_index`, `clock_seconds`, `half_number`, `phase` | `MatchStateData` at end of `_run_ai_tick()` |
| Build `AiDebugSnapshotData` | `ai_tick_index` | `_ai_tick_index` counter in `MatchEngine` (reset on `start_match()`) |
| Build `PlayerAiDebugData` | `player_id`, `team_id`, `position`, `stamina` | `PlayerMatchData` at end of `_run_ai_tick()` |
| Build `PlayerAiDebugData` | `intent`, `target_position`, `pass_target_id`, `fsm_state`, `ball_memory_age_sec`, `stagger_ticks` | `PlayerBrainState` after `apply_decision()` |
| Build `PlayerAiDebugData` | `previous_intent` | Local variable read from `brain.current_intent` before `apply_decision()` |
| Build `PlayerAiDebugData` | `utility_scores`, `hysteresis_bonus`, `commit_locked`, `winning_score`, `candidate_passes` | `AiDebugTraceData` filled inside `UtilityAi.choose_action(...)` |
| Build `PlayerAiDebugData` | `facing_dir`, `vision_cone_half_deg`, `vision_range_m`, `awareness_radius_m` | Exposed directly by `PlayerPerception` onto `PerceptionFrame` (same formula as perception checks) |
| Build `PlayerAiDebugData` | `ball_visible`, `pressure_score`, `nearest_opponent_dist_m` | `PerceptionFrame` built for that AI tick |
| Build `TeamTacticsDebugData` | `defensive_line_y`, `primary_presser_id`, `cover_targets`, `overlap_*`, `third_man_*`, `dynamic_anchors` | Duplicated from `TeamTacticsContext` built in `_run_ai_tick()` |
| Render `DebugOverlayView` | Screen positions and hit testing | `PitchView.meter_to_local(...)` and `PitchView.pick_player_id_at(...)` |
| Build `DiagnosticLogHeaderData` | `schema_version` | Constant `1` |
| Build `DiagnosticLogHeaderData` | `match_id`, `master_seed`, club IDs | `MatchConfigData` |
| Build `DiagnosticLogHeaderData` | `kickoff_home_formation_id`, `kickoff_away_formation_id` | Captured once inside `MatchEngine.start_match()` |
| Build `DiagnosticLogHeaderData` | `home_formation_id`, `away_formation_id` | Live `MatchConfigData.home_formation.id` / `away_formation.id` at export time |
| Build `DiagnosticLogHeaderData` | `tuning_version` | `"%s:v%d" % [config.tuning.id, config.tuning.schema_version]` |
| Build `DiagnosticLogHeaderData` | `exported_utc` | Passed in by `MatchScreen` via `Time.get_datetime_string_from_system(true, true)` (`""` if omitted) |
| Build `DiagnosticLogHeaderData` | `dropped_count`, `total_captured` | `DiagnosticLogger` counters |
| Render inspector panel | Player name / shirt | Lookup in `MatchConfigData` roster by `selected_player_id` |
| Render inspector panel | `"Substituted off"` message | Stored in `_subbed_off_notice` when `selected_player_id` disappears from `snapshot.players` |

**Key invariants**:
- Debug capture and overlay toggling never read or advance `MatchRng`, and never modify `MatchStateData`, `PlayerBrainState`, or `TeamTacticsContext`.
- `src/sim/` and `src/data/` remain strictly free of `Node2D`, `Control`, `CanvasItem`, `DisplayServer`, `AudioServer`, `src/render`, `src/ui`, and `addons/`.
- `DiagnosticLogger` caps memory at `2000` entries using an O(1) circular index and resets completely on `start_match()`.
- Exported log filenames strictly pass `SaveRepository._valid_slug()` (`^[a-z0-9][a-z0-9_-]{0,63}$`) and write atomically inside `<root_dir>/logs/`.

**Security model**:
- Local desktop debugging feature with zero network calls and zero PII.
- Log export enforces `SaveRepository._valid_slug()` so malformed `match_id` values cannot traverse directories outside `<root_dir>/logs/`.

**Critical test scenarios**:
- Happy path: enabling capture at kickoff populates all 22 `PlayerAiDebugData` frames (including staggered players and GK) with utility scores, vision geometry, candidate passes, and both `TeamTacticsDebugData` frames, verifies **AC-1**, **AC-2**, **AC-3**.
- Determinism invariant: two full seeded headless matches (one with debug capture `false`, one with capture `true`) produce bit identical `MatchStateData` and `MatchEventData` at every tick, verifies **AC-2**.
- Circular buffer overflow: recording `2050` entries keeps exactly `2000` newest entries in `seq` order with `dropped_count == 50` and `total_captured == 2050`, verifies **AC-4**.
- Export format and slug safety: `SaveRepository.save_diagnostic_log()` writes compact valid JSONL with line 1 matching `DiagnosticLogHeaderData` (`schema_version == 1`, `tuning_version`) and subsequent lines matching `DiagnosticLogEntryData`; an unsafe `match_id` like `"../bad"` returns `SaveResultData` with `ok == false`, non empty `errors`, and writes nothing, verifies **AC-5**.
- Substitution and lifecycle edge cases: substituting off an inspected player drops the old `player_id` from the next snapshot and triggers `"Substituted off"` in the inspector; restarting a match clears the circular buffer and preserves `debug_capture_enabled`, verifies **AC-3**, **AC-4**, **AC-6**, **AC-7**.
- Hotkey focus guard: `D` toggles the overlay in `first_half`, `half_time`, and `full_time`, and is ignored when a `LineEdit` or `TextEdit` holds focus, verifies **AC-6**.

## Build plan

Ordered for **Tracer Bullet** delivery (thin end to end thread first, then thicken layers, inspector, export, and tests):

1. Add pure `RefCounted` debug and log models (`AiDebugTraceData`, `AiDebugSnapshotData`, `PlayerAiDebugData`, `TeamTacticsDebugData`, `DiagnosticLogEntryData`, `DiagnosticLogHeaderData`) under `src/data/` with `to_dict()` serialization (`Vector2` as `{"x", "y"}`), satisfies **AC-1**
2. Implement in memory `DiagnosticLogger` (fixed O(1) 2000 entry circular buffer, `seq`, `dropped_count`, reset, compact `to_jsonl()`), wire `SaveRepository.save_diagnostic_log()` (creating `logs/`, reusing `_valid_slug()` and `_atomic_write()`), and expose `MatchRunner` debug/log APIs (preserving `debug_capture_enabled` across `start_match()`), satisfies **AC-2**, **AC-4**, **AC-5**
3. Expose resolved vision geometry on `PerceptionFrame`, add nullable `debug_trace: AiDebugTraceData = null` to `UtilityAi.choose_action(...)`, capture `AiDebugSnapshotData` (including staggered players and GK), `_ai_tick_index`, `previous_intent`, and `ai_change` entries via `consume_debug_log_entries()` inside `MatchEngine._run_ai_tick()` strictly when capture is enabled, and wire a minimal `DebugOverlayView` (`States` layer) plus `D` hotkey toggle (with `gui_get_focus_owner()` guard) in `MatchScreen` to complete the thin end to end thread, satisfies **AC-2**, **AC-3**, **AC-4**, **AC-6**, **AC-7**
4. Thicken `DebugOverlayView` with `Cones`, `Lanes` (danger color thresholds), and `Tactics` layers (Home vs Away tint), add `PitchView.pick_player_id_at()` plus `_unhandled_input()` hit testing, and add the floating debug bar (`States`, `Cones`, `Lanes`, `Tactics`, `Log AI` pin chip, `Export Log` + status label), top left corner inspector (with `"Substituted off"` notice), and Full Time `Export Log` button passing `save_root_dir` in `MatchScreen`, satisfies **AC-6**, **AC-7**
5. Add headless GUT suite `tests/test_debug_overlay_and_logs.gd` covering determinism with capture on vs off, snapshot fields (staggered players and GK), circular buffer overflow, compact JSONL export and strict slug rejection, substitution clearing, and hotkey focus guards; run `gdlint`, `gdformat --check`, Godot headless boot check, and full GUT suite, satisfies **AC-8**

## Consequences

**Positive**:
- Zero runtime allocation or slowdown in normal matches when debug capture is off (nullable `AiDebugTraceData` skips tracing completely).
- Single source of truth: utility scores, vision geometry, lane danger, and tactical shapes come directly from real `UtilityAi`, `PlayerPerception`, and `TeamTactics` execution.
- Reusing `SaveRepository` keeps file I/O out of `src/sim/` and guarantees consistent slug safety and atomic writes.

**Negative / tradeoffs**:
- Adding optional `debug_trace` collection touches `UtilityAi.choose_action(...)`, `PerceptionFrame`, and `MatchEngine._run_ai_tick()`, adding minor null checks per AI tick even when disabled.
- Drawing 22 player state labels and tactical overlays adds modest 2D CanvasItem draw cost while the overlay is open (mitigated by gating redraws on `ai_tick_index`).
- Exported JSONL files live locally under `user://logs/` and are not auto pruned, so heavy playtesters will occasionally delete old logs manually.

**Neutral**:
- Existing callers and unit tests for `UtilityAi.choose_action(...)` remain compatible because `debug_trace` defaults to `null`.
- `MatchRunner` records `event`, `system`, and `validation` entries by default so a user who presses `D` only at Full Time can still export the match event log.

## Follow-up

- [ ] Consider adding a small `user://logs/` cleanup action or rotation cap if playtesting generates large numbers of exported files.
- [ ] When headless batch simulation CLI moves out of Deferred, reuse `DiagnosticLogger` and `DiagnosticLogHeaderData` so CLI sweeps emit the same JSONL format.
