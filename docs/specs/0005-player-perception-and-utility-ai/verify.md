# Verify: Player Perception and Utility AI · spec 0005 · updated 2026-12-13

_Steps derived from spec 0005 acceptance criteria. `/check verify` runs these; `/test` locks the durable ones._

## Commands

- [x] `& $godot --headless --path . -s addons/gut/gut_cmdln.gd` → all 65 tests pass including `test_player_ai.gd` perception, utility AI, duel, save, stamina, and seeded balance cases → AC-1 through AC-8
- [x] `python -m gdtoolkit.linter src tests tools` → no problems found → AC-8
- [x] `python -m gdtoolkit.formatter --check src tests tools` → all files unchanged → AC-8
- [x] `& $godot --headless --path . --quit-after 3` → clean boot with no script errors → AC-8
- [x] `& $godot --headless --path . -s tools/match_probe.gd` → seeded matches 11/22/33/2026 finish `full_time` with goals 9/3/1/5, shots 30/24/16/9, pass completion 74 to 83%, possession 34 to 66%, no deadlocks → AC-7

## Behavioral spot checks (seeded headless or pitch watch)

- [x] Opponent inside the forward vision cone registers in `frame.visible_opponents`; opponent behind the player beyond `awareness_radius_m` does not; `known_ball_pos` keeps last seen position plus velocity lead and decays after `memory_decay_sec` → AC-1
- [x] Carrier inside `SHOOT_RANGE_M` with high `shooting` picks `shoot`; pressured carrier with an open teammate picks `pass`; intents do not flip every 10 Hz tick (hysteresis + commit cooldown) → AC-2
- [x] Out of possession only one `press` challenger per team closes on the ball; other defenders show `mark`, `support`, or `hold_shape` and teams keep formation shape → AC-3
- [x] Successful tackle transfers `ball.owner_player_id`, increments `tackles`, and staggers the carrier for `stagger_cooldown_ticks`; sprinting states drain `stamina` and `hold_shape` recovers it → AC-4
- [x] Shot entering `gk_save_reach_m` at speed resolves `catch` or `parry` via `reflexes`/`handling`; only one save attempt per ball flight; `saves` stat increments → AC-5
- [x] `MatchTuningData` loads every new field from `match_tuning.json` with `DataRegistry` range validation; `PlayerMatchData.intent` and `target_position` round trip through `to_dict`/`from_dict` → AC-6
- [x] Same seed twice produces identical `MatchStateData`; boosted home attributes measurably change pass completion, shot conversion, or tackles vs baseline → AC-7

## Value sourcing spot checks

- [x] Raise a player's `vision` attribute → their visible teammate/opponent count and `vision_range` grow from `vision_range_base_m` toward `vision_range_max_m` → PerceptionFrame row
- [x] Raise `tackling`/`strength` on the challenger → duel win probability and `tackles` stat rise; raise carrier `dribbling`/`composure` → it falls → Tackle duel row
- [x] Raise GK `reflexes`/`handling` → `saves` count rises and goals conceded falls; shots arriving below `MIN_SHOT_SPEED_MPS` are not save attempted → Goalkeeper save row
- [x] Raise `stamina`/`pace` → sprint speed and time to drain `stamina` improve; low `stamina` visibly slows `player_chase_speed_mps` → Stamina row
- [x] Confirm `PlayerMatchData.intent` and `target_position` on the snapshot mirror the brain's current intent each tick (used by the future debug overlay) → Debug snapshot row

## Acceptance-criteria coverage

- AC-1 covered by the perception GUT tests and behavioral spot check 1
- AC-2 covered by the utility AI GUT tests (shoot preference, pressured pass, hysteresis) and spot check 2
- AC-3 covered by the primary presser cap GUT test and spot check 3
- AC-4 covered by the FSM tackle and stamina GUT tests and spot check 4
- AC-5 covered by the duel resolver GK save GUT test and spot check 5
- AC-6 covered by the tuning/snapshot round trip GUT test and spot check 6
- AC-7 covered by `test_seeded_match_balance_and_attribute_contrast`, the determinism test, and the probe command step
- AC-8 covered by the command steps
