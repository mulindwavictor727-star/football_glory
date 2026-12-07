# 0002. Data Model and Tactical Schema

**Date**: 2026-12-06
**Status**: Accepted

## Summary

Football Glory will store clubs, players, formations, tactical presets, and match tuning as versioned JSON files read into strongly typed GDScript data objects (lightweight `RefCounted` classes that carry data without scene overhead). Managers can pick built in formations or drag any slot onto custom grid coordinates, assign any squad player into any slot including goalkeeper, and save custom setups or match reports locally through safe temporary file writes. Defining these schemas and four contrasting sample clubs now gives the match simulation, tactical screens, and future career systems one shared, backward compatible data contract.

## Requirements

**User stories**:
- As a manager, I want built in clubs with contrasting styles, formations, and players so that matches showcase distinct football identities right away.
- As a manager, I want to pick preset formations, customize slot positions on a pitch grid, place any player in any role including goalkeeper, and adjust team and slot instructions so that my tactical choices shape match behavior.
- As a manager, I want my custom tactical setups and completed match reports saved safely on disk so that my work persists cleanly across sessions and future game updates.
- As a simulation engineer, I want strict headless data validation and immutable kickoff snapshots so that simulation runs stay deterministic and UI edits never corrupt a live match.

**Acceptance criteria**:
- **AC-1**: Loading `data/` via `DataRegistry` validates and loads `MatchTuning`, at least three built in `Formation` presets (`4-4-2`, `4-3-3`, `3-5-2`), and four contrasting sample `Club` records (`11` to `25` players each, attributes and personality traits in `1..100`, home and away kit palettes, and valid default `TacticalSetup` links) with zero errors.
- **AC-2**: `TacticalSetup` supports both preset formation slots and optional per slot `custom_anchor` overrides (`0.0..1.0` normalized coordinates), six `1..5` team tactical sliders, per slot `role_id`, `duty`, and instruction flags, and assigns exactly `11` unique starters plus `0..7` disjoint bench players from the club.
- **AC-3**: Any player on a club roster can be assigned to any starting slot (including `GK`, defense, midfield, and attack) regardless of `natural_position` or `secondary_positions`, and `MatchConfigBuilder` resolves away kit clashes automatically when home and away primary kit RGB Euclidean distance falls below `MatchTuning.kit_clash_distance`.
- **AC-4**: `SaveRepository` persists custom `TacticalSetup` files (`is_custom = true` with unique non colliding IDs) under `user://tactics/` and `MatchReport` summaries (scores, `TeamMatchStats`, `PlayerMatchSummary` ratings, and `key_events` without per tick telemetry dumps) under `user://reports/` using temporary file writes and atomic rename with `.bak` fallback.
- **AC-5**: `MatchConfigBuilder` produces a deep copied `MatchConfig` snapshot at kickoff so later edits to UI `TacticalSetup` objects do not mutate active simulation inputs, while `TacticalChangeCommand` and `SubstitutionCommand` validate up to `MatchTuning.max_substitutions` (`5`) live changes cleanly.
- **AC-6**: Every persistent root JSON includes `schema_version` (`int`) and an optional `ext` dictionary for future career fields; `DataRegistry` fails fast with structured errors on invalid built in `data/` JSON, whereas `SaveRepository` skips corrupt or incompatible `user://` files while surfacing structured warnings instead of crashing.
- **AC-7**: All scripts under `src/data/` use strict GDScript typing (`RefCounted` classes only), depend on zero presentation or addon tokens (`Node2D`, `Control`, `CanvasItem`, `DisplayServer`, `AudioServer`, `src/render`, `src/ui`, `addons/`), and pass GUT unit tests headlessly.

## Decision

**Chosen option**: Option 2: Typed `RefCounted` schemas with validated JSON configs and atomic local saves.

Model every domain entity as a strictly typed `RefCounted` class under `src/data/` with explicit `from_dict` and `to_dict` validation, strict fail fast loading for built in `data/` JSON, safe atomic temp file writes for `user://` saves, and deep copied kickoff snapshots handed to `src/sim/`.

