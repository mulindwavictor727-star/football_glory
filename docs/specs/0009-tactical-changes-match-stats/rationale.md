# 0009. Tactical Changes and Match Stats (Rationale)

Companion decision record for [index.md](index.md).

## Context

Pre match squad selection and tactics are complete (spec 0008), and the headless simulation already runs full autonomous matches with team tactics, collective coordination, and essential set piece restarts (specs 0004, 0005, 0006, 0007). Data contracts for `SubstitutionCommand`, `TacticalChangeCommand`, `TeamMatchStatsData`, `PlayerMatchSummaryData`, and `MatchReportData` already exist in `src/data/`, and `MatchEngine` accumulates team level stats.

However, managers currently cannot intervene once kickoff happens, cannot replace fatigued players, cannot see live team statistics during play, and only see minimal score and basic summary lines at Full Time. The simulation also has no per player stat tracking or rating calculation, and `SaveRepository.save_match_report()` is not yet wired to the match screen.

The core constraints come from `AGENTS.md` and prior specs: `src/sim/` must remain strictly headless and deterministic, UI must never mutate simulation state directly, tactical setups must reuse existing controls and data models, and each team is limited to `5` substitutions per match.

## Options considered

### Option 1: Minimal sliders only live panel with instant swaps

Add a small floating overlay during play with only the 6 team tactical sliders and instant substitution swaps that happen immediately on click, plus basic Full Time stats without per player ratings or saved reports.

**Pros**:
- Smallest UI surface and fastest to implement.
- Immediate feedback when dragging a slider or clicking a substitute.

**Cons**:
- Does not let managers change formations, roles, duties, flags, or drag anchors mid match.
- Instant mid play player swaps feel unnatural and break continuity around the ball.
- Leaves `MatchReportData`, `PlayerMatchSummaryData`, and `SaveRepository.save_match_report()` unused.

### Option 2: Dedicated `MatchStatsTracker` and stoppage substitution queue with a paused `[Tactics | Subs | Stats]` drawer

Keep all validation, stoppage execution, Away AI fatigue subs, and per player stat/rating tracking inside `src/sim/` (using a small `MatchStatsTracker` helper inside `MatchEngine`), and add a slide over `[Tactics | Subs | Stats]` drawer in `MatchScreen` that auto pauses the match and drafts full tactical edits using the existing `TacticsPitchControl` and `ActionButton` components.

**Pros**:
- Reuses pre match tactical widgets and existing `src/data/` command and report classes without duplicating logic.
- Auto pausing and draft Apply/Cancel protect the simulation from half finished tactical edits.
- Queuing substitutions for ball out of play stoppages matches real football flow and keeps open play physics undisturbed.
- Separating `MatchStatsTracker` keeps `MatchEngine` focused on orchestration and easy to unit test.

**Cons**:
- Slightly larger initial build than a sliders only panel because stoppage execution and per player tracking touch both `MatchEngine` and `PlayerFsm`.
- Queued subs must handle edge cases cleanly (cancelling before stoppage, double queueing, and dropping cleanly at `full_time`).

### Option 3: Full second `SquadTacticsScreen` route swap during matches

Pause the match, navigate away from `MatchScreen` back to `SquadTacticsScreen` in an in match mode, and navigate back to `MatchScreen` on resume.

**Pros**:
- Gives the tactics editor the full desktop viewport without drawer constraints.

**Cons**:
- Breaks visual continuity by hiding the live match pitch completely during every quick tweak.
- Requires heavy mode branching inside `SquadTacticsScreen` and coordinator lifecycle plumbing between two active scenes.

## Rationale

Option 2 fits the project architecture and user intent best. The repository already invested in reusable `TacticsPitchControl`, `ActionButton` step pills, `SubstitutionCommand`, `TacticalChangeCommand`, and `MatchReportData` / `SaveRepository` primitives. Hosting a paused slide over drawer inside `MatchScreen` preserves visual continuity with the pitch while avoiding the scene swap complexity of Option 3.

Executing queued substitutions right before stoppage restarts (`throw_in`, `corner_kick`, `goal_kick`, goal kickoff reset, and `half_time`) balances football realism with simulation determinism: incoming players never pop into live ball duels mid tick, and `full_time` cleanly drops unexecuted queue entries. Pairing that with a small `MatchStatsTracker` helper keeps `MatchEngine` readable and ensures per player ratings and `MatchReportData` stay deterministic and testable without touching rendering.
