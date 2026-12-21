# Review, dev, 2026-12-13

**Reviewed by**: Gemini 4 Hydrogen (High) (author on Devin IDE agent)
**Scope**: 30 files (10 modified, 20 untracked for Feature 6: Player perception and Utility AI), uncommitted
**Verdict**: Changes requested

## Summary

This change adds autonomous player perception (`PlayerPerception`, `PerceptionFrame`, `PlayerBrainState`), Utility AI scoring (`UtilityAi`), action execution (`PlayerFsm`), duels and goalkeeper saves (`DuelResolver`), stamina drain and recovery (`PlayerSteer`), and typed tuning and snapshot fields (`MatchTuningData`, `PlayerMatchData`). Layer isolation and deterministic RNG discipline are strong: `gdlint`, `gdformat --check`, Godot headless boot, and all 80 GUT tests pass with zero presentation imports under `src/sim/` or `src/data/`. Before you merge, there are four Major issues to resolve: teammates inflate `pressure_score`, second half pass scoring rewards passing backward toward your own goal, failed tackles have zero cooldown, and shooting accuracy makes every shot land on target while seeded matches overshoot the Spec 0005 AC-7 ranges.

## Major

### 🟠 Visible teammates inflate `pressure_score`, `src/sim/player_perception.gd:44`
**Problem**: `frame.pressure_score += clampf(1.0 - dist / vision_range, 0.0, 1.0)` sits outside the `other.team_id != player.team_id` check, so every visible teammate adds pressure just like an opponent.
**Why it matters**: With `GK_CLEAR_PRESSURE` set to `1.2`, a goalkeeper looking at two or three own defenders clears long (`distribute_clear`) even with zero opponents nearby. Outfield carriers near teammates also lose `dribble` score and trigger premature `clear` decisions.
**Suggested fix**: Move the `frame.pressure_score` addition inside the opponent (`else`) branch, and add a test proving nearby teammates alone leave `pressure_score` at `0.0`.

### 🟠 Second half pass scoring rewards backward passes, `src/sim/utility_ai.gd:149`
**Problem**: `_evaluate_pass` calls `MatchSides.attack_direction(carrier.team_id, config, 1)` with a hardcoded `1` instead of `_half_number(state)`.
**Why it matters**: Teams swap ends at half time (`MatchSides.attack_direction` flips sign in half 2). Throughout the second half, `forward_gain` clamps forward passes toward the opponent goal to `0.0` and awards `+0.35` per meter for passing backward toward your own goal.
**Suggested fix**: Pass `state` into `_evaluate_pass`, use `_half_number(state)` when resolving `attack_y`, simplify the redundant ternary to `maxf((receiver.position.y - carrier.position.y) * attack_y, 0.0)`, and add a `second_half` test in `tests/test_player_ai.gd`.

### 🟠 Failed tackles apply zero cooldown, `src/sim/player_fsm.gd:198-206`
**Problem**: `_try_tackle` only assigns `brain.tackle_cooldown_ticks` after `resolve_tackle` returns `true` (line 206), leaving `tackle_cooldown_ticks` at `0` whenever a tackle fails. In addition, `MatchEngine._run_ai_tick` (`src/sim/match_engine.gd:116`) decrements `tackle_cooldown_ticks` (`15`) at 10 Hz (`1.5 s`), whereas `stagger_cooldown_ticks` (`18`) and `kick_cooldown_ticks` (`8`) decrement at 30 Hz.
**Why it matters**: A beaten challenger within `TACKLE_RANGE_M` (`2.0 m`) retries `resolve_tackle` on every consecutive 10 Hz AI tick with no penalty, turning low win odds into near certain turnovers and inflating match tackle counts (79 to 144 tackles per side in `tools/match_probe.gd`).
**Suggested fix**: Set `brain.tackle_cooldown_ticks = config.tuning.tackle_cooldown_ticks` on every tackle attempt (success and failure), align whether `tackle_cooldown_ticks` runs at 30 Hz or 10 Hz with the other cooldown fields, and add a test verifying cooldown after a lost duel.