## Feature design

**Data model sketch**:

| Entity | Storage | PK / FK | Key Fields and Types | Nullability and Bounds |
|---|---|---|---|---|
| `Club` (`ClubData`) | `data/clubs/<id>.json` | PK `id: String`; FK `default_setup_id: String` | `schema_version: int`, `name: String`, `short_name: String`, `style_tag: String`, `home_kit: KitPaletteData`, `away_kit: KitPaletteData`, `players: Array[PlayerData]`, `ext: Dictionary` | `players` count `11..25`; `id` matches `^[a-z0-9][a-z0-9_-]{0,63}$`; `ext` optional (defaults `{}`) |
| `KitPalette` (`KitPaletteData`) | Embedded in `Club` | None | `primary_hex: String`, `secondary_hex: String`, `number_hex: String` | Valid `#RRGGBB` hex strings; required for both `home_kit` and `away_kit` |
| `Player` (`PlayerData`) | Embedded in `Club.players` | PK `id: String`; derived FK `club_id: String` | `schema_version: int`, `name: String`, `shirt_number: int`, `natural_position: String`, `secondary_positions: Array[String]`, `outfield_attrs: OutfieldAttrsData`, `gk_attrs: GoalkeeperAttrsData`, `personality: PersonalityData`, `ext: Dictionary` | `shirt_number` `1..99` unique within `Club`; positions in `GK, CB, FB, DM, CM, AM, W, ST`; `11` outfield attrs (`passing`, `shooting`, `dribbling`, `ball_control`, `tackling`, `positioning`, `vision`, `pace`, `stamina`, `strength`, `composure`), `3` GK attrs (`reflexes`, `handling`, `distribution`), and `7` personality traits (`creative`, `aggressive`, `cautious`, `team_oriented`, `determined`, `composed`, `tactical_awareness`) each `int` in `1..100` |
| `Formation` (`FormationData`) | `data/formations/<id>.json` | PK `id: String` | `schema_version: int`, `name: String`, `slots: Array[FormationSlotData]` | `slots` count exactly `11`; slot `0` has `position_code == "GK"`; `anchor: Vector2` in `0.0..1.0` (`x` own goal to opponent goal, `y` left to right) |
| `FormationSlot` (`FormationSlotData`) | Embedded in `Formation` | PK `slot_index: int` | `position_code: String`, `anchor: Vector2`, `default_role_id: String`, `allowed_duties: Array[String]` | `slot_index` `0..10`; duties subset of `defend, support, attack` |
| `TacticalSetup` (`TacticalSetupData`) | `data/tactics/` and `user://tactics/` | PK `id: String`; FKs `club_id: String`, `formation_id: String` | `schema_version: int`, `name: String`, `is_custom: bool`, `mentality: int`, `passing_style: int`, `attacking_width: int`, `pressing_intensity: int`, `defensive_line: int`, `compactness: int`, `slots: Array[TacticalSlotData]`, `bench_player_ids: Array[String]`, `ext: Dictionary` | All `6` tactical sliders `int` in `1..5`; `slots` count `11`; `bench_player_ids` count `0..7` |
| `TacticalSlot` (`TacticalSlotData`) | Embedded in `TacticalSetup` | PK `slot_index: int`; FK `player_id: String` | `position_code: String`, `has_custom_anchor: bool`, `custom_anchor: Vector2`, `role_id: String`, `duty: String`, `stay_back: bool`, `get_forward: bool`, `press_more: bool`, `roam: bool` | `slot_index` `0..10`; when `has_custom_anchor == true`, `custom_anchor` clamps to `0.0..1.0` |
| `MatchTuning` (`MatchTuningData`) | `data/tuning/match_tuning.json` | PK `id: String` | `schema_version: int`, `pitch_length_m: float`, `pitch_width_m: float`, `goal_width_m: float`, `half_duration_sec: float`, `max_squad_size: int`, `max_bench_size: int`, `max_substitutions: int`, `kit_clash_distance: float`, `ball_drag: float`, `ball_bounce: float`, `stamina_drain_rate: float`, `sim_tick_hz: int`, `ai_tick_hz: int` | Defaults: `105.0 x 68.0` m, `7.32` m goal, `300.0` s half (`10` min active play), `25` max squad, `7` max bench, `5` max subs, `0.35` RGB clash threshold, `30` Hz sim, `10` Hz AI |
| `MatchConfig` (`MatchConfigData`) | Runtime handoff | PK `match_id: String`; FKs `home_club_id`, `away_club_id`, `tuning_id` | `master_seed: int`, `home_club: ClubData`, `away_club: ClubData`, `home_setup: TacticalSetupData`, `away_setup: TacticalSetupData`, `home_kit_resolved: KitPaletteData`, `away_kit_resolved: KitPaletteData`, `use_away_kit_for_away: bool`, `tuning: MatchTuningData` | Immutable deep copied snapshots built once at kickoff |
| `MatchState` (`MatchStateData`) | Runtime snapshot (`src/sim/`) | PK `match_id: String`; FK `possession_team_id: String` | `tick_index: int`, `phase: String`, `clock_seconds: float`, `home_score: int`, `away_score: int`, `ball: BallSnapshotData`, `players: Array[PlayerMatchData]`, `subs_used_home: int`, `subs_used_away: int`, `home_stats: TeamMatchStatsData`, `away_stats: TeamMatchStatsData` | `players` count `22`; positions and velocities in pitch meters (`0..105`, `0..68`); `possession_team_id` empty string when neutral |
| `MatchEvent` (`MatchEventData`) | Runtime + `MatchReport` | PK `event_id: int`; FKs `team_id`, `primary_player_id`, `secondary_player_id` | `tick_index: int`, `match_minute: int`, `half: int`, `event_type: String`, `pitch_pos: Vector2`, `meta: Dictionary` | `event_type` in `kickoff, pass, shot, goal, save, tackle, restart, substitution, half_time, full_time` |
| `MatchReport` (`MatchReportData`) | `user://reports/<match_id>.json` | PK `match_id: String`; FKs `home_club_id`, `away_club_id` | `schema_version: int`, `played_at_utc: String`, `master_seed: int`, `home_score: int`, `away_score: int`, `home_stats: TeamMatchStatsData`, `away_stats: TeamMatchStatsData`, `player_ratings: Array[PlayerMatchSummaryData]`, `key_events: Array[MatchEventData]`, `ext: Dictionary` | `key_events` keeps `goal`, `shot`, `save`, `substitution`, `half_time`, `full_time`; passes and tackles aggregate into stats |

