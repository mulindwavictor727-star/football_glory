# Scope: Football Glory

A 2D top down football management simulation where you manage the squad and tactics while autonomous footballers play the match. This first free desktop release proves the full match day loop, with scalable layouts ready for future mobile builds and commercial systems deferred.

**Build approach:** Tracer Bullet (vertical slices built end to end through simulation, data, and pitch view, each stage working cleanly).
**Workflow:** GA (after `/develop`, run `/check verify`, `/test`, a fresh model `/check review`, then `/document`). The project default level of rigor. `/architect` is the recommended first stop for a feature with a real decision, but skippable when you already know the build. Any feature can carry its own tag (e.g. `· Beta`) to do more or less.

_These are recommendations to keep your build orderly, not requirements. Skip anything that does not fit: if you already know how to build a feature, use `/develop` and skip `/architect`. You decide when a feature is `done`._

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Stack and architecture | Foundation | done |
| 2 | Coding standards and tooling | Foundation | done |
| 3 | Data model and tactical schema | Foundation | done |
| 4 | Design system and UI foundation | Foundation | done |
| 5 | Headless match engine and 2D pitch | Slice 1 | done |
| 6 | Player perception and Utility AI | Slice 1 | done |
| 7 | Team tactics and collective coordination | Slice 2 | done |
| 8 | Essential set piece restarts | Slice 2 | done |
| 9 | Squad selection and tactics screen | Slice 3 | done |
| 10 | Tactical changes and match stats | Slice 3 | done |
| 11 | AI debug overlay and diagnostic logs | Slice 4 | done |
| 12 | Match audio and highlight replays | Slice 4 | done |
| 13 | Multi language localization | Slice 4 | done |

## Foundations

### 1. Stack and architecture · done
Formalize the language choice inside the existing `project.godot` setup, define the boundary between headless simulation and rendering, choose deterministic randomness and testing tools, and scaffold the runnable folder layout.
**Done when:** the stack spec is recorded in `AGENTS.md`, and an empty decoupled scaffold boots locally and runs a headless test check.
spec [0001](../specs/0001-stack-and-architecture/index.md) · code in `src/`, `scenes/`, `tests/`
- [x] Decide the stack (spec): `/architect stack and architecture`
- [x] Scaffold from the decision: `/develop stack and architecture`
- [x] Verify it: `/check verify stack and architecture`
- [x] Test it: `/test stack and architecture`
- [x] Review it (fresh model): `/check review stack and architecture`
- [x] Document it: `/document stack and architecture`

### 2. Coding standards and tooling · done
Capture coding conventions, headless verification commands, linting, formatting, and pre commit checks in `AGENTS.md` from the scaffolded project, then install the chosen tooling.
**Done when:** root `AGENTS.md` reflects the real stack, and lint, format, and automated checks run clean.
- [x] Capture conventions and tooling choices: `/audit`

### 3. Data model and tactical schema · done
Define the core domain entities (clubs, player attributes, personality traits, formation slots, tactical settings, match state, event logs, and local save format) plus built in sample clubs with contrasting playing styles.
**Done when:** entities, config schemas, and local save structures support match simulation, lineup management, and future career growth without breaking changes.
spec [0002](../specs/0002-data-model-and-tactical-schema/index.md) · code in `src/data/`, `data/`, `tests/test_data_schema.gd`
- [x] Design it (spec): `/architect data model and tactical schema`
- [x] Build it: `/develop data model and tactical schema`
  - [x] Core `RefCounted` domain value models and serialization (`AC-1`, `AC-2`, `AC-6`, `AC-7`)
  - [x] Built in `data/` JSON configs and four contrasting sample clubs (`AC-1`, `AC-2`, `AC-3`)
  - [x] `DataRegistry` strict validation, `MatchConfigBuilder` snapshots, and live `MatchCommand` checks (`AC-1`, `AC-2`, `AC-3`, `AC-5`, `AC-6`, `AC-7`)
  - [x] Atomic `SaveRepository` persistence in `user://` and headless GUT test suite (`AC-4`, `AC-6`, `AC-7`)
- [x] Verify it: `/check verify data model and tactical schema`
- [x] Test it: `/test data model and tactical schema`
- [x] Review it (fresh model): `/check review data model and tactical schema`
- [x] Document it: `/document data model and tactical schema`

