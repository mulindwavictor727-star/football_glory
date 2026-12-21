# 0008. Squad Selection and Tactics Screen

**Date**: 2026-12-15
**Status**: In Progress

## Summary

Football Glory will open on a pre match Squad Selection and Tactics screen where you pick your club and opponent, swap starters and bench players, adjust formations and custom slot positions on an interactive pitch, and tune team sliders and player instructions before kickoff. Custom setups save locally through `SaveRepository` so built in presets stay untouched, and your choices pass into `MatchScreen` via a transient session object that preserves your setup when you return after a match.

## Context

The headless match engine, utility AI, team tactics coordination, and set piece restarts already run end to end, and the data layer (`DataRegistry`, `SaveRepository`, `MatchConfigBuilder`) already supports custom formations, slot anchors, tactical sliders, and local persistence. Right now, however, `scenes/main.tscn` boots directly into `MatchScreen` with hardcoded default clubs and no user interface to manage a squad or tactics before kickoff.

Without a pre match management screen, the defining link between managerial decisions and autonomous football cannot be experienced interactively. The screen must follow `docs/design.md` (`UiTokens`, `UiThemeContext`, `ResponsiveShell`, `PlayerTokenView`) so desktop (`1280x720` minimum) and narrow (`< 900px` width) viewports stay crisp, while keeping `src/sim/` completely decoupled from UI code.

## Requirements

**User stories**:
- As a manager, I want to pick my club, choose an opponent club and its tactical setup, and set an optional match seed so that I can test any matchup deterministically.
- As a manager, I want to swap players freely between starting slots and the bench, switch formation presets, and drag outfield slots on a tactics pitch so that my lineup and shape match my plan.
- As a manager, I want to adjust all six team tactical sliders and per slot role, duty, and instruction flags, then save and reload named custom setups locally so that my tactical work persists across matches.

**Acceptance criteria**:
- **AC-1**: `scenes/main.tscn` hosts a thin `Main` coordinator that boots into `SquadTacticsScreen` (defaulting to the first two sorted clubs and positive integer seed), allowing the user to select both Home and Away clubs from `DataRegistry` (including mirror matches where `MatchConfigBuilder.build(...)` disambiguates the away club and player IDs with an `_away` suffix while resolving away kit clash), choose an Away tactical setup (defaulting to `away_club.default_setup_id`), enter an optional positive integer seed (`>= 1`, auto generated when blank, inline error when non numeric), and launch `scenes/match_screen.tscn` via `MatchConfigBuilder.build(home_club, home_setup, away_club, away_setup, tuning, master_seed, home_formation, away_formation)`.
- **AC-2**: `UiThemeContext` switches dynamic screen accents to the selected Home club via `MANAGED_CLUB` scope and updates `ResponsiveShell` and interactive highlights whenever the Home club changes.
- **AC-3**: The manager can swap any two players across the 11 starting slots, bench (`0..7` players), and any extra reserves (for rosters `19..25`) by click selection, switch between built in `FormationData` presets from `DataRegistry.list_formations()` (updating `position_code`, resetting `has_custom_anchor` and `custom_anchor` to formation defaults, clamping `duty` into `allowed_duties`, and keeping slot `player_id` assignments), and drag outfield slots (`1..10`) on a vertical full pitch `TacticsPitchControl` (`u = anchor.y`, `v = 1.0 - anchor.x`, clamped to `0.05..0.95`) while slot `0` (`GK`) remains locked to its formation anchor.
- **AC-4**: All six team tactical sliders (`mentality`, `passing_style`, `attacking_width`, `pressing_intensity`, `defensive_line`, `compactness` in `1..5`, rendered as `ActionButton` step pills) and per slot controls (`role_id` mapped from the 13 built in role slugs per `position_code`, `duty` in `allowed_duties`, and `stay_back`, `get_forward`, `press_more`, `roam` `ActionButton` toggles) update the working `TacticalSetupData` copy, with a conflict guard preventing `stay_back` and `get_forward` from being active together on the same slot.
- **AC-5**: Saving and loading custom setups uses `SaveRepository` (`user://tactics/`): users can save a new named copy (`is_custom = true`, ID prefixed with `<club_id>_` to avoid cross club collisions), overwrite or delete an existing custom setup, and load any built in (`DataRegistry.list_tactics_for_club(club_id)`) or saved setup for the active Home club without mutating built in presets (`is_custom = false`), while surfacing any `SaveRepository` load warnings in a non blocking dismissible banner.
- **AC-6**: Switching the Home club or loading another setup while `home_dirty` is true prompts an inline confirmation (discard or cancel, reverting picker selection on cancel), and a Reset to Preset action restores the active setup to `MatchSessionData.base_home_setup`.
- **AC-7**: The screen uses `ResponsiveShell` (with the desktop left navigation rail hidden when `nav_items` is empty) with a top match bar (Home vs Away, Seed, Kickoff) and a three column desktop workspace (`>= 900px`: Squad, Bench and Reserves list; Vertical Tactics Pitch; Team Sliders and Slot Inspector) that switches to a `[Squad | Pitch | Tactics]` tabbed narrow view (`< 900px`) without clipping or overlapping controls; `MatchScreen` preserves session setups on `Restart` or `Random` and provides a `Back to Tactics` button that restores `MatchSessionData`.
- **AC-8**: All new and updated scripts pass `gdlint`, `gdformat --check`, Godot headless boot check, updated `tests/test_scaffold.gd` coordinator checks, and a headless GUT test suite (`tests/test_squad_tactics_screen.gd`, using an isolated temp `user://` directory) covering lineup swaps, formation resets, slot `0` GK lock, `stay_back` vs `get_forward` guard, mirror match ID disambiguation, custom setup save/load/delete round trips, dirty confirmation state, and `MatchSessionData` handoff.