**State transitions**:
- `MatchState.phase`: `pre_kickoff` -> `first_half` -> `half_time` -> `second_half` -> `full_time` (monotonic forward progression driven by `MatchRunner` clock and half time resume).
- `TacticalSetup` lifecycle: built in preset (`is_custom = false` in `data/tactics/`) -> cloned on edit with generated custom ID (`is_custom = true` in `user://tactics/`) -> overwritten only on custom IDs, never shadowing built in IDs.

**API surface**:

| Entry point | Signature / Method | Key inputs | Key outputs | Auth | Key errors |
|---|---|---|---|---|---|
| `DataRegistry` | `load_all(base_dir := "res://data") -> LoadResultData` | `base_dir: String` | Populated `clubs`, `formations`, `tactics`, `tuning`, `errors: Array[String]` | Local | Missing files, invalid JSON, out of bounds values, broken FK references |
| `DataRegistry` | `get_club(id) / list_clubs() / get_formation(id) / get_tactic(id) / get_tuning()` | `id: String` | Typed `*Data` instance or `null` | Local | Unknown ID returns `null` |
| `SaveRepository` | `init(root_dir := "user://")`, `save_tactic(setup) -> SaveResultData` | `setup: TacticalSetupData` | Saved path, `ok: bool`, `errors: Array[String]` | Local | Invalid ID slug, built in ID overwrite attempt, invalid lineup invariants, file IO error |
| `SaveRepository` | `load_tactics(club_id := "") -> LoadResultData`, `delete_tactic(id) -> bool` | `club_id: String` (opt), `id: String` | `items: Array[TacticalSetupData]`, `warnings: Array[String]` | Local | Corrupt JSON or newer `schema_version` skipped with warning |
| `SaveRepository` | `save_match_report(report) -> SaveResultData`, `list_match_reports() -> LoadResultData` | `report: MatchReportData` | Saved path or `items: Array[MatchReportData]`, `warnings` | Local | Corrupt report skipped with warning; unsafe ID rejected |
| `MatchConfigBuilder` | `build(home_club, home_setup, away_club, away_setup, tuning, seed) -> MatchConfigResultData` | Typed clubs, setups, tuning, `seed: int` | Deep copied `MatchConfigData`, resolved kits, `errors: Array[String]` | Local | Same club/player collisions if invalid, invalid lineup count, bad slot anchor |
| `MatchCommand` | `TacticalChangeCommand` / `SubstitutionCommand` (`validate(state, setup, tuning) -> Array[String]`) | `team_id`, `new_setup` or `(out_player_id, in_player_id)` | Validation error list (empty when valid) | Local | Exceeding `max_substitutions` (`5`), subbing non bench player, re entering subbed off player |

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Load built in data | Validated `ClubData`, `FormationData`, `TacticalSetupData`, `MatchTuningData` | JSON files in `data/clubs/`, `data/formations/`, `data/tactics/`, `data/tuning/` parsed by `DataRegistry` |
| Resolve away kit clash | `use_away_kit_for_away`, `home_kit_resolved`, `away_kit_resolved` | Euclidean RGB distance between `home_club.home_kit.primary_hex` and `away_club.home_kit.primary_hex` compared against `MatchTuning.kit_clash_distance` (`0.35`) |
| Resolve slot target anchor | Normalized `(x, y)` anchor for each of `11` slots | `TacticalSlot.custom_anchor` when `TacticalSlot.has_custom_anchor` is `true`, otherwise `Formation.slots[slot_index].anchor` |
| Evaluate slot assignment and attributes | Slot eligibility and performance attributes | Any player on the club roster is valid in any starting slot regardless of `natural_position` or `secondary_positions`; slot `0` (`GK`) reads `Player.gk_attrs` and outfield slots read `Player.outfield_attrs` |
| Save modified preset | New custom `TacticalSetup.id` and `is_custom = true` | Generated `<club_id>_custom_<unix_ms>_<seq>` ID (or caller slug checked against `^[a-z0-9][a-z0-9_-]{0,63}$` and built in IDs) |
| Save match report | `home_stats`, `away_stats`, `player_ratings`, `key_events` | Aggregated by simulation from match actions; `key_events` filtered to `goal`, `shot`, `save`, `substitution`, `half_time`, `full_time` |
| Future career forward compatibility | `schema_version` and preserved `ext` data | Stored at root of `Club`, `Player`, `TacticalSetup`, `MatchTuning`, and `MatchReport` JSON files |