### 4. Design system and UI foundation · done
Establish the visual language, scalable UI layout primitives, keyboard shortcuts, distinct kit contrast, and readable player role indicators (drawing from existing `Assets/`) so desktop screens stay crisp and adapt cleanly to mobile later.
**Done when:** `design.md` defines typography, color contrast, spacing, and shared components, and base panels scale cleanly across desktop and narrower viewports.
spec [0003](../specs/0003-design-system-and-ui-foundation/index.md)
- [x] Design it (spec): `/architect design system and UI foundation`
- [x] Build it: `/develop design system and UI foundation`
  - [x] Typed `UiTokens`, `ContrastGuard`, `UiThemeContext` dynamic club theming, `UiTheme` font fallback, and `UiInputConfig` shortcuts (`AC-2`, `AC-3`, `AC-6`, `AC-8`)
  - [x] Shared `Control` primitives and `ResponsiveShell` desktop and narrow layout (`AC-4`, `AC-8`)
  - [x] `PlayerTokenView` role token and `docs/design.md` visual guide (`AC-1`, `AC-5`)
  - [x] `DesignGallery` preview scene and headless GUT UI foundation tests (`AC-1` through `AC-8`)
  Code in `src/ui/`, `src/render/`, `scenes/design_gallery.tscn`, `docs/design.md`, and `tests/test_ui_foundation.gd`
- [x] Verify it: `/check verify design system and UI foundation`
- [x] Test it: `/test design system and UI foundation`
- [x] Review it (fresh model): `/check review design system and UI foundation`
- [x] Document it: `/document design system and UI foundation`

## Slice 1: Core autonomous match thread

### 5. Headless match engine and 2D pitch · done
Build the thinnest working end to end thread: a deterministic, fixed timestep 11v11 simulation (ball physics, possession, goalkeepers, goals, kickoff, match clock, half time, full time, and speed controls) decoupled from a live 2D pitch view and scoreboard.
**Done when:** two sample teams run a complete 11v11 match headless and rendered from kickoff through full time with deterministic seeded replayability, working speed controls, and accurate clock and score display.
spec [0004](../specs/0004-headless-match-engine-and-2d-pitch/index.md)
- [x] Design it (spec): `/architect headless match engine and 2D pitch`
- [x] Build it: `/develop headless match engine and 2D pitch`
  - [x] Extend `BallSnapshotData` and `PlayerMatchData` snapshots for decoupled rendering (`AC-5`)
  - [x] Implement `MatchFlow`, `BallPhysics`, `GoalkeeperLogic`, `PlayerSteer`, and `MatchRunner` orchestration (`AC-1`, `AC-2`, `AC-3`, `AC-4`)
  - [x] Build procedural vertical `PitchView`, `BallView`, and 22 pooled `PlayerTokenView` nodes (`AC-6`)
  - [x] Build full viewport `MatchScreen` HUD, speed controls, half/full time overlays, and `tests/test_match_engine.gd` (`AC-7`, `AC-8`)
- [x] Verify it: `/check verify headless match engine and 2D pitch`
- [x] Test it: `/test headless match engine and 2D pitch`
- [x] Review it (fresh model): `/check review headless match engine and 2D pitch`
- [x] Document it: `/document headless match engine and 2D pitch`

### 6. Player perception and Utility AI · done
Give every footballer limited environmental perception, Utility AI action scoring, and an execution state machine (moving, passing, shooting, dribbling, tackling, recovering shape) shaped by individual attributes and personality.
**Done when:** 22 autonomous players make readable decisions without scripted plays, attributes measurably change execution quality and choices, and seeded headless runs show balanced match flow.
spec [0005](../specs/0005-player-perception-and-utility-ai/index.md) · code in `src/sim/`, `src/data/`, `data/tuning/match_tuning.json`, `tests/test_player_ai.gd`
- [x] Design it (spec): `/architect player perception and utility AI`
- [x] Build it: `/develop player perception and utility AI`
  - [x] Extend `MatchTuningData`, `data/tuning/match_tuning.json`, and `PlayerMatchData` snapshot fields (`AC-6`)
  - [x] Implement `PlayerBrainState`, `PerceptionFrame`, and `PlayerPerception` vision cone and memory decay (`AC-1`)
  - [x] Implement `UtilityAi` and `PlayerFsm` with primary presser cap, hysteresis, and `MatchEngine` wiring (`AC-2`, `AC-3`, `AC-4`)
  - [x] Implement `DuelResolver`, stamina drain and recovery, and goalkeeper saves and distribution (`AC-4`, `AC-5`)
  - [x] Tune `match_tuning.json` for balanced seeded matches and add `tests/test_player_ai.gd` (`AC-7`, `AC-8`)
