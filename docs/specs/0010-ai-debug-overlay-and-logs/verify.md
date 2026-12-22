# Verify: AI debug overlay and diagnostic logs · spec 0010 · updated 2026-12-22
_Steps derived from spec 0010 acceptance criteria. `/check verify` runs these; `/test` locks the durable ones._

## UI / manual
- [x] Start a live match and press `D` while the pitch is focused → floating debug bar appears with `States`, `Cones`, `Lanes`, `Tactics`, `Log AI`, and `Export Log` → AC-6
- [x] Focus `SeedInput` (a `LineEdit`) and press `D` → character is typed and overlay does not toggle → AC-6
- [x] Toggle each layer chip (`States`, `Cones`, `Lanes`, `Tactics`) independently → corresponding layer hides or reappears without restarting the match → AC-6, AC-7
- [x] Click a player token on the pitch while overlay is active → top left inspector opens with `fsm_state`, `intent`, `previous_intent`, `winning_score`, `hysteresis_bonus`, `commit_locked`, `pass_target_id`, stamina, pressure, `nearest_opponent_dist_m`, ball visibility, `ball_memory_age_sec`, `stagger_ticks`, and raw utility scores; vision cone renders for that player → AC-7
- [x] Click empty pitch space → player selection clears cleanly → AC-7
- [x] Substitute off the currently inspected player → inspector displays `"Substituted off"` until dismissed or another player is clicked → AC-7
- [x] Pin `Log AI`, press `D` to close the overlay, and reopen → capture remains enabled while pinned and turns off on close when unpinned → AC-6
- [x] Trigger `Restart` / `Random` / `Swap Club` while overlay is open → overlay stays live and `debug_capture_enabled` is preserved → AC-6
- [x] Click `Export Log` from the debug bar or the Full Time overlay → status label displays the saved `user://logs/<match_id>.jsonl` path (or inline error) → AC-5, AC-6

## Commands
- [x] `python -m gdtoolkit.linter src tests` → exits 0 with no problems → AC-8
- [x] `python -m gdtoolkit.formatter --check src tests` → exits 0 with no files needing reformat → AC-8
- [x] `& "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit-after 3` → boots cleanly with exit code 0 → AC-8
- [x] `& "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gexit "-gtest=res://tests/test_debug_overlay_and_logs.gd,res://tests/test_scaffold.gd"` → all tests pass, including zero mutation determinism, circular buffer overflow, JSONL header format, slug rejection, and headless boundary scan → AC-1, AC-2, AC-3, AC-4, AC-5, AC-6, AC-7, AC-8

## Acceptance-criteria coverage
- AC-1: covered by `test_debug_models_serialize_vectors_as_xy_dicts` and `test_scaffold.gd` boundary scan
- AC-2: covered by `test_debug_capture_preserves_determinism`
- AC-3: covered by `test_snapshot_populates_all_22_players_gk_and_teams`
- AC-4: covered by `test_diagnostic_logger_circular_buffer_overflow` and `test_runner_logs_validation_and_preserves_capture_across_restart`
- AC-5: covered by `test_jsonl_export_and_slug_validation` and UI `Export Log` step
- AC-6: covered by `test_match_screen_debug_toggle_and_inspector_sub_notice` and UI hotkey/pin/restart steps
- AC-7: covered by `test_match_screen_debug_toggle_and_inspector_sub_notice` and UI layer/click/inspector steps
- AC-8: covered by lint, format, boot, and GUT commands above