### 🟠 Shot accuracy is near perfect and match balance misses AC-7 targets, `src/sim/player_fsm.gd:140-142`
**Problem**: `_kick_error` uses `max_error = 0.09` rad for `"shoot"`, which scales down to roughly `0.02` rad (`1.1` degrees) after skill, stamina, and composure multipliers. Across four full matches in `tools/match_probe.gd` (seeds `11`, `22`, `33`, `2026`), `115` of `115` shots (`100%`) were on target, total goals reached `3` to `8`, and away took `22` to `39` shots against home's `2` to `7`. Meanwhile, `test_seeded_match_balance_and_attribute_contrast` (`tests/test_player_ai.gd:405-441`) only checks seed `2026` with widened bounds (`1..7` goals, `8..45` shots, `45%..95%` pass completion) instead of AC-7's `1.5..4.0` goals, `12..28` shots, and `65%..85%` pass completion.
**Why it matters**: Unrealistic 100% shot accuracy inflates goalkeeper save totals (up to `34` saves in one match) and goal counts, while the relaxed single seed check hides imbalance across seeds.
**Suggested fix**: Widen shooting error (factoring distance and opponent pressure) and recheck Utility AI shoot vs pass tuning after fixing `pressure_score` and second half passing, then validate multi seed averages against AC-7 targets.

## Minor

### 🟡 Unused player memory state and magic timeout, `src/sim/player_perception.gd:116-126`
**Problem**: `PlayerPerception` populates and ages `brain.memory_positions` and `brain.memory_ages_sec` (`src/sim/player_brain_state.gd:8-9`) and drops entries after a hardcoded `30.0` seconds instead of `tuning.memory_decay_sec`, yet nothing ever reads either dictionary. Also, `known_ball_pos` extrapolation (`src/sim/player_perception.gd:62`) is never clamped to pitch bounds.
**Why it matters**: Updating and erasing unused dictionaries every AI tick for all 22 players wastes work, and the magic `30.0` literal conflicts with `AGENTS.md` section 10.
**Suggested fix**: Either read `memory_positions` in perception/UtilityAi using `tuning.memory_decay_sec` or remove the dead dictionaries and `_age_player_memories`, and clamp `known_ball_pos` inside pitch dimensions.

### 🟡 Shots slowed below `16.0 m/s` skip goalkeeper save rolls, `src/sim/match_engine.gd:78-81`
**Problem**: `_ball_physics.step()` runs before `_try_goalkeeper_saves()` (`src/sim/match_engine.gd:174-229`). Any shot that slows to `<= 16.0 m/s` (`ball_max_control_speed_mps`) and passes within `1.35 m` of the goalkeeper is captured unconditionally by `_capture_ball` without calling `DuelResolver.resolve_gk_save()` or incrementing `saves`. Separately, `DuelResolver.resolve_gk_save()` (`src/sim/duel_resolver.gd:47`) does not null check `tuning`.
**Why it matters**: Shots from 15 to 22 m slow below `16.0 m/s` before reaching the goal area, bypassing goalkeeper `reflexes`, `handling`, and parry physics whenever they come near the keeper's center.
**Suggested fix**: Evaluate goalkeeper saves before general ball capture for balls traveling at least `MIN_SHOT_SPEED_MPS` toward goal, and add `or tuning == null` to the guard in `DuelResolver.resolve_gk_save`.

### 🟡 Keepers can be tackled in possession and stagger state lingers one tick, `src/sim/player_fsm.gd:191-195`
**Problem**: `_try_tackle` does not exclude `carrier.role_group == "GK"`, allowing attackers within `2.0 m` to tackle a goalkeeper holding the ball. In addition, line 214 sets `carrier_brain.fsm_state = "stagger"`, so when `PlayerSteer.step_movement` (`src/sim/player_steer.gd:112`) decrements `stagger_ticks` to `0`, `player.state` remains `"stagger"` until the next 10 Hz AI tick.
**Why it matters**: Tackling a goalkeeper holding the ball breaks football rules, and the trailing `"stagger"` state persists briefly after recovery.
**Suggested fix**: Return early in `_try_tackle` when `carrier.role_group == "GK"`, and reset `carrier_brain.fsm_state` to `"hold_shape"` when stagger begins or expires.