## Options considered

### Option 1: Single `SquadTacticsScreen` workspace with `ResponsiveShell` and `MatchSessionData`

Build one unified pre match screen inside `ResponsiveShell` containing a top match bar and three coordinated panels (Squad and Bench list, Interactive Tactics Pitch, Team Sliders and Slot Inspector) that collapse into tabs below `900px`. A lightweight `MatchSessionData` (`RefCounted`) holds deep cloned working setups and transfers between `SquadTacticsScreen` and `MatchScreen`.

**Pros**:
- Keeps squad, pitch shape, and tactical sliders visible together on desktop without extra navigation clicks.
- Reuses `DataRegistry`, `SaveRepository`, `MatchConfigBuilder`, `ResponsiveShell`, and `UiThemeContext` directly.

**Cons**:
- Requires careful responsive layout handling so the three desktop panels stack cleanly into tabs below `900px`.

### Option 2: Two step wizard (Club and Squad first, then Tactics)

Split club/squad selection and formation/tactics editing into two sequential screens before kickoff.

**Pros**:
- Less information on screen at one time on smaller viewports.

**Cons**:
- Forces repeated Back and Next clicks when checking how a player swap or formation change affects tactical roles.

## Decision

**Chosen option**: Option 1: Single `SquadTacticsScreen` workspace with `ResponsiveShell` and `MatchSessionData`.

Open the application on `SquadTacticsScreen` inside `ResponsiveShell`, coordinate squad swaps, interactive pitch anchor dragging, six tactical sliders, slot instructions, and `SaveRepository` persistence against a deep cloned `TacticalSetupData` working copy, and pass a transient `MatchSessionData` between `SquadTacticsScreen` and `MatchScreen`.

**Implementation skills**: `godot-gdscript` (`godotengine/godot`, `.agents/skills/godot-gdscript/`) · `godot-ui-control` (`godotengine/godot`, `.agents/skills/godot-ui-control/`) · `godot-nodes-scenes` (`godotengine/godot`, `.agents/skills/godot-nodes-scenes/`) · `godot-testing` (`godotengine/godot`, `.agents/skills/godot-testing/`)

## Rationale

The Tracer Bullet build approach favors getting the complete manager match day loop working end to end without extra menu layers. A single three column desktop workspace keeps player selection, pitch shape, and tactical sliders in one view so managers immediately see how every change affects the XI, while `ResponsiveShell` already handles the `< 900px` breakpoint cleanly. Deep cloning setups into `MatchSessionData` protects `DataRegistry` presets from accidental mutation and makes returning from `MatchScreen` seamless.

## Feature design

**Data model sketch**:
Reuses `ClubData`, `FormationData`, `TacticalSetupData`, `TacticalSlotData`, and `MatchConfigData` from `0002` with zero JSON schema changes. Adds one transient in memory model:

| Entity | Location | Key / Ownership | Key Fields | Notes |
|---|---|---|---|---|
| `MatchSessionData` | `src/ui/match_session_data.gd` | Transient `RefCounted` | `home_club_id: String`, `away_club_id: String`, `home_setup: TacticalSetupData`, `base_home_setup: TacticalSetupData`, `away_setup: TacticalSetupData`, `master_seed: int`, `seed_text: String`, `home_dirty: bool`, `selected_slot_index: int` | Deep clones setups; `base_home_setup` supports Reset to Preset; never persisted; passed between `SquadTacticsScreen` and `MatchScreen` |

