# Verify: multi language localization · spec 0012 · updated 2026-12-23
_Steps derived from spec 0012 acceptance criteria. `/check verify` runs these; `/test` locks the durable ones._

## UI / manual
- [x] Launch on a fresh install with no `user://settings/locale_settings.json` and Spanish OS locale → selects `es`; other OS locales default to `en` → AC-1
- [x] Switch to `Español` on `SquadTacticsScreen`, relaunch → restores `es`; switch back to `English` on a Spanish OS → saved `en` overrides OS detection → AC-2, AC-4
- [x] Write corrupt JSON, wrong `schema_version`, or `"xx"` to `user://settings/locale_settings.json` → logs a warning and falls back cleanly to `en` → AC-2, AC-5
- [x] Switch language on `SquadTacticsView` and `MatchScreen` → active UI chrome (`SquadTacticsView`, `MatchScreen`, `MatchDrawer`, `DesignGallery`) updates live without restarting while club names, player names, custom setup names, and raw backend errors stay untranslated → AC-3, AC-4, AC-5
- [ ] Call `LocaleManager.translate()` with a missing key and with a parameter value containing `{other}` → falls back to `en`, warns once per missing key, returns raw key, and leaves unknown `{placeholder}` tokens literal → AC-5
- [ ] Inspect `SquadTacticsView` in `Español` at `1280x720` and `800x720` → `MatchBar` wraps cleanly without clipping or overlap and narrow interactive buttons keep `44px` minimum height → AC-6

## Commands
- [x] `& $godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_localization.gd -gexit` → verifies CSV integrity (no BOM, LF endings, `keys,en,es` header, 3 columns, matching `{placeholder}` token sets), OS detection override, atomic round trip and corrupt file recovery, fallback, live switching, layout bounds, and zero `TranslationServer`, `LocaleManager`, or `\btr\s*\(` references in `src/sim/` and `src/data/` → AC-7
- [x] `python -m gdtoolkit.linter src tests` → exits 0 with no problems → AC-7
- [x] `python -m gdtoolkit.formatter --check src tests` → exits 0 with no reformats needed → AC-7
- [x] `& $godot --headless --path . --quit-after 3` → exits 0 cleanly → AC-7

## Acceptance-criteria coverage
- AC-1 covered by fresh install OS detection check · AC-2 covered by persistence, override, and corrupt file checks · AC-3 covered by live UI chrome and data exclusion check · AC-4 covered by runtime switcher check · AC-5 covered by fallback, warning once, and single pass param checks · AC-6 covered by `1280x720` and `800x720` layout check · AC-7 covered by GUT, lint, format, and headless boot commands
