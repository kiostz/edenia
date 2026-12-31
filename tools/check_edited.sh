#!/bin/bash
# Claude Code runs this after each edit (PostToolUse hook, .claude/settings.json). It checks the
# edited .gd file with check_rules.gd and gives Claude what it finds. All rules are in there.

input=$(cat)
# Most edits are other files: leave before starting Godot.
printf '%s' "$input" | grep -qE '"file_path" *: *"[^"]*\.gd"' || exit 0

godot="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$godot" ] && ! command -v "$godot" >/dev/null 2>&1; then
	echo "The GDScript check did not run: no Godot at '$godot'. Set the GODOT variable to the Godot 4.8 program, then restart Claude Code." >&2
	exit 2
fi

project="$(cd "$(dirname "$0")/.." && pwd)"
# Git Bash on Windows: Godot needs C:/…, not /c/…
command -v cygpath >/dev/null 2>&1 && project="$(cygpath -m "$project")"
output=$(printf '%s' "$input" | "$godot" --headless --no-header --path "$project" --script res://tools/check_rules.gd -- edited 2>&1)
case "$output" in
	*"check_rules: clean"*) exit 0 ;;
	*"check_rules: found"*) printf 'This breaks our GDScript rules (.claude/rules/gdscript.md):\n%s\n' "${output##*check_rules: found$'\n'}" >&2 ;;
	*) printf 'The GDScript check itself failed:\n%s\n' "$output" >&2 ;;
esac
exit 2 # Claude Code shows stderr to Claude only with this code