- [x] Verify it: `/check verify player perception and utility AI`
- [x] Test it: `/test player perception and utility AI`
- [x] Review it (fresh model): `/check review player perception and utility AI`
- [x] Document it: `/document player perception and utility AI`

## Slice 2: Tactics, coordination, and restarts

### 7. Team tactics and collective coordination · done
Connect formation anchors, tactical levers (mentality, passing style, width, pressing intensity, defensive line, compactness, and player instructions) to collective behaviors like pressing triggers, cover, support runs, and overlaps.
**Done when:** switching tactical setups produces visible shifts on the pitch and measurable differences in possession, shape, and shots across seeded headless matches.
spec [0006](../specs/0006-team-tactics-and-collective-coordination/index.md) · code in `src/sim/`, `src/data/`, `data/tactics/`, `data/tuning/match_tuning.json`, `tests/test_team_tactics.gd`
- [x] Design it (spec): `/architect team tactics and collective coordination`
- [x] Build it: `/develop team tactics and collective coordination`
  - [x] Extend `MatchTuningData`, `DataRegistry` validation, and `match_tuning.json` with tactical coordination fields (`AC-5`)
  - [x] Implement `TeamTacticsContext` and `TeamTactics` dynamic anchor shifting and wire into `MatchEngine` and `UtilityAi` (`AC-1`, `AC-3`, `AC-4`)
  - [x] Implement pressing triggers, lane cover, stamina press dampening, overlaps, third man runs, and `tactical_awareness` scaling (`AC-2`, `AC-3`, `AC-4`)
  - [x] Tune `data/tactics/*.json` presets, add `tests/test_team_tactics.gd`, and verify lint, format, boot, and GUT sweeps (`AC-5`, `AC-6`, `AC-7`)
- [x] Verify it: `/check verify team tactics and collective coordination`
- [x] Test it: `/test team tactics and collective coordination`
- [x] Review it (fresh model): `/check review team tactics and collective coordination`
- [x] Document it: `/document team tactics and collective coordination`

### 8. Essential set piece restarts · done
Add ball out of play detection and smooth autonomous restarts for throw ins, corners, and goal kicks so matches flow naturally from touchline and goal line exits.
**Done when:** out of bounds events trigger the right restart type, players take realistic set piece positions, and play resumes reliably without deadlocks.
spec [0007](../specs/0007-essential-set-piece-restarts.md) · code in `src/sim/set_piece_logic.gd`, `src/data/set_piece_state_data.gd`, `src/data/match_state_data.gd`, `src/data/match_tuning_data.gd`, `src/sim/ball_physics.gd`, `src/sim/match_flow.gd`, `src/sim/match_engine.gd`, `src/sim/player_steer.gd`, `src/sim/team_tactics.gd`, `src/sim/player_perception.gd`, `src/sim/utility_ai.gd`, `src/ui/match_screen.gd`, `data/tuning/match_tuning.json`
- [x] Design it (spec): `/architect essential set piece restarts`
- [x] Build it: `/develop essential set piece restarts`
  - [x] Add `SetPieceStateData`, `MatchStateData.half_number`, and `MatchTuningData` set piece fields (`AC-2`, `AC-5`, `AC-6`)
  - [x] Replace `BallPhysics` boundary bounce with exit classification and `MatchFlow` set piece transitions (`AC-1`, `AC-2`, `AC-4`)
  - [x] Implement `SetPieceLogic` shapes, taker selection, target execution, and timeout safeguard in `MatchEngine` (`AC-3`, `AC-4`, `AC-6`)
  - [x] Update `MatchScreen` phase labels, verify lint, format, and boot (`AC-6`) · tests deferred to `/test`
