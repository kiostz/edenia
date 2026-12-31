class_name ControlsPage
extends VBoxContainer
## The menu's page where the player changes keys: a row with a key box for each action, a
## line that says what happened, Reset and Back. A chosen key box waits, and the next key
## pressed becomes that action's main key.

signal back_chosen

const NAMES: Dictionary[StringName, String] = {
	&"move_up": "Walk up",
	&"move_left": "Walk left",
	&"move_down": "Walk down",
	&"move_right": "Walk right",
	&"jump": "Jump",
	&"chat": "Chat",
	&"interact": "Talk",
	&"bag": "Bag",
}
## Why a key can't be chosen.
const REASONS: Dictionary[Key, String] = {
	KEY_UP: "The arrow keys always walk.",
	KEY_LEFT: "The arrow keys always walk.",
	KEY_DOWN: "The arrow keys always walk.",
	KEY_RIGHT: "The arrow keys always walk.",
	KEY_KP_ENTER: "Keypad Enter always opens chat.",
	KEY_META: "That key belongs to the computer.",
	KEY_QUOTELEFT: "That key is used for testing.",
	KEY_1: "1 to 7 pick a hotbar slot.",
	KEY_2: "1 to 7 pick a hotbar slot.",
	KEY_3: "1 to 7 pick a hotbar slot.",
	KEY_4: "1 to 7 pick a hotbar slot.",
	KEY_5: "1 to 7 pick a hotbar slot.",
	KEY_6: "1 to 7 pick a hotbar slot.",
	KEY_7: "1 to 7 pick a hotbar slot.",
}
const UNKNOWN_KEY: String = "The game doesn't know that key."
const FIRST_LINE: String = "Choose a key box to change its key."
const NOTHING_CHANGED: String = "Nothing changed."
const KEY_BOX_SIZE: Vector2 = Vector2(200.0, 48.0)
## Looks of a key box, in this scene's theme.
const WAITING_LOOK: StringName = &"WaitingKey"
const CHANGED_LOOK: StringName = &"ChangedKey"

## The one thing that decides whether a key box waits: its action, or none.
var _waiting: StringName = &""
## The key taken last, while it is still down. Its repeats and release belong to the
## choice, not to the page.
var _captured: Key = KEY_NONE
var _boxes: Dictionary[StringName, Button] = {}

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _rows: VBoxContainer = $Scroll/Rows
@onready var _message: Label = $Message
@onready var _reset: Button = $Buttons/Reset
@onready var _back: Button = $Buttons/Back
@onready var _catcher: Control = $Catcher


## What the player calls `key`: the sign printed on it, or its name.
static func key_name(key: Key) -> String:
	if key >= KEY_KP_MULTIPLY and key <= KEY_KP_9:
		return OS.get_keycode_string(key).replace("Kp", "Keypad")
	var label: Key = key
	# Without a window there is no keyboard to ask.
	if DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(key)
	if label > KEY_SPACE and label < KEY_SPECIAL:
		return String.chr(label)
	return OS.get_keycode_string(label)


func _ready() -> void:
	set_process_input(false)
	for action: StringName in GameSettings.ACTIONS:
		_add_row(action)
	_reset.pressed.connect(_on_reset_pressed)
	_reset.button_up.connect(_drop_hidden_focus.bind(_reset))
	_back.pressed.connect(back_chosen.emit)
	# In code, because the editor doesn't save anchors inside a container.
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.gui_input.connect(_on_catcher_gui_input)


## Only on while a key box waits or a taken key is still down. It runs before the
## interface, so Enter, Space, Tab and the arrows don't reach the buttons.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and _captured != KEY_NONE and key.physical_keycode == _captured:
		if key.echo or not key.pressed:
			get_viewport().set_input_as_handled()
			if not key.pressed:
				_forget_captured()
			return
		# A new press: the release was missed, as when the game lost the keyboard.
		_forget_captured()
	if not is_waiting():
		return
	if key == null and not event is InputEventJoypadButton and not event is InputEventJoypadMotion:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"menu") or event.is_action_pressed(&"ui_cancel"):
		stop_waiting()
		if key != null:
			_message.text = NOTHING_CHANGED + " Esc always opens the menu."
	elif key != null and key.pressed and not key.echo:
		_choose(key.physical_keycode)