**State transitions**:
- **Screen navigation**: `SquadTacticsScreen` (Kickoff pressed, `MatchConfigBuilder.build` valid) -> `MatchScreen` (Back to Tactics pressed on HUD or Full Time overlay) -> `SquadTacticsScreen` (restores `MatchSessionData`).
- **Working setup lifecycle**: `Clean` (loaded from `DataRegistry` preset or `SaveRepository` custom setup) -> `Dirty` (`home_dirty = true` on any player swap, formation change, anchor drag, slider move, or slot instruction edit) -> `Saved` (via Save Copy / Overwrite Custom in `SaveRepository`, resets `home_dirty = false`) or `Reset` (via Reset to Preset, reloads base setup and clears `home_dirty`).
- **Club or setup switch while Dirty**: triggers inline confirmation (`Discard and Switch` vs `Keep Editing`).

**API surface**:

| Class / Scene | Method | Key inputs | Key outputs | Auth | Key errors |
|---|---|---|---|---|---|
| `Main` (`scenes/main.tscn`, `src/ui/main_coordinator.gd`) | `start_match(session, config) -> void` | `MatchSessionData`, `MatchConfigData` | Swaps active view between `SquadTacticsScreen` and `scenes/match_screen.tscn` | Local | Preserves `MatchSessionData` across transitions |
| `DataRegistry` (`src/data/data_registry.gd`) | `list_formations() -> Array[FormationData]`, `list_tactics_for_club(club_id) -> Array[TacticalSetupData]` | `club_id: String` | Deterministically sorted arrays by `id` | Local | Empty array when no tactics match `club_id` |
| `SquadTacticsScreen` (`src/ui/squad_tactics_screen.gd`) | `configure_session(session: MatchSessionData) -> void` | Optional `MatchSessionData` (creates default if `null`) | Populated UI, `launch_match_requested(session, config)` | Local | Invalid seed text or `MatchConfigBuilder` error blocks kickoff inline |
| `TacticsPitchControl` (`src/ui/components/tactics_pitch_control.gd`) | `bind_setup(club: ClubData, setup: TacticalSetupData, formation: FormationData) -> void` | Active club, setup, formation | Vertical full pitch (`u = anchor.y`, `v = 1.0 - anchor.x`), `slot_selected(slot_index)`, `slot_anchor_changed(slot_index, anchor)` | Local | Slot `0` (`GK`) ignores drag and stays locked; outfielders clamp to `0.05..0.95` |
| `MatchScreen` (`src/ui/match_screen.gd`, `scenes/match_screen.tscn`) | `configure_session(session: MatchSessionData, config: MatchConfigData) -> void` | `MatchSessionData`, `MatchConfigData` | Starts match with exact config; `Back to Tactics` emits `return_to_tactics_requested(session)` | Local | Falls back to default `DataRegistry` clubs when launched standalone |

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Populate Home and Away club pickers | Club names, style tags, kits | `DataRegistry.list_clubs()` (sorted by `id`) |
| Populate formation preset picker | Formation names and slot templates | `DataRegistry.list_formations()` (sorted by `id`) |
| Populate Home setup list | Built in presets plus custom saves | `DataRegistry.list_tactics_for_club(club_id)` merged with `SaveRepository.load_tactics(club_id)` |
| Populate Away setup list | Built in presets plus custom saves | `DataRegistry.list_tactics_for_club(away_id)` merged with `SaveRepository.load_tactics(away_id)` |
| Populate `role_id` options per slot | Role display labels | Static position to role map covering all 13 built in slugs (`gk`, `cb`, `ball_playing_cb`, `fb`, `wing_back`, `dm`, `cm`, `box_to_box`, `am`, `winger`, `inside_forward`, `striker`, `target_forward`) |
| Render slot token on pitch | Shirt number, `slot.position_code`, surname, kit colors | `PlayerData` for `slot.player_id`, `slot.position_code`, and `ClubData.home_kit` via `ContrastGuard` (with `stamina_ratio = 1.0`, `show_stamina_ring = false`) |
| Resolve slot pitch coordinates | Normalized `(x, y)` token position | `slot.custom_anchor` when `slot.has_custom_anchor` is `true`, else `FormationData.slots[i].anchor`, mapped vertically (`u = anchor.y`, `v = 1.0 - anchor.x`) |
| Determine kickoff seed | Positive integer `master_seed` (`>= 1`) | Parsed from `seed_text` when valid positive integer; auto generated `(randi() % 2147483646) + 1` when blank; inline error when non numeric or `< 1` |
| Build match configuration | `MatchConfigData` with resolved kits | `MatchConfigBuilder.build(home_club, home_setup, away_club, away_setup, tuning, master_seed, home_formation, away_formation)` |

