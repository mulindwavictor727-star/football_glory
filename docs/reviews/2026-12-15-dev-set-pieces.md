# Review, dev-set-pieces (files mode), 2026-12-15

**Reviewed by**: reviewer subagent (author on Google Gemini)
**Scope**: 17 files, uncommitted working tree (feature files largely untracked; reviewed in full against spec 0007)
**Verdict**: Blocked

## Summary

Spec 0007 adds live set piece restarts (throw ins, corners, goal kicks) via `BallPhysics.step_with_result()`, `MatchFlow` phase transitions, a new `SetPieceLogic` helper, `SetPieceStateData`, tuning fields, and `MatchScreen` labels. The architecture is clean and mostly faithful to the spec, but several concrete bugs undermine it: the goal-kick opponent positioning math is broken, corner attacker positioning is dead code, the goal-kick taker (the GK) can never reach the spot because `GoalkeeperLogic` ignores the assigned target, the restart direction variance is not clamped inward as AC-4 requires, and two pre-existing bounce tests in `test_match_engine.gd` were never updated and now fail, leaving the GUT suite red.

## Blockers

### 🔴 Stale boundary-bounce tests now fail, GUT suite is red, `tests/test_match_engine.gd:53`

**Problem**: `test_ball_drag_slows_ball_and_touchline_bounce_reverses_direction` (line 53) and `test_ball_outside_goal_mouth_bounces_from_endline` (line 70) still assert the old wall-bounce behaviour: ball stays inside the pitch and velocity reverses. `BallPhysics.step_with_result()` no longer bounces; on a boundary exit it returns early with `exit_type` set, leaving `ball.position` outside the pitch (e.g. `x ≈ 68.1 > 68.0`) and `velocity` unchanged. Both `assert_lt(ball.position.x, pitch_width_m)` / `assert_lt(ball.velocity.x, 0.0)` and the endline equivalents fail.

**Why it matters**: AC-7 requires the full GUT suite to pass. The spec's own Follow-up section says these bounce tests must be updated to expect out-of-play restarts; they were not. The suite cannot go green, so this cannot merge.

**Suggested fix**: Rewrite both tests to assert the new contract: `step_with_result()` returns `exit_type` (`throw_in` / `corner` / `goal_kick`), the correct `restart_team_id` and `spot_pos`, and that `step()` still returns `""` for non-goal exits. Keep a goal-mouth scoring assertion for the `step()` wrapper.

## Major

### 🟠 Goal-kick opponent clamp math is broken, `src/sim/set_piece_logic.gd:222`

**Problem**: In `_opponent_target()` for `goal_kick`, `clamped_y` is computed as `penalty_top - penalty_area_y` when `goal_y == 0.0` (giving `105 - 16.5 = 88.5`) and then used as `clampf(player.position.y, clamped_y, goal_y)` = `clampf(y, 88.5, 0.0)` — min greater than max, which collapses targets to `88.5` or `0.0` depending on the player's position. In the other case (`goal_y == pitch_length_m`) it produces `clampf(y, 16.5, 105.0)`, which permits targets up to `y = 105`, i.e. inside the penalty area the opponents must avoid. Both branches are wrong: opponents should be kept outside the `16.5 m` box adjacent to the defended goal (`y >= 16.5` when `goal_y == 0.0`, `y <= length - 16.5` when `goal_y == length`).

**Why it matters**: On every goal kick, the attacking team's players are steered to nonsensical positions — many inside the penalty area or on the goal line itself — violating AC-3's "opponents clamped ... outside the penalty area on goal kicks". The existing test does not catch this because it asserts the wrong end (`t.y < 16.45` while the home team defends `y = 105` in half 1), so the check is vacuous for that case.

**Suggested fix**: Compute the allowed band explicitly per end, e.g. lower bound `16.5` / upper bound `length - 16.5` on the side away from the defended goal, and fix the test to assert against the correct end for the defending team and half.

### 🟠 Goal-kick taker (the GK) can never reach the spot, `src/sim/set_piece_logic.gd:171` + `src/sim/goalkeeper_logic.gd:51` + `src/sim/match_engine.gd:129`

**Problem**: AC-3 requires a "GoalkeeperLogic target override on goal kicks". `prepare_restart()`/`_compute_target_position()` correctly returns `spot_pos` for the GK taker and the engine writes it to `brain.target_position`, but `GoalkeeperLogic.step_movement()` ignores `brain.target_position` entirely — it steers every GK toward `_target_positions`, which is only refreshed by `update_targets()` during `_run_ai_tick()`, i.e. never during set piece phases. The GK therefore keeps drifting toward its stale open-play target and never gets within `0.8 m` of `spot_pos`.

**Why it matters**: Every single goal kick burns the full `set_piece_setup_timeout_sec` (6 s) before the timeout snap fires. Goal kicks — a frequent restart — always look broken and waste a third of the ready-delay budget; this is a visible spec violation, not just an inefficiency.