- [x] Verify it: `/check verify essential set piece restarts`
- [x] Test it: `/test essential set piece restarts`
- [x] Review it (fresh model): `/check review essential set piece restarts`
- [x] Document it: `/document essential set piece restarts`

## Slice 3: Manager match day loop

### 9. Squad selection and tactics screen · done
Provide the pre match management screen to pick a built in club, assign the starting XI and substitutes, configure formations, roles, and tactical sliders, and save or load custom setups locally before kickoff.
**Done when:** you can choose a club, modify starters, formation, and tactics, save and reload that setup locally, and launch a match using those exact choices.
spec [0008](../specs/0008-squad-selection-tactics-screen/index.md) · code in `src/ui/`, `src/data/`, `scenes/`, `data/tactics/`, `tests/test_squad_tactics_screen.gd`, `tests/test_scaffold.gd`
- [x] Design it (spec): `/architect squad selection and tactics screen`
- [x] Build it: `/develop squad selection and tactics screen`
  - [x] `DataRegistry` helpers, mirror match `_away` ID disambiguation, `MatchSessionData`, and `Main` coordinator (`AC-1`, `AC-2`, `AC-7`)
  - [x] Squad, bench, and reserves swaps, formation preset switcher, and vertical `TacticsPitchControl` (`AC-3`, `AC-7`)
  - [x] `UiTheme` widget styles, six tactical `ActionButton` step pills, and per slot inspector with conflict guard (`AC-4`)
  - [x] `SaveRepository` custom setup save/load/delete, dirty confirmation, Reset to Preset, and narrow `< 900px` tabs (`AC-5`, `AC-6`, `AC-7`)
  - [x] Update `tests/test_scaffold.gd`, add `tests/test_squad_tactics_screen.gd`, and verify lint, format, boot, and GUT (`AC-8`)
- [x] Verify it: `/check verify squad selection and tactics screen`
- [x] Test it: `/test squad selection and tactics screen`
- [x] Review it (fresh model): `/check review squad selection and tactics screen`
- [x] Document it: `/document squad selection and tactics screen`

### 10. Tactical changes and match stats · done
Support tactical adjustments and substitutions during a match and at half time, alongside live and full time match statistics and player performance ratings.
**Done when:** substitutions and tactical changes take effect cleanly in the live simulation, and full time displays accurate team stats and per player ratings.
spec [0009](../specs/0009-tactical-changes-match-stats/index.md) · code in `src/data/`, `data/tuning/match_tuning.json`, `src/sim/`, `src/ui/`, `tests/test_tactical_changes_stats.gd`
- [x] Design it (spec): `/architect tactical changes and match stats`
- [x] Build it: `/develop tactical changes and match stats`
  - [x] Extend `PlayerMatchSummaryData`, `MatchStateData`, `MatchTuningData`, and `SubstitutionCommand` (`AC-2`, `AC-4`, `AC-5`, `AC-6`)
  - [x] Live `active_setup`, stoppage substitution queue, `full_time` drop cleanup, and `MatchRunner` command APIs (`AC-2`, `AC-3`)
  - [x] `MatchStatsTracker` live stats, ratings, `MatchReportData` signal, and Away AI fatigue substitutions (`AC-4`, `AC-5`, `AC-6`)
  - [x] Slide over `[Tactics | Subs | Stats]` drawer in `MatchScreen`, Full Time ratings table, and guarded **Save Report** (`AC-1`, `AC-6`)
  - [x] GUT test suite (`tests/test_tactical_changes_stats.gd`), lint, format, and headless boot verification (`AC-7`)
- [x] Verify it: `/check verify tactical changes and match stats`
- [x] Test it: `/test tactical changes and match stats`
- [x] Review it (fresh model): `/check review tactical changes and match stats`
- [x] Document it: `/document tactical changes and match stats`

## Slice 4: Inspection, presentation, and localization

