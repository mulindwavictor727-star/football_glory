# Verify: Headless Match Engine and 2D Pitch · spec 0004 · updated 2026-12-13

_Steps derived from spec 0004 acceptance criteria. `/check verify` runs these; `/test` locks the durable ones._

## UI / manual

- [ ] Run the project (`scenes/main.tscn`) → a live vertical 2D pitch boots between two built in clubs with scoreboard, clock, phase label, and speed controls visible → AC-7
- [ ] Press `Space` and `1` through `4` → match pauses and speeds change between 1x, 2x, 3x, 4x with the active button highlighted → AC-7
- [ ] Click `Swap Club`, change the seed field and press Enter, click `Restart` → a new match starts with the swapped pairing and chosen seed → AC-7
- [ ] Play through to half time → `HALF TIME` overlay appears with `Continue`; clicking it resumes into the second half with teams switched ends → AC-1, AC-7
- [ ] Play to full time → `FULL TIME` overlay shows score, possession, shots, and passes; `Replay Same Seed` reproduces the identical match → AC-1, AC-2, AC-7
- [ ] Watch a goal → `GOAL!` banner appears and kickoff resets after about 2 seconds → AC-1, AC-7
- [ ] Resize the window → pitch markings and all 22 tokens stay fitted inside the viewport without distortion → AC-6

## Commands

- [x] `& $godot --headless --path . -s addons/gut/gut_cmdln.gd` → all tests pass including `test_match_engine.gd` phase, determinism, physics, and `PitchView` binding cases → AC-1 through AC-8
- [x] `python -m gdtoolkit.linter src tests` → no problems found → AC-8
- [x] `python -m gdtoolkit.formatter --check src tests` → all files unchanged → AC-8
- [x] `& $godot --headless --path . --quit-after 3` → clean boot with no script errors → AC-8

## Value sourcing spot checks

- [ ] Clock `MM:SS` resets to `00:00` after half time `Continue` and counts up through the second half → AC-1
- [ ] Score increments only for the team attacking the goal the ball crossed (`Y < 0` top, `Y > 105` bottom in the relevant half) → AC-3
- [ ] Ball rebounds elastically off touchlines and non goal endlines instead of leaving the pitch → AC-3
- [ ] Player tokens show kit colors, shirt numbers, and role badges matching each club's resolved kit → AC-6
- [ ] Two runs with the same seed produce the same scoreline and event sequence (replay via `Replay Same Seed`) → AC-2

## Acceptance-criteria coverage

- AC-1 covered by steps 1, 4, 5, 6 and the GUT full match test
- AC-2 covered by steps 5 and the determinism test plus value sourcing replay check
- AC-3 covered by the GUT physics tests and boundary spot check
- AC-4 covered by the GUT steering and goalkeeper tests
- AC-5 covered by the sim boundary scan test in `test_scaffold.gd`
- AC-6 covered by step 7 and the `PitchView` binding test
- AC-7 covered by steps 1 through 6
- AC-8 covered by the command steps
