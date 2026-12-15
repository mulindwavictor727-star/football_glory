# Team Tactics and Collective Coordination Status

**Date**: 2026-12-15
**Status**: In Development (Changes Requested)
**Spec**: [0006 Team Tactics and Collective Coordination](../specs/0006-team-tactics-and-collective-coordination/index.md)

## Current State

The team tactics implementation exists as untracked files in the working tree. The core architecture is in place but changes were requested in code review before committing.

## Files Implemented (Untracked)

**Core tactics layer**:
- `src/sim/team_tactics.gd` - Builds transient TeamTacticsContext per team per 10 Hz AI tick, computes phase, dynamic anchors, pressing triggers, cover assignments, and overlap runs
- `src/sim/team_tactics_context.gd` - Transient RefCounted carrying team phase, dynamic anchors, pressing assignments, and overlap targets

**Tuning and data**:
- `src/data/match_tuning_data.gd` - Extended with six tactical coordination fields (tactical_line_step_m, tactical_width_step_scale, tactical_compactness_step_scale, press_trigger_radius_m, press_support_cap, overlap_lead_m)
- `data/tuning/match_tuning.json` - Tactical tuning values
- `data/tactics/iron_vale_442.json` - Tuned to compact low block preset
- `data/tactics/redwood_athletic_433.json` - Tuned preset

**Tests**:
- `tests/test_team_tactics.gd` - Unit tests for anchors, pressing, overlaps, awareness scaling, and multi seed separation

**Related simulation updates** (untracked):
- `src/sim/match_engine.gd` - Wired TeamTactics into _run_ai_tick
- `src/sim/utility_ai.gd` - Optional team_context parameter with Spec-0005 fallback
- `src/sim/player_perception.gd` - PerceptionFrame
- `src/sim/player_brain_state.gd` - PlayerBrainState
- `src/sim/player_fsm.gd` - PlayerFsm
- `src/sim/duel_resolver.gd` - DuelResolver
- `src/sim/ball_physics.gd` - BallPhysics
- `src/sim/match_flow.gd` - MatchFlow
- `src/sim/match_sides.gd` - MatchSides
- `src/sim/player_steer.gd` - PlayerSteer
- `src/sim/goalkeeper_logic.gd` - GoalkeeperLogic

## Review Findings (Changes Requested)

The implementation follows spec 0006 faithfully with deterministic computation and clean optional parameter design. The review identified one major issue and several minor items:

**Major**:
- Existing presser cap test in `tests/test_player_ai_execution.gd` asserts the pre-0006 invariant of at most one press intent per team per tick, which the new 1-primary + up-to-2-cover design intentionally violates. The test only passes because its fixed seed window never samples a triggered tick.

**Minor**:
- Primary presser is assigned even when pressing intensity is effectively disabled (intensity only dampens score rather than gating assignment)
- Third man runs are gated on attacking_width >= 2, though the spec only conditions overlaps on >= 3
- Defensive line mean calculation falls back to Vector2.ZERO for DEF players without dynamic anchors

**Nits**:
- TeamTacticsContext.reset() is never called (engine clears contexts instead)
- Attack phase treats any loose ball with last_touch_team_id == team_id as attack (deflections/parries also count)
- Position code checks rely on exact string matches rather than schema enums
- Tests call private registry._validate_tuning directly

## Strengths

- Clean optional parameter design preserves Spec-0005 behavior (verified by null context assertions)
- Determinism handled carefully (slot order iteration, explicit tie breaks, no RNG)
- stay_back precedence over get_forward implemented consistently
- Stamina gating matches AC-2 precisely
- AC-5 tuning properly DataRegistry validated with bounded scales
- Unit coverage good (anchors, pressing, overlaps, awareness, passing style, mentality biases, null context fallback, same seed replay, multi seed separation)

## Next Steps

1. Address the major test invariant issue (update test to match new 1-primary + up-to-2-cover contract)
2. Resolve minor items (presser gating, third man width gate, defensive line fallback)
3. Consider nit improvements (unused reset method, attack phase scope comment, position code enum validation)
4. Run full test suite including lint and format checks
5. Commit and merge to dev, then update CHANGELOG.md

## Completion Criteria

- All review items addressed
- Full test suite passes including multi seed tactical separation
- Files committed to dev branch
- CHANGELOG.md entry added for spec 0006 implementation