### 11. AI debug overlay and diagnostic logs · done · Beta
Add a toggleable pitch overlay showing player states, perception targets, and passing lanes, plus local match event and diagnostic log export for playtest debugging.
**Done when:** toggling the overlay displays live AI reasoning without slowing the match, and local diagnostic logs capture match events and errors cleanly.
spec [0010](../specs/0010-ai-debug-overlay-and-logs/index.md) · code in `src/data/`, `src/sim/diagnostic_logger.gd`, `src/sim/match_runner.gd`, `src/sim/match_engine.gd`, `src/sim/utility_ai.gd`, `src/sim/player_perception.gd`, `src/sim/perception_frame.gd`, `src/render/debug_overlay_view.gd`, `src/render/pitch_view.gd`, `src/ui/components/debug_overlay_panel.gd`, `src/ui/match_screen.gd`, `tests/test_debug_overlay_and_logs.gd`
- [x] Design it (spec): `/architect AI debug overlay and diagnostic logs`
- [x] Build it: `/develop AI debug overlay and diagnostic logs`
  - [x] Pure `RefCounted` debug and log models under `src/data/` (`AC-1`)
  - [x] In memory `DiagnosticLogger`, `SaveRepository.save_diagnostic_log()`, and `MatchRunner` debug APIs (`AC-2`, `AC-4`, `AC-5`)
  - [x] Opt in `MatchEngine` / `UtilityAi` / `PlayerPerception` capture plus minimal `DebugOverlayView` (`States`) and `D` hotkey toggle (`AC-2`, `AC-3`, `AC-4`, `AC-6`, `AC-7`)
  - [x] `Cones`, `Lanes`, and `Tactics` layers, token hit testing, floating debug bar, top left inspector, and Full Time `Export Log` (`AC-6`, `AC-7`)
  - [x] Headless GUT test suite `tests/test_debug_overlay_and_logs.gd`, lint, format, and boot checks (`AC-8`)
- [x] Verify it: `/check verify AI debug overlay and diagnostic logs`
- [x] Test it: `/test AI debug overlay and diagnostic logs`

### 12. Match audio and highlight replays · done
Wire match events to referee whistle, ball kick, and crowd atmosphere audio from `Assets/sounds/`, and capture recent match states so users can play back key highlights and goals.
**Done when:** audio cues fire cleanly in sync with match speed and events, and goal or key moment highlights replay accurately from recorded simulation snapshots.
spec [0011](../specs/0011-match-audio-and-highlight-replays/index.md) · code in `src/data/audio_settings_data.gd`, `src/data/highlight_player_frame_data.gd`, `src/data/highlight_frame_data.gd`, `src/data/highlight_clip_data.gd`, `src/data/save_repository.gd`, `src/render/match_audio_controller.gd`, `src/render/highlight_recorder.gd`, `src/ui/match_screen.gd`, `tests/test_audio_and_highlights.gd`
- [x] Design it (spec): `/architect match audio and highlight replays`
- [x] Build it: `/develop match audio and highlight replays`
  - [x] Pure `AudioSettingsData`, `HighlightPlayerFrameData`, `HighlightFrameData`, and `HighlightClipData` models plus `SaveRepository` atomic settings persistence (`AC-1`, `AC-2`)
  - [x] Presentation side `MatchAudioController` using `Assets/sounds/` with kick cooldown, pause/speed gating, and replay mix (`AC-3`, `AC-4`, `AC-5`)
  - [x] In memory `HighlightRecorder` 8s pre roll / 2s post roll ring buffer with 20 clip cap and goal/half/full time flush (`AC-6`)
  - [x] `MatchScreen` Mute/Volume HUD, `Highlights` picker, automatic goal replay, transport bar, and `tests/test_audio_and_highlights.gd` (`AC-7`, `AC-8`, `AC-9`)
- [x] Verify it: `/check verify match audio and highlight replays`
- [x] Test it: `/test match audio and highlight replays`
- [x] Review it (fresh model): `/check review match audio and highlight replays`
- [x] Document it: `/document match audio and highlight replays`