### 🟡 Test assertion gaps and uncovered AI branches, `tests/test_player_ai.gd:188-206`
**Problem**: `test_engine_caps_primary_presser_to_one_challenger_per_team` sums pressers across 30 AI ticks (`<= 30`) instead of checking `<= 1` per tick, and `test_seeded_match_balance_and_attribute_contrast` (lines 434 to 441) accepts any difference (`!=` / `absf > 0.5`) rather than directional improvement. Several branches also lack tests: `PlayerSteer._movement_speed` stamina speed penalty (AC-4), live `MatchEngine` goalkeeper catch/parry saves during `step_tick`, `goal_scored` brain resets (AC-1), and second half `UtilityAi` passing.
**Why it matters**: With `TESTS = configured`, weakened assertions and missing branch tests allowed the teammate pressure, second half passing, and tackle cooldown bugs to pass green.
**Suggested fix**: Assert per tick presser counts `<= 1`, assert directional stat gains when boosting attributes, and add tests for stamina speed loss, live goalkeeper saves, post goal brain resets, and second half decisions.

### 🟡 Five temporary probe scripts remain untracked in `tools/`, `tools/match_probe.gd:1-4`
**Problem**: `tools/ai_probe.gd`, `tools/dbg.gd`, `tools/det_probe.gd`, `tools/duel_probe.gd`, and `tools/match_probe.gd` (plus their `.uid` files) are marked as temporary diagnostics in their headers and sit outside `src` and `tests` lint targets.
**Why it matters**: Leaving temporary debug scripts in the workspace conflicts with the small scope and clean tree rules in `AGENTS.md`.
**Suggested fix**: Delete the temporary probe scripts and `.uid` files before merging, or move any probe you want to keep into a maintained utility with lint coverage.

## Nits

- ⚪ `src/sim/player_perception.gd:42-43`, `if other.team_id != player.team_id:` repeats the `else` branch right above it.
- ⚪ `src/sim/player_perception.gd:145-146`, `src/sim/player_steer.gd:127-149`, and `src/sim/duel_resolver.gd:26-65`, inline numeric tuning weights should become named constants to match `AGENTS.md` section 10.
- ⚪ `src/sim/player_fsm.gd:131` and `src/sim/utility_ai.gd:168`, pass lead time `0.4` seconds is duplicated across both files.
- ⚪ `src/sim/player_fsm.gd:233-249`, `src/sim/match_engine.gd:340-356`, and `src/sim/player_perception.gd:106-113`, `_find_player` and `_find_roster_player` lookups are duplicated across three sim classes.
- ⚪ `src/sim/player_fsm.gd:103` and `src/sim/player_steer.gd:115`, after kicking a pass, shot, or clear, `brain.target_position` still holds the kick destination, so `PlayerSteer` walks the kicker toward their own kick for two 30 Hz ticks until the next AI tick.

## Strengths

- Clean module split and strict layer boundaries: `PlayerPerception`, `UtilityAi`, `PlayerFsm`, `DuelResolver`, `PlayerSteer`, and `MatchSides` are all strictly typed `RefCounted` helpers with zero presentation imports, verified by `test_sim_scripts_have_no_presentation_dependencies`.
- Solid RNG stream isolation and deterministic tie breaking: all randomness flows exclusively through `MatchRng.ai()` and `MatchRng.ball()`, and candidate selection breaks ties deterministically by `player_id` and `slot_index`.
- Feature 5 review fixes landed cleanly alongside Feature 6: `MatchSides.attack_direction` centralizes side swaps, `test_match_engine.gd` now covers non goal endline bounce, formation anchors past halfway, and second half side swaps, and `MatchEngine` exposes `"kick"` states for both outfielders and goalkeepers.
- Backward compatible data extensions: `MatchTuningData`, `DataRegistry._validate_tuning`, and `PlayerMatchData` (`intent`, `target_position`) serialize cleanly with safe defaults.

## Test coverage

`gdlint` and `gdformat --check` pass cleanly (`64` files), Godot headless boot exits `0`, and all `80` GUT tests (`1206` assertions across `6` test files, including `20` in `tests/test_player_ai.gd` and `7` in `tests/test_player_ai_execution.gd`) pass. Unit tests thoroughly cover vision cone and awareness bubble geometry, attribute scaling on vision range, velocity lead ball memory, shoot/pass/GK Utility AI choices, hysteresis and commit cooldowns, duel win probability tracking, stagger freezes, stamina drain and recovery values, snapshot roundtrips, and kick error scaling. Coverage gaps noted above: per tick presser cap assertion, teammate only `pressure_score`, failed tackle cooldown, stamina speed degradation, live `MatchEngine` goalkeeper saves, post goal brain reset, second half passing, and multi seed AC-7 match balance.
