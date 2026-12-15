# 0006. Team Tactics and Collective Coordination (Rationale)

## Context

Spec 0002 established `TacticalSetupData` with six team sliders (`mentality`, `passing_style`, `attacking_width`, `pressing_intensity`, `defensive_line`, `compactness`) and eleven `TacticalSlotData` entries (`duty`, `stay_back`, `get_forward`, `press_more`, `roam`). Spec 0005 implemented individual player perception, Utility AI action scoring, and an execution state machine with a single primary presser cap per team.

Today, however, `UtilityAi` and `MatchEngine` only use static formation anchors and individual player attributes. Changing a team's mentality, defensive line, width, compactness, pressing intensity, or slot instructions does not shift the collective block, trigger coordinated pressing traps, or create overlapping runs. Without connecting team tactics to collective behavior, the core manager fantasy (winning or losing through tactical choices) cannot be observed or tested.

## Options considered

### Option 1: Fix in place inside `UtilityAi`

Compute dynamic anchor shifts, pressing triggers, and overlap targets directly inside `UtilityAi._choose_off_ball` and `UtilityAi._choose_on_ball` for each player independently, without introducing a team level helper.

**Pros**:
- Zero new classes in `src/sim/` and no signature changes to `UtilityAi.choose_action`.
- Smallest initial diff for simple slider scaling.

**Cons**:
- Forces each of the 11 players to recompute team wide state (ball zone, defensive line height, pressing triggers, and overlap eligibility) redundantly 11 times per tick.
- Makes coordinated assignments (such as capping cover pressers at 2 or picking one overlap runner) fragile and prone to race conditions across loop order.

### Option 2: Dedicated `TeamTactics` and `TeamTacticsContext` helpers alongside `UtilityAi`

Add a focused `TeamTactics` helper in `src/sim/` that builds one transient `TeamTacticsContext` per team at the start of each 10 Hz AI tick, then pass that context as an optional parameter into `UtilityAi.choose_action`.

**Pros**:
- Computes team phase, dynamic anchors, pressing triggers, cover assignments, and overlap runners once per team per AI tick in deterministic slot order.
- Keeps individual action scoring cleanly separated in `UtilityAi` and preserves backward compatibility with existing unit tests via `team_context = null`.

**Cons**:
- Introduces two new `RefCounted` scripts in `src/sim/` (`TeamTactics` and `TeamTacticsContext`) and six new fields in `MatchTuningData`.

### Option 3: Replace `UtilityAi` with a centralized team planner

Replace individual `UtilityAi` scoring with a centralized team coach algorithm that assigns exact actions and movement vectors to all 11 players from the top down.

**Pros**:
- Guarantees rigid geometric shapes and zero conflicting runs.

**Cons**:
- Violates the project principle in `AGENTS.md` that behavior must emerge from individual perception, attributes, and mentality rather than centralized scripts.
- Discards the working `UtilityAi` and `PlayerBrainState` architecture from Spec 0005.

## Rationale

Option 2 fits the existing `src/sim/` architecture and project principles best. Spec 0005 already proved that small, single purpose `RefCounted` helpers (`PlayerPerception`, `UtilityAi`, `PlayerFsm`, `DuelResolver`) keep `MatchEngine` readable and deterministic. Computing a transient `TeamTacticsContext` once per team per 10 Hz tick avoids redundant per player team math, guarantees clean coordination caps (1 primary presser, up to 2 cover pressers, 1 overlap runner), and still lets each player's `UtilityAi` weigh attributes, personality, and stamina before committing. Keeping `team_context` optional protects existing Spec 0005 tests from churn, while adding six tactical tuning fields to `MatchTuningData` keeps balance adjustments data driven.

## Migration plan

**Strategy**: strangler (additive optional parameter on `UtilityAi.choose_action` with fallback to Spec 0005 behavior when `team_context` is `null`).
**Phases**:
1. Add tactical tuning fields with safe defaults to `MatchTuningData` and `data/tuning/match_tuning.json`.
2. Add `TeamTactics` and `TeamTacticsContext`, wire them into `MatchEngine._run_ai_tick()`, and verify existing `tests/test_player_ai.gd` passes alongside new `tests/test_team_tactics.gd`.
**Rollback**: Pass `null` for `team_context` in `MatchEngine._run_ai_tick()` to revert immediately to Spec 0005 behavior.
**Risks**: Overly aggressive pressing or high defensive line multipliers could exhaust players early or cause counter attack goals; mitigated by stamina press dampening and multi seed balance verification.