**Key invariants**:
- Every `Club` has `11` to `25` players with globally unique `player.id` strings and club unique `shirt_number` (`1..99`).
- Every `TacticalSetup` assigns exactly `11` unique starter `player_id` values belonging to `club_id`, and `0` to `7` unique `bench_player_ids` belonging to `club_id` with zero overlap between starters and bench.
- Slot `0` in every `Formation` and `TacticalSetup` represents `GK` (`position_code == "GK"`), and **any** player on the club roster may occupy **any** starting slot (slots `0..10`) regardless of `natural_position` or `secondary_positions`.
- All normalized slot anchors clamp or validate within `[0.0, 1.0]` on both axes; all attributes and personality traits validate within `1..100`; all six tactical sliders validate within `1..5`.
- Persistent entity IDs must match `^[a-z0-9][a-z0-9_-]{0,63}$` before building any file path under `user://`.
- Built in `TacticalSetup` IDs under `data/tactics/` cannot be overwritten inside `user://tactics/`.

**Security model**:
- Single player local offline desktop and mobile application; no authentication, network endpoints, or personal user data are collected.
- All file writes under `user://` sanitize entity IDs against `^[a-z0-9][a-z0-9_-]{0,63}$` to prevent path traversal, and execute through write to `<path>.tmp`, backup `<path>.bak`, and `DirAccess.rename_absolute`.