**Key invariants**:
- Built in `TacticalSetupData` (`is_custom == false`) is never overwritten on disk or mutated inside `DataRegistry`; UI edits always operate on a deep clone.
- `TacticalSlotData` for slot `0` (`GK`) cannot be dragged to a custom anchor on the tactics pitch (`has_custom_anchor` stays `false`).
- `stay_back` and `get_forward` are mutually exclusive on any slot in the UI: toggling one on clears the other on that `TacticalSlotData`.
- Every starting lineup always has 11 unique `player_id` values and `0..7` disjoint `bench_player_ids` before kickoff or save.

**Security model**:
Local single player desktop session with no network calls or authentication. `SaveRepository` enforces safe ID slugs and atomic writes under `user://tactics/`.

**Critical test scenarios**:
- Happy path: select Home and Away clubs, swap a starter with a bench player, change formation, drag an outfield slot anchor, adjust a slider, save as a custom setup, launch `MatchScreen` with matching `MatchConfigData`, and return with `MatchSessionData` intact, verifies **AC-1**, **AC-2**, **AC-3**, **AC-4**, **AC-5**, **AC-7**.
- Mirror match: select the same club for Home and Away and launch `MatchScreen`, confirming `away_kit_resolved` switches to the away kit, verifies **AC-1**.
- Slot 0 GK lock and conflict guard: attempt to drag slot `0` on `TacticsPitchControl` (anchor unchanged) and toggle `stay_back` then `get_forward` (mutually exclusive), verifies **AC-3**, **AC-4**.
- Unsaved edits guard and corrupt save warning: edit a slider to set `home_dirty = true`, trigger club switch to verify confirmation prompt, and load a directory with a corrupt JSON file to verify `SaveRepository` warning surfaces without crash, verifies **AC-5**, **AC-6**, **AC-8**.

## Build plan

1. Add sorted `list_formations()` and `list_tactics_for_club(club_id)` to `DataRegistry`, add mirror match `_away` ID disambiguation inside `MatchConfigBuilder.build(...)`, fix `coastal_united_352.json` slot `0` duty (`"defend"`), and add `MatchSessionData` plus `Main` coordinator in `scenes/main.tscn` and `scenes/match_screen.tscn` (with `Back to Tactics` and session config preservation on `MatchScreen`), satisfies **AC-1**, **AC-2**, **AC-7**.
2. Implement the Squad, Bench, and Reserves swap list, formation preset switcher (updating `position_code`, resetting custom anchors, clamping `duty`), and vertical `TacticsPitchControl` with `PlayerTokenView` style rendering, click selection, and outfield slot (`1..10`) anchor dragging (`0.05..0.95` clamp, slot `0` `GK` locked), satisfies **AC-3**, **AC-7**.
3. Implement `UiTheme` styles for `OptionButton`, `PopupMenu`, and `LineEdit`, the six team tactical `ActionButton` step pills (`1..5`), and the per slot inspector (`role_id` catalog, `duty`, and `stay_back`, `get_forward`, `press_more`, `roam` toggles with mutual exclusion between `stay_back` and `get_forward`), satisfies **AC-4**.
4. Wire `SaveRepository` save copy (prefixed `<club_id>_`), overwrite, delete, and load flows (surfacing warnings in a non blocking banner and protecting built in presets), dirty confirmation on club/setup switch, Reset to Preset using `base_home_setup`, and `ResponsiveShell` rail hiding plus `[Squad | Pitch | Tactics]` narrow tabs below `900px`, satisfies **AC-5**, **AC-6**, **AC-7**.
5. Update `tests/test_scaffold.gd` for the new `Main` coordinator, add `tests/test_squad_tactics_screen.gd` (with isolated temp `user://`), and run `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd`, and the full GUT suite, satisfies **AC-8**.

## Consequences

**Positive**:
- Completes the pre match manager loop on top of the existing `0002` data model and `0003` design system without schema migrations.
- Makes mirror match tactical experiments and deterministic seed reproduction fast from the UI.

**Negative / tradeoffs**:
- Changing `scenes/main.tscn` boot entry from `MatchScreen` to `SquadTacticsScreen` means automated or manual checks expecting immediate kickoff on boot must click Kickoff or run `MatchScreen` directly.
- Maintaining both three column desktop layout and `< 900px` tabbed layout adds UI wiring complexity.

**Neutral**:
- `MatchScreen` keeps a standalone fallback in `_ready()` so running `MatchScreen` directly in tests continues to work.

## Follow-up

- [ ] After this feature ships, `0010` (Tactical changes and match stats) will reuse the `TacticalSlotData` and slider UI patterns for live in match adjustments.
