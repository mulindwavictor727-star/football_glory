# Automated Tests

## Overview

Contains the GUT (Godot Unit Test) suite that verifies determinism, fixed timestep simulation, layer boundaries, and scene integration headlessly.

## Key files

| File | Owns |
|---|---|
| `tests/test_scaffold.gd` | Smoke tests for `MatchRng` determinism, `MatchRunner` stepping, sim isolation, and main scene status |
| `tests/test_data_schema.gd` | GUT coverage for domain models, `DataRegistry` validation, `MatchConfigBuilder`, commands, and `SaveRepository` |
| `tests/test_ui_foundation.gd` | GUT coverage for `UiTokens`, `ContrastGuard`, `UiTheme`, `ResponsiveShell`, `PlayerTokenView`, and `DesignGallery` |
| `tests/test_match_engine.gd` | GUT coverage for `MatchFlow`, `BallPhysics`, `PlayerSteer`, `GoalkeeperLogic`, full match, and `PitchView` |
| `tests/test_player_ai.gd` | GUT coverage for perception, Utility AI, duels, saves, stamina, determinism, and seeded match balance |
| `tests/test_player_ai_execution.gd` | GUT coverage for AI state execution and integration with the match engine |
| `tests/test_ai_regressions.gd` | Regression tests for AI edge cases and match balance |
| `tests/test_team_tactics.gd` | GUT coverage for dynamic anchors, pressing triggers, overlaps, awareness scaling, and tactical separation |
| `tests/test_set_pieces.gd` | GUT coverage for out of play classification, set piece shapes, timeout recovery, and multi seed sweeps |
| `tests/test_squad_tactics_screen.gd` | GUT coverage for squad swaps, formation resets, slot GK lock, setup save/load/delete, dirty guard, and session handoff |
| `tests/test_tactical_changes_stats.gd` | GUT coverage for live tactical changes, queued substitutions, Away AI fatigue subs, per player stats, ratings, and report persistence |
| `tests/test_debug_overlay_and_logs.gd` | GUT coverage for debug snapshot and diagnostic log models, capture determinism, JSONL export, overlay toggling, and hit testing |
| `tests/test_audio_and_highlights.gd` | GUT coverage for audio settings persistence, highlight recorder windowing and clip caps, audio cue gating, and replay state transitions |
| `tests/test_save_repository.gd` | GUT coverage for `SaveRepository` atomic writes, safe ID slugs, and corrupt save warnings |
| `.gutconfig.json` | GUT runner config (`res://tests/`, `test_` prefix, `.gd` suffix, auto exit) |
| `test-preferences.json` | Test framework settings read by workflow skills |

## Commands

```powershell
$godot = "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . -s addons/gut/gut_cmdln.gd
```

## Conventions

- Name test scripts `test_<subject>.gd` extending `GutTest`, and prefix every test method with `test_`.
- Annotate test functions with `# covers: AC-N` comments when tracing spec acceptance criteria.
- Use `add_child_autofree(...)` when instantiating `Node` subclasses inside tests so GUT frees them after each test.
- Keep strict static typing in test files too; `project.godot` enforces `untyped_declaration=2` across non addon scripts.

## Gotchas

- `test_sim_scripts_have_no_presentation_dependencies` scans `res://src/sim/` and `res://src/data/` recursively for forbidden presentation and addon references.

## Related specs

- [0001 Stack and Architecture Foundation](../docs/specs/0001-stack-and-architecture/index.md)

_Drafted by /audit from the repo, worth a quick human pass. Edit freely: once a line stops matching this draft, later runs treat it as curated and will flag rather than overwrite it._