**Configuration required**:
- No environment variables or secrets are required. All runtime tuning lives in `data/tuning/match_tuning.json`, and user saves default to `user://tactics/` and `user://reports/` (injectable path in `SaveRepository.init(root_dir)` for isolated headless tests).

**Critical test scenarios**:
- Happy path: `DataRegistry.load_all()` loads `MatchTuning`, `3` formations, `4` contrasting sample clubs, and default setups with zero errors, verifies **AC-1** and **AC-2**.
- Any player in any slot + kit clash: assigning a `ST` player to slot `0` (`GK`) and a `GK` player to an outfield `ST` slot both validate cleanly regardless of natural or secondary positions, and `MatchConfigBuilder` flips `use_away_kit_for_away = true` when two clubs share similar primary hex colors, verifies **AC-3**.
- Save and corrupt recovery: `SaveRepository` saves a custom `TacticalSetup` with freeform `custom_anchor` edits and a `MatchReport` via temp file rename, reloads them accurately, and skips a deliberately corrupted JSON file in `user://` with a warning instead of crashing, verifies **AC-4** and **AC-6**.
- Snapshot isolation + live sub command: mutating the original UI `TacticalSetup` after `MatchConfigBuilder.build()` does not alter `MatchConfig`, while a 6th `SubstitutionCommand` fails validation, verifies **AC-5**.
- Boundary and strict schema validation: out of range attribute (`101`), duplicate starter ID, starter/bench overlap, or `schema_version` mismatch is rejected cleanly by validators, and all `src/data/` scripts pass the presentation dependency scan, verifies **AC-2**, **AC-6**, and **AC-7**.

## Build plan

Ordered following **Tracer Bullet** slicing so the core schema, sample clubs, and validation thread run end to end through `src/data/` and GUT tests early, then expand into persistence, runtime snapshots, and commands:

1. [x] Define core typed `RefCounted` value models (`ClubData`, `PlayerData`, `KitPaletteData`, `OutfieldAttrsData`, `GoalkeeperAttrsData`, `PersonalityData`, `FormationData`, `FormationSlotData`, `TacticalSetupData`, `TacticalSlotData`, `MatchTuningData`) with `from_dict`, `to_dict`, `clone`, `schema_version`, and `ext` support, satisfies **AC-1**, **AC-2**, **AC-6**, **AC-7**.
2. [x] Author `data/tuning/match_tuning.json`, three built in `data/formations/*.json` presets (`4-4-2`, `4-3-3`, `3-5-2`), four contrasting sample clubs (`18..22` players each) in `data/clubs/*.json`, and matching default setups in `data/tactics/*.json`, satisfies **AC-1**, **AC-2**, **AC-3**.
3. [x] Implement `DataRegistry` with strict built in validation (attributes `1..100`, sliders `1..5`, normalized `0..1` anchors, `11` starters + `0..7` disjoint bench, any player allowed in any slot regardless of natural or secondary position, cross reference checks) and structured `LoadResultData`, satisfies **AC-1**, **AC-2**, **AC-3**, **AC-6**, **AC-7**.
4. [x] Implement `MatchStateData`, `MatchEventData`, `TeamMatchStatsData`, `PlayerMatchSummaryData`, `MatchReportData`, `MatchConfigData`, `MatchConfigBuilder` (with Euclidean RGB kit clash detection and deep copy isolation), and live `MatchCommand` validators (`TacticalChangeCommand`, `SubstitutionCommand`), satisfies **AC-3**, **AC-5**, **AC-7**.
5. [x] Implement `SaveRepository` for `user://tactics/` and `user://reports/` with ID slug sanitization, built in ID collision protection, atomic temp file + rename writes, `.bak` safety, and graceful corrupt save skipping with warnings, satisfies **AC-4**, **AC-6**, **AC-7**.
6. [x] Add GUT unit and integration tests under `tests/test_data_schema.gd` covering all happy paths, invariants, kit clashes, snapshot isolation, atomic saves, corrupt recovery, and update the `src/sim/` + `src/data/` presentation isolation check, satisfies **AC-1**, **AC-2**, **AC-3**, **AC-4**, **AC-5**, **AC-6**, **AC-7**.

