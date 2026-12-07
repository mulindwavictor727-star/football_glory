# 0001. Stack and Architecture Foundation: Rationale

## Context

Football Glory is a 2D top down football management simulation where the human acts strictly as manager while 22 autonomous players execute the match (`about.md`, `AGENTS.md`). A `project.godot` file already exists targeting Godot 4.7 with the `Mobile` renderer, `canvas_items` window scaling, `Assets/`, and two editor plugins (`addons/godot_ai` and `addons/ziva_agent`). However, no game code exists yet and `AGENTS.md` still marks the language, folder layout, and build or test commands as undecided.

Several technical forces from `AGENTS.md` and `docs/scope/scope.md` shape this decision:
1. **Simulation decoupled from rendering**: Matches must run both visually on a 2D pitch (with `1x`, `2x`, `4x` speed controls over a 10 to 12 minute target match) and completely headless at accelerated speeds for testing and AI balancing.
2. **Deterministic seeded replay**: Matches must reproduce identically from a seed so bugs and AI behavior can be debugged and verified across runs.
3. **Budgeted 22 agent AI**: All 22 footballers evaluate perception, Utility AI scores, and state machines continually without frame drops or external LLM calls.
4. **Desktop first, mobile ready**: The first release targets desktop while keeping layouts and export footprint clean for future mobile builds.

Without settling the language, simulation boundary, physics model, RNG approach, and folder conventions up front, early code risks coupling match math to Godot `Node2D` rendering or engine `Physics2D`, breaking headless execution and determinism.

## Options considered

### Option 1: Typed GDScript with a headless Godot Node simulation tree and custom 2D kinematics

Uses Godot 4.7 with strict typed GDScript, keeping simulation logic inside non visual `Node` classes (`src/sim/`) stepped by an explicit fixed timestep loop (30 Hz kinematics, 10 Hz AI) with custom 2D math and isolated `RandomNumberGenerator` streams, JSON configs, `.tres` resources, and GUT headless tests (basis: `project.godot`, `AGENTS.md`).

**Pros**:
- Fits the existing Godot 4.7 `project.godot` and `Mobile` renderer with zero extra runtime SDKs.
- Keeps simulation organized in familiar Godot `Node` composition while custom 2D math and explicit tick stepping preserve determinism and headless acceleration.
- GUT integrates natively for headless unit and match tests.

**Cons**:
- Requires strict code review discipline to prevent visual `Node2D` or `_process` frame delta dependencies from sneaking into `src/sim/`.
- Custom 2D ball and player kinematics must be implemented and tested from scratch rather than delegating to engine physics.

### Option 2: Typed GDScript with pure RefCounted simulation objects and custom 2D kinematics

Same Godot 4.7, GDScript, custom kinematics, JSON, and GUT stack, except `src/sim/` uses pure `RefCounted` GDScript classes with zero `Node` inheritance, connected to a thin adapter `Node` for rendering and UI (basis: Godot Engine Official Docs).

**Pros**:
- Enforces the strictest possible engine isolation at compile time (simulation scripts cannot access scene trees or node lifecycle hooks).
- Lowest memory and node creation overhead for large headless sweeps.

**Cons**:
- Gives up Godot inspector visibility, child node hierarchy, and signal wiring inside the simulation tree itself, which the engineer chose to keep.

### Option 3: Godot .NET (C#) core with Godot Node views

Moves the project to Godot 4.7 `.NET`, writing simulation and AI in C# with a pure C# domain project tested via xUnit or NUnit and thin Godot view bindings (basis: `AGENTS.md`).

**Pros**:
- Fastest raw CPU throughput for heavy numeric loops and batch simulations, plus strong IDE refactoring and standard `.NET` test tooling.
- Clean physical boundary between a `.csproj` simulation library and Godot scenes.

**Cons**:
- Requires switching from the standard Godot 4.7 setup in `project.godot`, installing the `.NET` SDK for headless runs, and managing larger binary sizes and stricter AOT limits for future mobile exports.

### Option 4: Typed GDScript using Godot Physics2D scene nodes

Builds players and the ball directly as `CharacterBody2D` and `RigidBody2D` nodes inside a standard Godot 2D scene, relying on `_physics_process` and `Engine.time_scale` for speed controls (basis: Godot Engine Official Docs).

**Pros**:
- Fastest initial prototype with built in collision shapes, bounce, and `move_and_slide` physics.

**Cons**:
- Engine physics is not strictly deterministic across platforms or speed scales, and tying simulation to `Engine.time_scale` and scene frames prevents maximum speed headless batch execution (conflicts with `AGENTS.md`).

## Rationale