### 13. Multi language localization · done
Extract UI copy, tactical terms, and match commentary labels into a localization table with runtime language switching across management screens and match HUD.
**Done when:** all user facing strings resolve through translation keys, switching locales updates active screens cleanly, and layout scaling handles longer strings without clipping.
spec [0012](../specs/0012-multi-language-localization/index.md) · code in `src/data/locale_settings_data.gd`, `src/data/save_repository.gd`, `src/ui/locale_manager.gd`, `src/ui/main_coordinator.gd`, `src/ui/components/squad_tactics_view.gd`, `src/ui/squad_tactics_screen.gd`, `src/ui/components/match_drawer.gd`, `src/ui/match_screen.gd`, `src/ui/design_gallery.gd`, `data/locales/translations.csv`, `tests/test_localization.gd`
- [x] Design it (spec): `/architect multi language localization`
- [x] Build it: `/develop multi language localization`
  - [x] `LocaleSettingsData`, `SaveRepository` locale persistence, and static `LocaleManager` with OS detection and fallback (`AC-1`, `AC-2`, `AC-5`)
  - [x] UTF 8 `translations.csv`, Godot `--import` `.translation` files, and `project.godot` registration (`AC-3`, `AC-5`)
  - [x] `MainCoordinator` bootstrap, `English` / `Español` switchers on `SquadTacticsView` and `MatchScreen`, and live `retranslate()` extraction of manager UI chrome (`AC-3`, `AC-4`, `AC-5`)
  - [x] Spanish layout wrapping and `44px` narrow touch heights plus `tests/test_localization.gd` parity and boundary suite (`AC-6`, `AC-7`)
- [x] Verify it: `/check verify multi language localization`
- [x] Test it: `/test multi language localization`
- [x] Review it (fresh model): `/check review multi language localization`
- [x] Document it: `/document multi language localization`

## Deferred
Out of scope for the current build pass, kept so the plan stays honest.
- **Headless batch simulator CLI**: command line sweep runner for large scale AI balancing and aggregate reporting · needs a decision
- **Fouls, cards, and offside rules**: referee foul detection, free kicks, yellow and red cards, offside calls, and penalty kicks · needs a decision
- **Training and player development**: training programmes, fitness, fatigue, morale, tactical familiarity, and team chemistry progression · needs a decision
- **Club career, transfers, and competitions**: leagues, knockout cups, transfers, scouting, contracts, club finances, board goals, and rival AI managers · needs a decision
- **Custom club and squad editor**: create and edit custom clubs, kits, and player rosters across multiple save slots · needs a decision
- **Monetization and store release**: ads, paid release packaging, store integration, and commercial compliance flows · needs a decision

## Legend

**The decision box.** Every feature that owes a design choice carries one sub task whose label ends with `(spec)`. Its wording varies (`Design it (spec)` normally, `Decide the stack (spec)` on Stack and architecture), so skills locate it by that `(spec)` suffix. Every other box is an execution box and `/architect` never ticks one.

**Feature lifecycle**: the scope updates as a feature moves through the pipeline:

| State | Set by | The feature shows |
|---|---|---|
| `planned` · needs a decision | `/scope` | one box: `Design it (spec): /architect <feature>` |
| `in-progress` (designed) | `/architect` at spec capture | `Design it` ticked; spec linked; `Build it: /develop <feature>` with 2 to 5 milestones; closing boxes (`Verify it`, `Test it`, `Review it`, `Document it` per tier); any surfaced follow ups enrolled |
| `in-progress` (building) | `/develop` | milestone boxes tick one by one; code pointer filled |
| `in-progress` (verified) | `/check verify` | `Build it` and milestones ticked; `Verify it` ticked |
| `done` | you, when you decide it is; `/sync` reconciles | boxes you ran ticked, skipped ones marked skipped; `GA` suggests calling it done after `/document`; `/sync` captures conventions |

- **Next step** is the first unticked box (always a command or a tracked milestone).
- **needs a decision** means `/architect` is recommended first; otherwise go straight to `/develop` (or `/audit` for coding standards and tooling). The tag drops once the spec is captured.
- **Atomic build tasks live in the spec's `## Build plan`, not here**: the scope carries only the milestone rollup.
- **Status** moves `planned` to `in-progress` to `done`, plus `existing` (earlier work) and `dropped` (removed from scope, kept for history).
- **Approach tag** beside a heading overrides the project default for that feature; no tag inherits it.
- **Workflow tier tag** beside a heading (e.g. `· Beta`) sets that feature's rigor above or below the project default; no tag inherits `GA`.
- **Workflow** (header line) is the project default after `/develop`: **Prototype** runs nothing; **Alpha** runs `/check verify`; **Beta** runs `/check verify` then `/test`; **GA** adds a fresh model `/check review` then `/document`. A feature built on an unratified `Assumed` spec stays flagged, though that never blocks `done`.
- **Pointer line** (`spec <n> · code in <path>`): the spec link added by `/architect`, and the code path added by `/develop`.