## Implementation

The implementation lives under `src/data/` and uses strictly typed `RefCounted` classes for domain values and JSON conversion. `DataRegistry` loads tuning, formations, clubs, and tactical setups from `data/`, validates their fields and cross references, and returns structured errors through `LoadResultData`. `MatchConfigBuilder` validates both lineups, resolves kit clashes, and clones the clubs, tactical setups, and tuning into one kickoff snapshot.

Built in content lives in `data/tuning/`, `data/formations/`, `data/clubs/`, and `data/tactics/`. The four clubs are Harbor FC, Coastal United, Redwood Athletic, and Iron Vale. They provide 18 to 22 players each and use contrasting tactical setups.

`SaveRepository` stores custom tactical setups under `user://tactics/` and match reports under `user://reports/`. Writes first go to a temporary file, then move the existing file to a backup before renaming the temporary file into place. Loading skips empty, corrupt, or incompatible JSON and returns structured warnings.

The key data flow is:

1. `DataRegistry.load_all()` parses built in JSON into typed objects.
2. `MatchConfigBuilder.build()` validates two clubs and setups, resolves kit colors, and creates an isolated `MatchConfigData`.
3. Custom tactics and match reports pass through `SaveRepository` for safe persistence.
4. `TacticalChangeCommand` checks lineup structure for tactical changes. `SubstitutionCommand` rejects changes when the configured substitution limit is reached.

`tests/test_data_schema.gd` covers model round trips, built in data loading, lineup flexibility, kit clashes, snapshot isolation, substitution limits, atomic persistence, and corrupt save recovery.

## Consequences

**Positive**:
- `src/sim/` and `src/ui/` share one strictly typed, compiler checked contract with zero scene node coupling.
- Placing `MatchTuning` and four contrasting clubs in readable JSON lets designers tune physics and styles without touching GDScript.
- `schema_version` and `ext` slots protect future career features (contracts, morale, fatigue, training) from breaking MVP saves.

**Negative / tradeoffs**:
- Writing `from_dict`, `to_dict`, and `clone` on `RefCounted` classes adds boilerplate whenever a new field is introduced compared to raw `Dictionary` access.
- Embedding players inside each club JSON makes future cross club transfers require moving player sub objects between club records in career mode.
- Skipping `user://` files with mismatched `schema_version` means future breaking schema bumps will require explicit migrator functions when career mode arrives.

**Neutral**:
- `tests/test_scaffold.gd` currently checks a hardcoded list of sim files for presentation isolation; Build Plan task 6 expands that check across both `src/sim/` and `src/data/`.

## Follow-up

- [x] Implement `data model and tactical schema` from the accepted spec.
- [ ] Add `src/data/AGENTS.md` through `/sync` once the data layer conventions are stable.
- [ ] In Feature 5 (`Headless match engine and 2D pitch`), wire `MatchRunner` to consume `MatchConfigData` and emit `MatchStateData` snapshots and `MatchEventData` items.
- [ ] In Feature 9 (`Squad selection and tactics screen`), wire the pitch grid editor to `TacticalSlotData.custom_anchor` and `SaveRepository`.

## Rationale

Reasoning, context, and evaluated options: see [rationale.md](rationale.md).
