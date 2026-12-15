# Review, dev (spec 0006 scoped), 2026-12-15

**Reviewed by**: SWE-2 Flash (author on Devin/SWE-2 + Google Gemini)
**Scope**: ~20 files, uncommitted working tree on `dev` (new `src/sim/team_tactics*.gd`, `utility_ai.gd`, `match_engine.gd` wiring, `match_tuning_data.gd`/`data_registry.gd` tuning fields, tactics/formation JSON, `tests/test_team_tactics.gd` + touched suites)
**Verdict**: Changes requested

## Summary

Spec 0006 is implemented faithfully: `TeamTactics.build_context` runs once per team per 10 Hz AI tick, computes phase, dynamic anchors (sliders + slot duty/flags + compactness + ball zone), a single primary presser with stamina gating, capped cover assignments behind real pressing triggers, and overlap/third-man run targets; `UtilityAi.choose_action` consumes the context via an optional parameter with clean Spec-0005 fallback. Determinism is handled well (slot-order iteration, explicit tie-breaks, no RNG). The main problem is test-side: `test_engine_caps_primary_presser_to_one_challenger_per_team` still asserts the pre-0006 invariant of at most one `press` intent per team per tick, which the new 1-primary + up-to-2-cover design intentionally violates whenever a trigger fires — it only passes because no trigger fires inside its short deterministic window. A few smaller spec-deviation and robustness nits follow.

## Major

### 🟠 Existing presser-cap test asserts an invariant the feature intentionally breaks, `tests/test_player_ai_execution.gd:298`

**Problem**: `test_engine_caps_primary_presser_to_one_challenger_per_team` asserts `press_home <= 1` and `press_away <= 1` for every sampled AI tick. Under spec 0006, `_assign_pressing`/`_assign_cover` (src/sim/team_tactics.gd:194-324) legitimately produce 1 primary presser plus up to `press_support_cap` (2) cover pressers, and all three receive a `"press"` candidate in `UtilityAi._choose_off_ball` (src/sim/utility_ai.gd:335-365), so up to three players per team can legitimately show `intent == "press"` on the same tick.

**Why it matters**: The test only passes today because its ~300-tick window with the fixed seed never samples a tick where `pressing_trigger_active` is true (harbor intensity 3 can trigger; the ball never gets within `press_trigger_radius_m` of the defensive line plus a trap condition early in the match). Any tuning, seed, or window change that lands a sample on a triggered tick turns this into a deterministic failure, and meanwhile the suite gives false confidence that "one presser" is still the invariant.

**Suggested fix**: Update the test to match the new contract — e.g. assert at most `1 + press_support_cap` press intents per team, or better, expose/count `primary_presser_id` versus `cover_targets` membership via the engine's team contexts (or a debug hook) and assert exactly one primary plus `<= press_support_cap` cover pressers. Extend the sampling window or craft a state that forces a trigger so the cover path is actually exercised.

## Minor

### 🟡 Primary presser is assigned even when pressing is effectively disabled, `src/sim/team_tactics.gd:207-212`

**Problem**: `_assign_pressing` sets `context.primary_presser_id` for any `defend`/`transition` tick before checking `setup == null or setup.pressing_intensity < 3` and before any trigger evaluation. A team with `pressing_intensity = 1` still gets a designated presser every tick; the only thing stopping it from pressing is the `(5 - intensity) * PRESS_INTENSITY_PENALTY` score penalty in `UtilityAi` (src/sim/utility_ai.gd:339-349), which at intensity 1 is -16 against a base score around 30+.

**Why it matters**: AC-2 ties collective pressing to `pressing_intensity`; as written, intensity only dampens a score rather than gating the assignment, so "low block, no press" teams still produce a `press` candidate (and `player.intent == "press"` stats in AC-6 sampling) at a reduced rate. If that is the intended design it should be stated; otherwise gate `primary_presser_id` on `pressing_intensity >= 2` (or similar) so the context reflects the tactic.

**Suggested fix**: Either move the presser assignment below the intensity check (keeping a minimal intensity floor if a presser is always wanted), or document in the spec/code comment that intensity is a utility weight, not an assignment gate, and verify the AC-6 press-count separation still holds.

### 🟡 Third-man runs are gated on `attacking_width >= 2`, `src/sim/team_tactics.gd:340-351`

