class_name GameSettings
extends Node
## What the player can change in the menu, for the whole game: the main key of each action,
## the size and places of the touch controls, and their name. It puts the keys in the input map and keeps
## everything in a small file. The autoload is called `Settings`; reach it through a typed
## reference to `/root/Settings`.

## Something changed, or a file was read.
signal changed

const FILE_PATH: String = "user://settings.cfg"
const FILE_VERSION: int = 1
## The actions whose main key can be changed, in the order the player sees them.
const ACTIONS: Array[StringName] = [
	&"move_up", &"move_left", &"move_down", &"move_right", &"jump", &"chat",
	&"interact", &"bag",
]
## Keys with a fixed job. `KEY_QUOTELEFT` shows collision outlines; it is refused in every
## build, so a file means the same everywhere.
const REFUSED: Array[Key] = [
	KEY_ESCAPE, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT, KEY_KP_ENTER, KEY_META, KEY_QUOTELEFT,
	KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7,
]
## The size of the touch controls, in percent of the size they are drawn for.
const LEAST_TOUCH_SIZE: int = 75
const MOST_TOUCH_SIZE: int = 150
const START_TOUCH_SIZE: int = 100
## The touch controls that can be moved, by their names in the file.
const TOUCH_CONTROLS: Array[String] = ["joystick", "jump"]
## In game pixels. Further than any screen; a file with more is damaged.
const FARTHEST_TOUCH_PLACE: int = 10000

var _path: String = FILE_PATH
var _start_keys: Dictionary[StringName, Key] = {}
## The event in the input map that holds each action's main key. A changed one is no
## longer the action's first event, so it can't be looked up there.
var _events: Dictionary[StringName, InputEventKey] = {}
var _touch_size: int = START_TOUCH_SIZE
## Only the controls that were moved.
var _touch_places: Dictionary[String, Vector2i] = {}
var _player_name: String = ""


## Whether `key` is a real key without a fixed job.
static func can_use(key: Key) -> bool:
	if key <= KEY_NONE or key >= KEY_UNKNOWN or key == KEY_SPECIAL or key in REFUSED:
		return false
	if key > KEY_ASCIITILDE and key < KEY_SPECIAL and key != KEY_YEN and key != KEY_SECTION:
		return false
	# Small letters, key combinations and numbers without a key don't survive this.
	return OS.find_keycode_from_string(OS.get_keycode_string(key)) == key


func _ready() -> void:
	for action: StringName in ACTIONS:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				_events[action] = event as InputEventKey
				_start_keys[action] = _events[action].physical_keycode
				break
	use_file(FILE_PATH)


## Reads the settings from `path` and writes them there from now on.
func use_file(path: String) -> void:
	_path = path
	var file: ConfigFile = _read()
	_apply(_complete(_keys_in(file)))
	_touch_size = _touch_size_in(file)
	_touch_places = _touch_places_in(file)
	_player_name = _player_name_in(file)
	changed.emit()


## The main key, by its place on the keyboard.
func key_of(action: StringName) -> Key:
	return _events[action].physical_keycode


## Gives `action` the main key `key`. An action that had this key gets the old one, and is
## returned. Ask `can_use()` first: any other key changes nothing.
func set_key(action: StringName, key: Key) -> StringName:
	var old: Key = key_of(action)
	if key == old or not can_use(key):
		return &""
	var keys: Dictionary[StringName, Key] = {}
	for each: StringName in ACTIONS:
		keys[each] = key_of(each)
	var other: StringName = _user_of(key, keys)
	keys[action] = key
	if other != &"":
		keys[other] = old
	_apply(keys)
	changed.emit()
	_write()
	return other


## In percent, from `LEAST_TOUCH_SIZE` to `MOST_TOUCH_SIZE`.
func touch_size() -> int:
	return _touch_size


## A size out of range, or the one it already is, changes nothing. While a slider is being
## dragged, pass `keep` as false and call `save()` at the end: one write instead of many.
func set_touch_size(percent: int, keep: bool = true) -> void:
	if percent == _touch_size or not _is_touch_size(percent):
		return
	_touch_size = percent
	changed.emit()
	if keep:
		_write()


## Where the middle of `control` is, in game pixels: `x` from the left edge of the screen,
## or from the right edge if it is below 0, and `y` from the bottom. `Vector2i.ZERO` means
## that it wasn't moved.
func touch_place(control: String) -> Vector2i:
	return _touch_places.get(control, Vector2i.ZERO)


## An impossible place, or the one it already has, changes nothing.
func set_touch_place(control: String, place: Vector2i) -> void:
	if not control in TOUCH_CONTROLS or not _is_touch_place(place.x, place.y):
		return
	if place == touch_place(control):
		return
	_touch_places[control] = place
	changed.emit()
	_write()


## The name others see when playing together. Empty until the player chose one.
func player_name() -> String:
	return _player_name


