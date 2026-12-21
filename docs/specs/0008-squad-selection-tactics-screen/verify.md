# Verify: Squad selection and tactics screen · spec 0008 · updated 2026-12-22
_Steps derived from spec 0008 acceptance criteria. `/check verify` runs these; `/test` locks the durable ones._

## UI / manual
- [x] Launch `scenes/main.tscn` → `SquadTacticsScreen` opens with sorted Home and Away club pickers, Away setup defaulting to `away_club.default_setup_id`, and positive integer seed input → AC-1
- [x] Select the same club for Home and Away and press Kickoff → `MatchConfigBuilder` disambiguates `_away` IDs and switches `away_kit_resolved` to the away kit → AC-1
- [x] Enter non numeric or `0` in Seed and press Kickoff → inline error blocks kickoff; leave blank → positive integer seed auto generated → AC-1
- [x] Switch the Home club → `UiThemeContext` updates dynamic screen accents (`MANAGED_CLUB` scope) across `ResponsiveShell` and highlights → AC-2
- [x] Click two players across the 11 starters, bench (`0..7`), and reserves → players swap cleanly with 11 unique starters and disjoint bench → AC-3
- [x] Switch formation preset → `position_code` updates, `has_custom_anchor` resets, `duty` clamps to `allowed_duties`, and `player_id` assignments stay intact → AC-3
- [x] Drag slot `0` (`GK`) on `TacticsPitchControl` → position stays locked; drag outfield slot (`1..10`) → anchor updates and clamps to `0.05..0.95` → AC-3
- [x] Adjust all six team tactical sliders (`1..5`), slot `role_id` (13 built in slugs), `duty`, and toggle `stay_back` then `get_forward` → `stay_back` clears when `get_forward` turns on → AC-4
- [x] Save a named custom setup, reload it, overwrite it, and delete it via `SaveRepository`; load a directory with a corrupt JSON file → built in presets stay untouched and warning banner appears → AC-5
- [x] Edit a slider so `home_dirty = true`, switch Home club or setup → inline confirmation appears (Cancel reverts picker); press Reset to Preset → restores `base_home_setup` → AC-6
- [x] Resize viewport below `900px` → switches cleanly to `[Squad | Pitch | Tactics]` tabs without clipping; press Kickoff then `Back to Tactics` → `MatchScreen` preserves session on Restart/Random and returns with `MatchSessionData` intact → AC-7

## Commands
- [x] `python -m gdtoolkit.linter src tests` → exits 0 with no lint errors → AC-8
- [x] `python -m gdtoolkit.formatter --check src tests` → exits 0 with all files formatted → AC-8
- [x] `& $godot --headless --path . --quit-after 3` → boots cleanly with exit code 0 → AC-8
- [x] `& $godot --headless --path . -s addons/gut/gut_cmdln.gd` → `test_scaffold.gd` and `test_squad_tactics_screen.gd` pass all assertions → AC-8

## Acceptance-criteria coverage
- AC-1 covered by club/seed/mirror match steps · AC-2 covered by `UiThemeContext` club switch · AC-3 covered by swaps, formation switch, and pitch drag · AC-4 covered by sliders and slot inspector · AC-5 covered by `SaveRepository` round trip and corrupt banner · AC-6 covered by dirty guard and reset · AC-7 covered by responsive tabs and `Back to Tactics` · AC-8 covered by lint, format, boot, and GUT commands.