**Problem**: `_assign_attacking_runs` returns early when `setup.attacking_width < 2`, which suppresses `_assign_third_man` as well as `_assign_overlap`. AC-3 only conditions the overlap on `attacking_width >= 3`; the third-man run is specified for `CM`/`AM` slots with `get_forward` or `roam` and the value-sourcing table lists `attacking_width` as an input but does not state a hard cutoff for third-man runs.

**Why it matters**: A narrow-but-penetrative setup (`attacking_width = 1`) can never produce third-man support runs even with `get_forward`/`roam` slots, narrowing emergent behavior below what the spec describes.

**Suggested fix**: Apply the width gate only to `_assign_overlap`, or confirm with the spec author that `attacking_width >= 2` is the intended floor for all attacking runs and note it in the spec.

### 🟡 Defensive line mean is skewed by players missing from `dynamic_anchors`, `src/sim/team_tactics.gd:181-184`

**Problem**: `_assign_defensive_line` falls back to `Vector2.ZERO` for any `DEF` player without a `dynamic_anchors` entry (i.e. no brain). A single brain-less defender contributes `y = 0`, dragging `defensive_line_y` toward the opponent goal and enlarging the pressing trigger zone.

**Why it matters**: In the real engine every player has a brain, so this is latent — but `build_context` is a public API exercised directly by tests with synthetic states, and a missing-brain player silently corrupts a value that gates pressing rather than being skipped.

**Suggested fix**: Skip DEF players with no anchor entry (mirroring the `anchor_count` guard used for anchors), or fall back to `brain.anchor_position`/`player.position` like `_assign_overlap` does at lines 373-374.

## Nits

- ⚪ `src/sim/team_tactics_context.gd:23-35`, `TeamTacticsContext.reset()` is never called — the engine clears `_team_contexts` and `build_context` always returns a fresh instance.
- ⚪ `src/sim/team_tactics.gd:53`, "attack" phase treats any loose ball with `last_touch_team_id == team_id` as attack; the spec parenthetical scopes this to "while pass is in flight". Reasonable interpretation, but a deflection or parry with own last touch also counts — worth a comment.
- ⚪ `src/sim/team_tactics.gd:26-27`, `WIDE_SLOT_CODES`/`THIRD_MAN_SLOT_CODES` as `Array[String]` constants are fine, but `position_code not in WIDE_SLOT_CODES` relies on exact data strings; a schema-level enum check would be more robust (registry already validates duties, not position codes).
- ⚪ `tests/test_team_tactics.gd:43,49`, tests call the private `registry._validate_tuning` directly — acceptable in GDScript but couples tests to internals; a public validate entry point would be cleaner.

## Strengths

- Clean optional-parameter design: `team_context: TeamTacticsContext = null` preserves Spec-0005 behavior, verified by dedicated null-context assertions, and the `_defensive_anchor` drop is correctly bypassed only when a context exists (no double application, per AC-4).
- Determinism is handled carefully throughout: slot-order iteration, explicit `player_id` tie-breaks in `_pick_presser`/`_assign_cover`/`_assign_third_man`, and `sort_custom` with total ordering — no RNG anywhere in `src/sim/team_tactics*.gd`.
- `stay_back` precedence over `get_forward` is implemented in one place (`_shifted_anchor`) and consistently reused for overlap/third-man eligibility; unit tests cover the conflict case directly.
- Stamina gating matches AC-2 precisely (fresh-first, exhausted-only fallback) and is reinforced by a utility-level press-score penalty.
- AC-5 tuning is properly `DataRegistry`-validated with bounded scales and safe `from_dict` defaults; the two retuned presets genuinely become compact low blocks (`defensive_line = 2`, `mentality = 2`, `pressing_intensity = 2`) with conflicting slot flags cleaned.

## Test coverage

Good unit coverage of anchors, reset, pressing trigger/cap/exhaustion, overlap + third man + stay_back guardrail, awareness adherence scaling, passing-style and mentality biases, null-context fallback, same-seed replay, and a 6-seed multi-match separation suite satisfying AC-6/AC-7. Gaps: the presser-cap regression test encodes the outdated one-presser invariant (Major above); no test asserts `pressing_trigger_active` false-positives across phases or the `attacking_width < 2` third-man gate; the multi-seed test is heavy (~8 full matches) and was still running at review time — lint (`gdlint`) and `gdformat --check` pass on all touched files, and the headless boot check passes.
