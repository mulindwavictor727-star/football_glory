# Verify: tactical changes and match stats · spec 0009 · updated 2026-12-22
_Steps derived from spec 0009 acceptance criteria. `/check verify` runs these; `/test` locks the durable ones._

## UI / manual
- [ ] Click the scoreboard `Stats` chip, the match bar `Tactics` button (confirm back button reads `Squad`), and the Half Time `Tactics / Subs` button → slide over drawer opens with `[Tactics | Subs | Stats]`, auto pauses `MatchRunner`, locks speed/pause buttons and `Space`/`1` to `4` hotkeys, closing restores prior speed index, and the Half Time overlay stays visible underneath at `half_time` → AC-1
- [ ] Edit sliders, switch formation preset, drag an outfield slot (confirm slot `0` GK stays locked), toggle `stay_back` vs `get_forward` (confirm mutual exclusion), press **Cancel** → live `active_setup` is unchanged; then edit and press **Apply** → live `active_setup`, `anchor_position`, and `role_group` update, while invalid edits show inline errors without closing → AC-1, AC-2
- [ ] In `Subs`, select an on pitch starter and an unused bench player, verify selection highlight, click **Queue Substitution**, confirm pending row appears and can be cancelled, and confirm a queued sub executes at the next stoppage (`throw_in`, `corner`, `goal_kick`, goal kickoff, or `half_time` / `resume_from_halftime()`) with `stamina = 100.0` and a `substitution` event → AC-1, AC-3
- [x] Queue a Home substitution right before `full_time` with no stoppage → pending sub drops cleanly on entering `full_time` without corrupting `subs_used` or `active_lineup`, and further submissions are rejected → AC-3
- [x] Run past minute 60 (`elapsed_ratio >= 0.67`) with a fatigued Away non GK starter (`stamina < 40.0`) → Away deterministically queues at most 1 fatigue substitution per AI tick preferring matching `role_group` and executes at the next stoppage, capped at 5 → AC-4
- [x] Open the live `Stats` tab during play → shows `home_stats` / `away_stats`, `subs_used`, `corners`, `throw_ins`, and `goal_kicks`, and event counters reset on match relaunch → AC-6
- [ ] Reach `full_time` → widened scrolled overlay displays expanded team stats (incl. `subs_used` and set pieces), per player ratings (`Player | Min | G | A | Pass | Sh | Tkl | Sv | Rtg`, Home then Away), and **Save Report** writes UTC timestamped JSON under `<save_root_dir>/reports/<match_id>.json` and disables as `Saved` to prevent duplicates (invalid `match_id` shows inline error) → AC-6

## Value sourcing checks
- [x] `Tactics` tab draft clones `MatchRunner.get_active_setup("home")` on open and does not mutate engine state until **Apply** → AC-1, AC-2
- [x] `Subs` tab lists read from `MatchStateData.players` (Home), `active_setup.bench_player_ids` minus `substitution_history` and `pending_subs`, and `MatchStateData.pending_subs` → AC-1, AC-3
- [x] Per player stats enforce `passes_attempted >= passes_completed`, `owner.player_id != passer_id`, `distribute_short` parity, `shots_on_target <= shots` via `PlayerFsm._shot_on_target()`, GK `saves`, internal `goals_conceded_gk`, assist chain clears on opponent ownership/tackle/save/set piece/goal/kickoff, `minutes_played` scaled to `90.0` during clock advancing phases, and `rating = snappedf(clampf(..., 1.0, 10.0), 0.1)` → AC-5
- [x] Away AI fatigue selection checks cumulative match elapsed ratio, `stamina < ai_sub_stamina_threshold`, lowest stamina with `(slot_index, player_id)` tie break, and first unused non GK bench player matching `role_group` (from `natural_position`) else first unused non GK bench player → AC-4
- [x] Saved report fills `played_at_utc` via `Time.get_datetime_string_from_system(true, true)` in `MatchScreen`, keeps `played_at_utc = ""` in `MatchRunner.build_match_report()`, validates `match_id` via `SaveRepository._valid_slug`, and validates numeric optional fields in `SaveRepository._validate_report_dict` → AC-5, AC-6

## Commands
- [x] `python -m gdtoolkit.linter src tests/test_tactical_changes_stats.gd` → exits 0 with 0 problems → AC-7
- [x] `python -m gdtoolkit.formatter --check src tests/test_tactical_changes_stats.gd` → exits 0 with no reformats needed → AC-7
- [x] `& "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit-after 3` → exits 0 → AC-7
- [x] `& "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s addons/gut/gut_cmdln.gd "-gselect=test_tactical_changes_stats"` → 13/13 passed (validation, stoppage execution, `full_time` drop, Away AI fatigue sub, tie break and cap, stats/ratings & report round trip, drawer Apply/Cancel/hotkeys/flags/GK lock/Save Report guard, same frame row and `full_time` lock regression, deterministic replay with live commands) → AC-1, AC-2, AC-3, AC-4, AC-5, AC-6, AC-7
- [x] `& "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s addons/gut/gut_cmdln.gd "-gselect=test_scaffold"` → 14/14 passed (layer boundary scan clean) → AC-7
- [x] `& "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s addons/gut/gut_cmdln.gd "-gselect=test_squad_tactics_screen"` → 16/16 passed → AC-1, AC-7

## Acceptance-criteria coverage
- AC-1: UI steps 1 to 3; Value sourcing 1 to 2; Command `test_tactical_changes_stats`, `test_squad_tactics_screen`
- AC-2: UI step 2; Value sourcing 1; Command `test_tactical_changes_stats`
- AC-3: UI steps 3 to 4; Value sourcing 2; Command `test_tactical_changes_stats`
- AC-4: UI step 5; Value sourcing 4; Command `test_tactical_changes_stats`
- AC-5: Value sourcing 3, 5; Command `test_tactical_changes_stats`
- AC-6: UI steps 6 to 7; Value sourcing 5; Command `test_tactical_changes_stats`
- AC-7: Commands `gdlint`, `gdformat --check`, headless boot, `test_tactical_changes_stats`, `test_scaffold`, `test_squad_tactics_screen`