## `highlight` marks the first key box, for keys and gamepads.
func open_page(highlight: bool) -> void:
	_message.text = FIRST_LINE
	_show_keys()
	show()
	if highlight:
		first().grab_focus()


func close_page() -> void:
	_end_waiting()
	_forget_captured()
	hide()


func is_waiting() -> bool:
	return _waiting != &""


## Stops the waiting and changes nothing.
func stop_waiting() -> void:
	_end_waiting()
	_message.text = NOTHING_CHANGED
	_show_keys()


## The control to highlight first.
func first() -> Control:
	return _boxes[GameSettings.ACTIONS[0]]


func _add_row(action: StringName) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = NAMES[action]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var box: Button = Button.new()
	box.custom_minimum_size = KEY_BOX_SIZE
	box.pressed.connect(_wait_for.bind(action))
	box.button_up.connect(_drop_hidden_focus.bind(box))
	row.add_child(box)
	_boxes[action] = box
	_rows.add_child(row)


func _wait_for(action: StringName) -> void:
	_waiting = action
	set_process_input(true)
	_catcher.show()
	_message.text = "Press the new key for %s." % NAMES[action]
	_show_keys()


func _end_waiting() -> void:
	_waiting = &""
	_catcher.hide()
	set_process_input(_captured != KEY_NONE)


func _forget_captured() -> void:
	_captured = KEY_NONE
	set_process_input(is_waiting())


func _choose(key: Key) -> void:
	if not GameSettings.can_use(key):
		_message.text = REASONS.get(key, UNKNOWN_KEY) + " Press another key."
		return
	var action: StringName = _waiting
	_captured = key
	_end_waiting()
	if key == _settings.key_of(action):
		_message.text = "%s stays %s." % [NAMES[action], key_name(key)]
		_show_keys()
		return
	var lit: Array[StringName] = [action]
	var other: StringName = _settings.set_key(action, key)
	if other != &"":
		lit.append(other)
	var lines: Array[String] = []
	for each: StringName in lit:
		lines.append("%s is now %s." % [NAMES[each], key_name(_settings.key_of(each))])
	_message.text = " ".join(lines)
	_show_keys(lit)


## Writes every key box again. `lit` are the actions that just changed.
func _show_keys(lit: Array[StringName] = []) -> void:
	for action: StringName in _boxes:
		var box: Button = _boxes[action]
		if action == _waiting:
			box.text = "…"
			box.theme_type_variation = WAITING_LOOK
		else:
			box.text = key_name(_settings.key_of(action))
			box.theme_type_variation = CHANGED_LOOK if action in lit else &""


## A click gives a button focus without showing it. Enter would then press something that
## isn't shown as chosen.
func _drop_hidden_focus(button: Button) -> void:
	if not button.has_focus(true):
		button.release_focus()


func _on_reset_pressed() -> void:
	_settings.reset()
	_message.text = "All keys are back to the start."
	_show_keys()


## The catcher covers the screen while a key box waits, so a press and its release both
## land here and nothing below reacts.
func _on_catcher_gui_input(event: InputEvent) -> void:
	# Godot also makes mouse events from the first finger; the real touch follows them.
	if event.device == InputEvent.DEVICE_ID_EMULATION or not is_waiting():
		return
	var at: Vector2
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT or button.pressed or button.canceled:
			return
		at = button.position
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed or touch.canceled:
			return
		at = touch.position
	else:
		return
	for action: StringName in _boxes:
		if action != _waiting and _boxes[action].get_global_rect().has_point(at):
			_wait_for(action)
			return
	stop_waiting()
