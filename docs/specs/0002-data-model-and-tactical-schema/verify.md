# Verification

## AC-1 and AC-2

- Load `res://data` through `DataRegistry.load_all`.
- Expect zero errors, three formations, four clubs, four default tactics, and tuning.
- Confirm every club has 18 players and every tactic has 11 unique starters and up to 7 bench players.

## AC-3

- Assign a striker player to GK and a goalkeeper player to an outfield slot.
- Build a match config and expect no lineup eligibility error.
- Compare primary kit colors. If normalized RGB Euclidean distance is below `0.35`, expect the away kit to be selected.

## AC-4

- Save a custom tactical setup under `user://tactics`.
- Reload it and confirm its ID, anchors, sliders, and `ext` data survive.
- Save a match report under `user://reports`.
- Reload it and confirm scores, stats, ratings, and key events survive.

## AC-5

- Clone a tactical setup, build a match config, then mutate the original setup.
- Confirm the match config setup remains unchanged.
- Set match substitutions used to `5` and expect a 6th substitution command to fail.

## AC-6

- Write invalid JSON under `user://tactics` and reload tactics.
- Expect the invalid file to be skipped with a structured warning.
- Repeat with a tactic or report whose `schema_version` differs from `1`.

## AC-7

- Run the GUT suite headlessly.
- Run the GDScript linter and formatter checks.
- Scan `src/sim` and `src/data` and confirm none reference presentation or addon APIs.

## Value sourcing

- Confirm built in values come from `data/tuning`, `data/formations`, `data/clubs`, and `data/tactics`.
- Confirm kit clash uses the two club home kit primary colors and tuning threshold.
- Confirm slot anchors use the tactical custom anchor only when `has_custom_anchor` is true.
- Confirm match reports contain only aggregated stats and selected key events.
