# Automated Tests

## Overview

Contains the GUT (Godot Unit Test) suite that verifies determinism, fixed timestep simulation, layer boundaries, and scene integration headlessly.

## Key files

| File | Owns |
|---|---|
| `tests/test_scaffold.gd` | Smoke tests for `MatchRng` determinism, `MatchRunner` stepping, sim isolation, and main scene status |
| `.gutconfig.json` | GUT runner config (`res://tests/`, `test_` prefix, `.gd` suffix, auto exit) |
| `test-preferences.json` | Test framework settings read by workflow skills |

## Commands

```powershell
$godot = "C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . -s addons/gut/gut_cmdln.gd
```

## Conventions

- Name test scripts `test_<subject>.gd` extending `GutTest`, and prefix every test method with `test_`.
- Annotate test functions with `# covers: AC-N` comments when tracing spec acceptance criteria.
- Use `add_child_autofree(...)` when instantiating `Node` subclasses inside tests so GUT frees them after each test.
- Keep strict static typing in test files too; `project.godot` enforces `untyped_declaration=2` across non addon scripts.

## Gotchas

- GUT 9.6.1 prints a compatibility notice on Godot 4.7.2 (suggesting GUT 9.7.1), though all 10 current tests pass cleanly.
- `test_sim_scripts_have_no_presentation_dependencies` currently checks a hardcoded list of sim script paths; switch it to scan `res://src/sim/` before adding new simulation modules.

## Related specs

- [0001 Stack and Architecture Foundation](../docs/specs/0001-stack-and-architecture/index.md)

_Drafted by /audit from the repo, worth a quick human pass. Edit freely: once a line stops matching this draft, later runs treat it as curated and will flag rather than overwrite it._
