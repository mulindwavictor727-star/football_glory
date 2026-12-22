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
- Added an in match slide over drawer with Tactics, Subs, and Stats tabs that pauses play while open, lets you edit team sliders, formation presets, slot roles, duties, flags, and anchors with Apply or Cancel, and queues up to five substitutions per team that execute at the next ball out of play stoppage, while the Away team makes simple fatigue substitutions after minute 60 (see spec 0009).
- Added live team statistics during play, expanded full time team stats including substitutions used and set piece counts, per player match ratings from 1.0 to 10.0 with minutes played, and a Save Report button that writes match reports locally (see spec 0009).
- Added live match audio with referee whistles on phase changes and restarts, throttled ball kick cues, a looping crowd bed, and goal cheers that respect pause, match speed, a mute toggle, and a master volume slider saved locally (see spec 0011).
- Added automatic goal highlight replays recorded from an 8 second pre roll and 2 second post roll ring buffer holding up to 20 clips per match, with an immediate replay after each goal plus a Highlights picker offering Play/Pause, 0.5x/1x speed, Skip to Live, and Esc exit controls (see spec 0011).
- Added English and Spanish localization for the manager interface using a shared translation catalog, with first launch operating system language detection, a live language switcher on the squad tactics and match screens that updates without restarting, your choice saved between sessions, English fallback for missing keys, and layout checks so longer Spanish strings wrap without clipping (see spec 0012).

### Changed
- Changed the app to boot into the squad selection and tactics screen instead of jumping straight into a match, with Kickoff launching `MatchScreen` and Back to Tactics returning with your session setup intact (see spec 0008).
- Changed the match bar back button label from Tactics to Squad and widened the Full Time overlay into a scrollable panel holding the expanded stats and the per player ratings table (see spec 0009).