**Suggested fix**: During set piece phases, have `GoalkeeperLogic.step_movement()` (or the engine) override the GK target: for `goal_kick` use `state.set_piece.spot_pos` when the GK is the taker, and a sensible goal-line position otherwise.

### 🟠 Corner attacker positioning is dead code; all corner teammates freeze, `src/sim/set_piece_logic.gd:184`

**Problem**: `_corner_attacker_target()` computes `in_box` as `spot_pos.x > (width - goal_width) * 0.5 and spot_pos.x < (width + goal_width) * 0.5`, i.e. a band around pitch centre `x`. But corner `spot_pos.x` is always `0.0` or `pitch_width_m`, so `in_box` can never be true and the function always returns `player.position` — every attacking teammate's target is their own current position, so the whole side stands still for the entire corner setup. Additionally the random offsets are produced by `_rng_ball_rand(null, ...)`, which always returns `0.0` because `prepare_restart()` never receives an `rng` — even if `in_box` were reachable the offsets would be deterministically zero and all attackers would stack on one point.

**Why it matters**: AC-3 requires "box attackers and defenders on corners". Corners currently produce no attacking shape at all — only the taker moves and opponents shift — which is the most visible set piece in the game.

**Suggested fix**: Fix the `in_box` predicate to test player position (not `spot_pos.x`) against the penalty-area box near the defended goal, pass the `MatchRng` into `prepare_restart()`/`_compute_target_position()` so offsets are real and deterministic, and give attackers distinct target points inside the box.

### 🟠 Restart direction variance is not clamped inward, `src/sim/set_piece_logic.gd:247`

**Problem**: AC-4 requires the ball launch "clamping post variance direction inward so it never re exits immediately". `_execute_restart()` applies `rng.ball.randf_range(-0.15, 0.15)` radians of angular variance and launches with no inward clamp. A throw-in or corner aimed near the boundary can exit again on the very next physics step.

**Why it matters**: Direct AC violation; rare but produces instant re-exits and chained set pieces, which looks like a bug to anyone watching.

**Suggested fix**: After adding variance, clamp the launch direction so its component along the inward normal of the exited boundary stays positive (or reject/re-sample the angle until it points into the pitch).

### 🟠 Restart target fallback direction is wrong for corners and goal kicks, `src/sim/set_piece_logic.gd:274`

**Problem**: When `_select_pass_target()` finds no teammate in the `6–42 m` band, `_restart_target()` falls back to `spot_pos + Vector2(±1, 0) * 20.0` — purely horizontal. For a corner (spot on a goal line) that sends the ball along the boundary, likely re-exiting immediately; for a goal kick it kicks sideways rather than upfield. The spec's value sourcing calls for falling back to "nearest outfield teammate or forward wing clear", not a geometric point.

**Why it matters**: Rare path, but when it triggers on a corner it guarantees another boundary exit and a restart loop; it also deviates from the documented fallback behaviour.

**Suggested fix**: Fall back to the nearest eligible outfield teammate's position (as spec'd), or at minimum aim the fallback along the pitch's inward axis for the relevant restart type.

### 🟠 Corner taker selection ignores half number, `src/sim/set_piece_logic.gd:128`

**Problem**: `_select_corner_taker()` calls `MatchSides.defending_goal_y(team_id, config, 1)` with a hardcoded `1`. In the second half the "attacking third" bonus is computed against the wrong end, so the `+20` in-attacking-third bonus is awarded to players on the wrong side and the taker choice degrades to pure `passing + shooting` regardless of position.

**Why it matters**: Half of all corners get a taker selected with inverted positional logic — a defender near his own goal can outscore the actual attackers. AC-3 requires the attacking-third rule.

**Suggested fix**: Thread `half_number` through `_select_taker()` → `_select_corner_taker()` (it is already available in `prepare_restart()`).

## Minor

### 🟡 Simultaneous X+Y boundary exit classified as throw-in, `src/sim/ball_physics.gd:90`

**Problem**: `_detect_boundary_exit()` checks the touchline (`X`) branch before the endline (`Y`) branch. The spec's value sourcing states endline `Y` is checked before touchline `X` on simultaneous crossing, so a ball squeezed out near a corner of the pitch should produce a corner/goal-kick restart, not a throw-in.

**Why it matters**: Rare edge case, but it yields the wrong restart type exactly where corners are most likely to occur.

**Suggested fix**: Evaluate the endline condition first (after the goal-mouth guard) and only fall through to the throw-in branch when `Y` is inside the pitch.

### 🟡 Taker fallback can select the goalkeeper, `src/sim/set_piece_logic.gd:120`

**Problem**: `_select_throw_in_taker()` and `_select_corner_taker()` fall back to `_nearest_player(candidates, spot_pos)` where `candidates` includes the `GK`. The spec calls for an outfielder fallback; a GK standing nearest the spot can be assigned a throw-in or corner.

**Why it matters**: Unusual but legal-looking oddity; GKs taking throw-ins looks broken on screen.

**Suggested fix**: Filter `role_group == "GK"` out of the fallback candidate list (or reuse `_select_pass_target`-style filtering).