Option 1 satisfies every force in Context without introducing external runtime complexity. Keeping GDScript with strict static typing aligns with the existing `project.godot` (`Mobile` renderer, `canvas_items` stretch) and keeps future mobile builds lightweight. Writing custom 2D kinematics inside an explicit fixed step loop (30 Hz kinematics, 10 Hz Utility AI) solves the core determinism and headless acceleration requirements that Option 4 violates, while isolated `RandomNumberGenerator` (PCG32) sub streams prevent seed drift between subsystems.

Note on simulation structure: Option 2 (pure `RefCounted` classes) offers stronger structural enforcement against scene tree coupling. However, you chose a headless Godot `Node` tree so simulation entities remain inspectable inside Godot's tree model. That works cleanly as long as `src/sim/` honors the boundary rules in `index.md` (no `Node2D` or `Control` imports, and stepping exclusively via `step_tick(fixed_dt)` rather than `_process`).

Choosing JSON for clubs, formations, tactics, tuning, and saves alongside `.tres` for Godot visual and audio resources gives human readable diffs for balancing data while keeping engine assets native. Pairing GUT headless testing with the GDScript Formatter editor plugin gives reliable verification without requiring Python or `.NET` toolchains on every machine.

## Landscape scan

Summary from the Stage (c) Godot 4.x tool landscape check:
- **Scripting**: GDScript runs natively in standard Godot 4.7 headless builds and mobile exports with small binaries; C# (.NET 8/9) gives faster tight loops at the cost of `.NET` SDK setup and mobile AOT limits (basis: Godot Engine Official Docs).
- **Determinism**: Godot `RandomNumberGenerator` uses PCG32 (`seed` and `state`), which is reproducible for a given Godot version when subsystems avoid shared timestamp seeded instances, whereas built in 2D physics engines are not strictly cross architecture deterministic (basis: Godot Engine Official Docs).
- **Testing**: GUT (`bitwes/Gut`) and GdUnit4 (`MikeSchulze/gdUnit4`) are the two primary Godot 4 headless CLI test frameworks; GUT has the lighter addon footprint for pure GDScript suites (basis: GUT GitHub Repository, GdUnit4 GitHub Repository).
- **Linting and formatting**: `gdtoolkit` (`gdlint`/`gdformat`) provides CLI linting via Python, while the GDScript Formatter editor plugin provides in editor formatting with no Python prerequisite (basis: gdtoolkit GitHub Repository, Godot GDScript Style Guide).

## References

**Project sources**:
- `AGENTS.md`: Simulation first, modular architecture, headless acceleration, deterministic seeded randomness, and no runtime LLM rules.
- `docs/scope/scope.md`: Feature 1 scope, Tracer Bullet approach, desktop first release with future mobile layout readiness.
- `about.md`: Autonomous 22 player vision and 10 to 12 minute target match duration.
- `project.godot`: Existing Godot 4.7 `Mobile` renderer, `canvas_items` stretch settings, and `addons/godot_ai` plugin configuration.

**Practices & standards**:
- Fixed timestep simulation loop (explicit `step_tick` accumulator decoupled from render framerate).
- Deterministic PCG32 sub stream seeding (single master match seed deriving independent RNG streams per subsystem).
- Decoupled simulation and presentation layers (simulation emits state snapshots and events; UI never owns match rules).

**Links** (verified during Stage (c) landscape and tool discovery checks):
- Godot Engine Official Docs: https://docs.godotengine.org/
- Godot GDScript Style Guide: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html
- GUT GitHub Repository: https://github.com/bitwes/Gut
- GdUnit4 GitHub Repository: https://github.com/MikeSchulze/gdUnit4
- gdtoolkit GitHub Repository: https://github.com/Scony/gdtoolkit
- godot-gdscript skill: https://skills.sh/gamedev-skills/awesome-gamedev-agent-skills/godot-gdscript
- godot-gdscript-patterns skill: https://skills.sh/wshobson/agents/godot-gdscript-patterns
- godot-nodes-scenes skill: https://skills.sh/gamedev-skills/awesome-gamedev-agent-skills/godot-nodes-scenes
- godot-ui-control skill: https://skills.sh/gamedev-skills/awesome-gamedev-agent-skills/godot-ui-control
- godot-signals-groups skill: https://skills.sh/gamedev-skills/awesome-gamedev-agent-skills/godot-signals-groups
- godot-gdscript-headless-testing skill: https://skills.sh/gamedev-skills/awesome-gamedev-agent-skills/godot-gdscript-headless-testing
- godot-testing skill: https://skills.sh/affaan-m/ecc/godot-testing