func set_player_name(chosen: String) -> void:
	if chosen == _player_name:
		return
	_player_name = chosen
	changed.emit()
	_write()


## Writes what was changed without keeping it.
func save() -> void:
	_write()


## Puts the controls back to their start. The name stays.
func reset() -> void:
	_apply(_start_keys)
	_touch_size = START_TOUCH_SIZE
	_touch_places.clear()
	changed.emit()
	_write()


## Puts `keys` in the input map. The caller reports the change.
func _apply(keys: Dictionary[StringName, Key]) -> void:
	for action: StringName in ACTIONS:
		if key_of(action) == keys[action]:
			continue
		# A copy still counts for every device; an event made new would not.
		var event: InputEventKey = _events[action].duplicate() as InputEventKey
		event.physical_keycode = keys[action]
		InputMap.action_erase_event(action, _events[action])
		InputMap.action_add_event(action, event)
		_events[action] = event


## The action that has `key` in `keys`, or none.
func _user_of(key: Key, keys: Dictionary[StringName, Key]) -> StringName:
	for action: StringName in keys:
		if keys[action] == key:
			return action
	return &""


## What the file holds. Nothing when it is missing, damaged or of another version.
func _read() -> ConfigFile:
	if not FileAccess.file_exists(_path):
		return ConfigFile.new()
	var text: String = FileAccess.get_file_as_string(_path)
	# Godot's file format can make objects from text such as `Object(...)`. Our own file
	# never holds a bracket.
	if "(" in text:
		return ConfigFile.new()
	var file: ConfigFile = ConfigFile.new()
	if file.parse(text) != OK:
		return ConfigFile.new()
	var version: Variant = file.get_value("file", "version", 0)
	if not version is int or version != FILE_VERSION:
		return ConfigFile.new()
	return file


## The usable keys in `file`.
func _keys_in(file: ConfigFile) -> Dictionary[StringName, Key]:
	var keys: Dictionary[StringName, Key] = {}
	for action: StringName in ACTIONS:
		var value: Variant = file.get_value("keys", action, 0)
		if value is int and can_use(value) and _user_of(value, keys) == &"":
			keys[action] = value
	return keys


## The size in `file`, or the start size if there is none that can be used.
func _touch_size_in(file: ConfigFile) -> int:
	var value: Variant = file.get_value("touch", "size", START_TOUCH_SIZE)
	return value if value is int and _is_touch_size(value) else START_TOUCH_SIZE


func _is_touch_size(percent: int) -> bool:
	return percent >= LEAST_TOUCH_SIZE and percent <= MOST_TOUCH_SIZE


## The places in `file` that can be used.
func _touch_places_in(file: ConfigFile) -> Dictionary[String, Vector2i]:
	var places: Dictionary[String, Vector2i] = {}
	for control: String in TOUCH_CONTROLS:
		var x: Variant = file.get_value("touch", control + "_x", 0)
		var y: Variant = file.get_value("touch", control + "_y", 0)
		# Tested before it becomes a `Vector2i`, which cuts large numbers off.
		if x is int and y is int and _is_touch_place(x, y):
			places[control] = Vector2i(x, y)
	return places


## Whoever uses the name cleans it: a file may hold anything.
func _player_name_in(file: ConfigFile) -> String:
	var value: Variant = file.get_value("player", "name", "")
	return str(value).uri_decode() if value is String else ""


func _is_touch_place(x: int, y: int) -> bool:
	return (
		x != 0 and x >= -FARTHEST_TOUCH_PLACE and x <= FARTHEST_TOUCH_PLACE
		and y >= 1 and y <= FARTHEST_TOUCH_PLACE
	)


## Gives each action without a key its start key. If another action has that one, it gets
## that action's start key instead, as if the two had been swapped. This ends, because all
## keys differ, and all start keys too.
func _complete(keys: Dictionary[StringName, Key]) -> Dictionary[StringName, Key]:
	for action: StringName in ACTIONS:
		if keys.has(action):
			continue
		var key: Key = _start_keys[action]
		var user: StringName = _user_of(key, keys)
		while user != &"":
			key = _start_keys[user]
			user = _user_of(key, keys)
		keys[action] = key
	return keys


func _write() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("file", "version", FILE_VERSION)
	for action: StringName in ACTIONS:
		file.set_value("keys", action, int(key_of(action)))
	file.set_value("touch", "size", _touch_size)
	for control: String in _touch_places:
		file.set_value("touch", control + "_x", _touch_places[control].x)
		file.set_value("touch", control + "_y", _touch_places[control].y)
	# Without brackets, which the file can't have.
	file.set_value("player", "name", _player_name.uri_encode())
	var error: Error = file.save(_path)
	if error != OK:
		push_warning("The settings can't be written to %s: %s" % [_path, error_string(error)])