### 🟡 Goal-kick inward offset direction is inverted, `src/sim/set_piece_logic.gd:281`

**Problem**: `_launch_pos()` applies the `0.15 m` inward offset on `Y` for every non-throw-in restart. For a goal kick the spot is already `goal_kick_spot_offset_m` inside the pitch, so "inward" means toward the halfway line — but the code always subtracts `0.15` when `spot_pos.y != 0.0`, i.e. toward the defended goal for the common `goal_y == length` case.

**Why it matters**: Cosmetic — the ball still lands in play — but it is the wrong direction and trivially fixable.

**Suggested fix**: For `goal_kick`, offset along the attack direction of the restarting team (sign depends on which end is defended) rather than the sign of `spot_pos.y`.

### 🟡 `complete_set_piece()` does not reset set-piece fields, `src/sim/match_flow.gd:130`

**Problem**: Spec says completion should clear `set_piece.active` "(resetting fields)". Only `active` is cleared; `restart_type`, `team_id`, `taker_player_id`, `spot_pos`, `substate`, and both elapsed timers keep stale values until the next `begin_set_piece()` overwrites them.

**Why it matters**: Harmless today because `begin_set_piece()` rewrites every field, but stale `substate == "ready"`/`active == false` combinations could confuse future consumers (debug overlays, replays) reading `MatchStateData`.

**Suggested fix**: Reset the fields (or call a `reset()` on `SetPieceStateData`) in `complete_set_piece()`.

### 🟡 Goal-kick opponent test asserts the wrong end, `tests/test_set_pieces.gd:292`

**Problem**: The assertion `in_box = ... and t.y < 16.45` assumes the defended goal is at `y = 0`, but in the test setup the home team defends `y = pitch_length_m` in half 1, so the forbidden zone is `y > length - 16.5`. The assertion passes vacuously and would not catch the broken clamp in `_opponent_target()`.

**Why it matters**: A Major bug shipped with a green-looking test; the coverage gap hides exactly the regression it was meant to guard.

**Suggested fix**: Compute the forbidden band from `MatchSides.defending_goal_y(team_id, config, half)` and assert opponents' targets stay outside it on the correct side.

### 🟡 Sweep duration deviates from spec, `tests/test_set_pieces.gd:357`

**Problem**: AC-7/critical scenarios specify the fast multi-seed sweep with `half_duration_sec = 120.0`; the test uses `90.0`. Shorter halves mean fewer set pieces per match, slightly weakening the deadlock coverage.

**Why it matters**: Minor coverage deviation from the spec's stated scenario.

**Suggested fix**: Use `120.0` (or add a second sweep at `120.0`) — runtime cost is small.

## Nits

- ⚪ `src/sim/set_piece_logic.gd:349`, `_rng_ball_rand()` is dead weight — it exists only to be called with `null`; remove it and pass a real `MatchRng` when corner offsets are fixed.
- ⚪ `src/sim/set_piece_logic.gd:125`, `result.spot_pos` is assigned and then immediately overwritten in both branches; drop the first assignment.
- ⚪ `src/sim/set_piece_logic.gd:235`, `_half_number` parameter of `_execute_restart()` is unused; drop it or use it.
- ⚪ `src/sim/set_piece_logic.gd:271`, `_select_pass_target()`'s `_config` parameter is unused.
- ⚪ `src/sim/set_piece_logic.gd:225`, penalty-area dimensions (`16.5`, `40.32`-style box) are hardcoded; if tuning ever needs them they belong in `MatchTuningData` (spec did not require it, so optional).
- ⚪ `src/sim/match_flow.gd:53`, set-piece clock branch duplicates the half-expiry block from `first_half`/`second_half`; a small shared helper would avoid drift.

## Strengths

- Clean layering: `BallPhysics` only reports exits, `MatchFlow` owns phase/clock transitions and event emission, `SetPieceLogic` owns geometry — consistent with the modular sim conventions and easy to test in isolation.
- Determinism is respected: kick variance uses `rng.ball`, all tie-breaks iterate stable player order, and `MatchRng` streams are untouched elsewhere.
- The timeout safeguard is genuinely deadlock-proof: even a missing taker (`taker_id == ""`) still reaches `ready` and executes, and half-clock expiry during setup is handled explicitly with `set_piece.active = false`.
- `tests/test_set_pieces.gd` is a solid suite overall — tuning round-trip/validation, exit classification for both boundaries, flow transitions, timeout execution, replay determinism, and a multi-seed sweep are all covered with `# covers: AC-N` annotations.

## Test coverage

Configured (GUT). Coverage is good for AC-1/AC-2/AC-4/AC-5/AC-7 happy paths, but has three holes that let real bugs through: (1) the goal-kick opponent assertion checks the wrong pitch end, so the broken penalty-area clamp passes; (2) no test exercises corner attacker targets or the GK goal-kick approach, so both dead/broken code paths are invisible; (3) the half-2 corner taker path is untested. Most critically, `tests/test_match_engine.gd` still contains pre-change bounce assertions that now fail — the suite is red until they are rewritten (see Blocker).
