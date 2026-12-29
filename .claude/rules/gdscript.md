---
paths:
  - "**/*.gd"
---

# GDScript rules

From Godot 4.8's GDScript style guide, static typing, scene organization, autoloads and resources pages (docs.godotengine.org/en/4.8).

## Static types everywhere

- Type every variable, parameter and return: `var speed: float = 4.0`, `func hit(amount: int) -> void:`. Untyped code fails the parse check (`untyped_declaration` is Error in `project.godot`).
- `:=` only when the right side names the type: `var dir := Vector2.ZERO`, `var timer := Timer.new()`. Otherwise write the type.
- Typed collections: `Array[Enemy]`, `Dictionary[StringName, int]`.
- `get_node()` / `$Path` results get an explicit type or a cast: `@onready var sprite: Sprite2D = $Sprite2D`.
- Why: typed code runs on optimized opcodes and catches mistakes at parse time instead of on a player's device.

## Naming and order

- snake_case for files, functions, variables and signals; PascalCase for `class_name`, nodes and enum names; CONSTANT_CASE for constants and enum members; `_` prefix for private members and virtual overrides.
- Signals in the past tense: `health_changed`, `door_opened`.
- Tabs for indentation.
- Order in a script: `@tool`/`@icon`, `class_name`, `extends`, doc comment, signals, enums, constants, static variables, `@export` variables, other variables, `@onready` variables, `_static_init()`, static methods, virtual overrides (`_init`, `_enter_tree`, `_ready`, `_process`, `_physics_process`, others), overridden custom methods, other methods, inner classes. Public before private within each group.

## Signals up, calls down

- A node calls methods on its children and listens to their signals; it never reaches up to its parent or across to siblings. Siblings talk through their common parent.
- Signals report what happened ("respond" to behaviour); they don't command other nodes.
- Design scenes to work alone: dependencies come in from the parent (exported properties, a setup method), not from absolute node paths.
- Connect in code with callables (`button.pressed.connect(_on_button_pressed)`); a connection to an object that outlives this node is disconnected in `_exit_tree()`.

## Few autoloads

- An autoload only for a system that owns its own data and doesn't change other systems' data (save, audio bus, scene change).
- Shared helpers are `static func` on a `class_name` script, not an autoload.
- A new autoload changes the autoload structure, which is hard to undo: it needs an ADR first.
- Reach an autoload through a typed reference, `@onready var _settings: GameSettings = get_node(^"/root/Settings")`, never by its bare name: the parse check doesn't know autoloads and fails.

## Tuning values in `Resource` files

- Speeds, damage, timings, cooldowns, curves: in a custom `Resource` (`class_name PlayerTuning extends Resource` with `@export` fields), saved as `.tres` and exported on the node. Never literals in code.
- A loaded resource is shared by everyone who loads it: `duplicate()` it before changing it for one instance.
- Constants that never change for design reasons (math, enum sizes) can stay `const`.

## Searching code

- Grep with `glob: "*.gd"` for scripts; add `*.tscn` when tracing signal connections and node paths. Never search `.godot/` (cache).
