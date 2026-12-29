---
paths:
  - "**/*.{tscn,tres,uid}"
  - "/project.godot"
---

# Scene, resource and project file rules

From Godot 4.8's TSCN file format and project settings pages, and Godot's "UID changes coming to Godot 4.4" article.

## Prefer the editor

- Make scene and project settings changes in the Godot editor when one is open. Hand-edit only small, exact changes.
- After any hand edit: run the import command (`AGENTS.md`) and read its output for `ERROR`. Open the scene once in the editor when one is available.

## `.tscn` and `.tres`

- Keep the header as it is: `[gd_scene format=3 uid="uid://…"]` (or `gd_resource`). Don't add `load_steps` (deprecated since 4.6). Keep each node's `unique_id`.
- Section order: `ext_resource`, `sub_resource`, `node`, `connection`. A `sub_resource` comes before its first use.
- Each `id` is unique within its kind; references use `ExtResource("id")` and `SubResource("id")`.
- `parent` paths are relative to the root and leave out its name: direct children use `parent="."`, deeper ones `parent="Body/Head"`. The root has no `parent`.
- Comments and properties set to their default value disappear on the next editor save: don't rely on them.

## UIDs

- Never write or change a `uid://` value by hand; Godot makes them. A new `ext_resource` may give only `path` and let the editor add the UID on save.
- A script's `.uid` file (`player.gd.uid`) moves, renames and is deleted with its script, and is always committed. Without it a clone falls back to paths, with warnings.
- Build scenes and resources in the editor, or with a temporary editor plugin in a copy of the project (`--headless --editor`); saving from a `--headless --script` run drops their `uid`.

## `project.godot`

- Use Project Settings in the editor when possible. A setting missing from the file means its default value, so a hand edit writes both the setting name and the value.
- Keep a `.mobile` override next to its setting (`renderer/rendering_method` and `renderer/rendering_method.mobile`).
- Input map, autoloads, renderer and physics engine are hard to undo: change them only after an ADR (`docs/adr/`).
- Don't add settings the editor doesn't offer; run the import command after any hand edit.
