# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Added a shared visual system with responsive layouts, club color themes, readable player tokens, keyboard controls, and a gallery for checking the interface (see spec 0003).
- Added a deterministic 11v11 headless match engine and live vertical 2D pitch with kickoff, goals, the match clock, half time, full time, speed controls, and match statistics (see spec 0004).
- Added player perception and Utility AI with vision based awareness, short term memory, attribute and personality driven decisions, hysteresis, pressing limits, duels, goalkeeper saves, stamina, and debug intent snapshots (see spec 0005).
- Added team tactics and collective coordination connecting formation anchors, tactical sliders, and player instructions to dynamic spacing, pressing triggers, lane cover, wide overlaps, and third man runs (see spec 0006).
- Added autonomous set piece restarts for throw ins, corners, and goal kicks with out of play detection, role aware restart shapes, setup timeout safeguards, and live scoreboard phase labels (see spec 0007).
- Added a pre match squad selection and tactics screen for picking home and away clubs, an optional match seed, swapping starters, bench, and reserves, switching formation presets, dragging outfield slot anchors on a vertical tactics pitch, tuning six team sliders plus per slot roles and instructions, and saving, loading, and deleting named custom setups locally (see spec 0008).

### Changed
- Changed the app to boot into the squad selection and tactics screen instead of jumping straight into a match, with Kickoff launching `MatchScreen` and Back to Tactics returning with your session setup intact (see spec 0008).
