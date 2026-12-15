# 0005. Rationale: Player Perception and Utility AI

## Context

Spec 0004 delivered a working 11v11 headless simulation and 2D pitch view using placeholder steering (`PlayerSteer`), where the closest outfielder chases the ball and kicks it straight toward goal while everyone else returns to a static anchor. That proved the 30 Hz simulation and 10 Hz AI loop, but it leaves all 11 `OutfieldAttrsData` attributes, 3 `GoalkeeperAttrsData` attributes, and 7 `PersonalityData` traits unused.

To fulfill the core promise in `AGENTS.md` ("Behaviour must emerge from situation plus individual traits plus tactics, never from fixed scripts"), every footballer needs limited environmental perception, a Utility AI decision layer, and an execution state machine. At the same time, the simulation must stay strictly deterministic under `MatchRng`, run fast enough for 22 simultaneous agents at 10 Hz AI ticks, and leave clean extension points for Feature 7 (team tactics) and Feature 11 (AI debug overlay).

## Options considered

### Option 1: Modular perception, Utility AI, FSM, and duel helpers in `src/sim/` with lightweight snapshot hooks

Split player intelligence into four single purpose `RefCounted` classes (`PlayerPerception`, `UtilityAi`, `PlayerFsm`, `DuelResolver`) orchestrated by `MatchEngine`, keep 30 Hz movement and stamina in `PlayerSteer` and `GoalkeeperLogic`, store private perception memory in `PlayerBrainState`, and expose only `intent` and `target_position` on `PlayerMatchData`.

**Pros**:
- Keeps each simulation script small, testable in isolation, and aligned with `AGENTS.md` modularity rules.
- Separates Intelligence (`PlayerPerception` + `UtilityAi`), Ability (`PlayerSteer` + `DuelResolver`), and Mentality (`PersonalityData` biases) cleanly.
- Keeps 30 Hz `MatchStateData` snapshots lean while preparing Feature 11 debug hooks.

**Cons**:
- Adds four new `RefCounted` scripts and a small `PlayerBrainState` dictionary inside `MatchEngine`.
- Requires careful deterministic iteration order across `PlayerPerception`, `UtilityAi`, and `DuelResolver`.

### Option 2: Expand `PlayerSteer` directly with perception, scoring, and FSM logic

Add vision checks, utility scoring, duel resolution, and stamina directly inside `src/sim/player_steer.gd`.

**Pros**:
- Fewer files to manage in `src/sim/`.
- No new helper wiring inside `MatchEngine`.

**Cons**:
- Mixes 10 Hz decision scoring with 30 Hz kinematic steering in one large file.
- Harder to unit test perception or duel math without running full movement loops.

### Option 3: Full pitch global knowledge with noise and stateless argmax scoring

Let every player read all 21 other positions with `vision` based noise, and pick the highest Utility AI score every 10 Hz tick with no hysteresis or presser cap.

**Pros**:
- Simplest perception code with no memory decay state to reset.
- Fewer tuning fields in `MatchTuningData`.

**Cons**:
- Players react to events directly behind them, weakening facing direction and blindside runs.
- Stateless argmax and uncapped pressing cause visible action jitter and ball swarming.

## Rationale

Option 1 fits the constraints of `AGENTS.md` and `src/sim/AGENTS.md` best. Separating `PlayerPerception`, `UtilityAi`, `PlayerFsm`, and `DuelResolver` enforces the three way split between Intelligence, Ability, and Mentality while keeping `PlayerSteer` focused on 30 Hz kinematics and stamina. Using a forward vision cone, close 360 degree awareness bubble, and short memory decay makes `vision` and facing direction meaningful without expensive raycasts, and capping primary ball pressing plus adding hysteresis prevents swarming and jitter across 10 Hz ticks.
