class_name BagPanel
extends CanvasLayer
## The hotbar at the bottom of the screen and the bag below it. Shows an `Inventory` and a
## `Hotbar`, and reports what the player wants changed; it holds and changes no items itself. It follows one pointer at a
## time, any finger or the mouse, because Godot's own buttons follow only the first finger.

## The player wants something changed in the bag or the hotbar.
signal asked(ask: PlayerAsk)
## The player pressed Drop with `item` selected.
signal drop_pressed(item: ItemKind)
## The bar, the bag or the screen changed: ask for the new `taken()`.
signal area_changed

## PLAY takes presses and keys. LOOK only shows the bar, or the open bag.
enum Mode { PLAY, LOOK, HIDDEN }
enum Target { NOTHING, HANDLE, TOOL, PLACE, SLOT, DROP }

## `_pointer` for the mouse. Fingers count from 0.
const MOUSE: int = -1
## The first is for the tool, the others for the places beside it.
const HOTBAR_KEYS: Array[StringName] = [
	&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5", &"hotbar_6", &"hotbar_7",
]
const NOWHERE: int = -1
const DIMMED: Color = Color(1.0, 1.0, 1.0, 0.4)

@export var tuning: InventoryTuning

var _inventory: Inventory
var _hotbar: Hotbar
var _mode: Mode = Mode.PLAY
var _is_open: bool = false
## How far the bag is out, from 0 to `_height`. It follows a drag and slides after it.
var _shown: float = 0.0
var _height: float = 0.0
var _tool: ItemSlot
var _places: Array[ItemSlot] = []
var _slots: Array[ItemSlot] = []
var _columns: int = 1

var _press: Press
var _pointer: int = MOUSE
var _target: Target = Target.NOTHING
## The place or slot under the press.
var _index: int = NOWHERE
## `_shown` when the drag of the handle began.
var _shown_before: float = 0.0
## What is being dragged. The slot may have changed since.
var _dragged_item: ItemKind
## Seconds left.
var _message_left: float = 0.0
var _shake_left: float = 0.0

@onready var _bag: Panel = $Bag
@onready var _dock: Panel = $Dock
@onready var _handle: Control = $Dock/Handle
@onready var _drop: Panel = $Bag/Drop
@onready var _row: Control = $Dock/Row
@onready var _message: Label = $Message
@onready var _dragged: ItemSlot = ItemSlot.new(tuning)


## How many slots fit in a row, with the menu's column right of them, when there is `half`
## of room on each side of the middle. Always odd, as the hotbar's places are: so the slots
## stand right below them.
static func columns_in(half: float, slot: float, gap: float) -> int:
	var step: float = slot + gap
	var pairs: int = floori((half - step - gap - slot / 2.0) / step)
	return maxi(0, pairs) * 2 + 1


func _ready() -> void:
	_press = Press.new(tuning.hold_time, tuning.drag_start)
	_tool = _new_slot(_row)
	for place: int in Hotbar.PLACES:
		_places.append(_new_slot(_row))
	_dragged.is_bare = true
	_dragged.hide()
	add_child(_dragged)
	_message.hide()
	for control: Control in [_bag, _dock, _handle, _drop] as Array[Control]:
		control.gui_input.connect(_on_gui_input.bind(control))
	get_viewport().size_changed.connect(_layout)
	set_process(false)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_layout)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_let_go()


## Only while something is pressed, sliding, shaking or being told.
func _process(delta: float) -> void:
	_slide(delta)
	if _press.advance(delta) and _target == Target.PLACE:
		if _hotbar.item_at(_index) != null:
			asked.emit(PlayerAsk.lock(_hotbar.item_at(_index), _index, not _hotbar.is_locked(_index)))
	if _message_left > 0.0:
		_message_left -= delta
		_message.visible = _message_left > 0.0
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - delta)
		var part: float = _shake_left / tuning.shake_time
		_row.position.x = tuning.slot_gap + sin(part * TAU * 3.0) * tuning.shake_width * part
	set_process(_press.state == Press.State.PRESSED or _is_sliding() or _message_left > 0.0 or _shake_left > 0.0)


## Keys come here before the menu's own code, so Esc closes an open bag first.
func _unhandled_key_input(event: InputEvent) -> void:
	if _mode != Mode.PLAY:
		return
	if event.is_action_pressed(&"bag"):
		get_viewport().set_input_as_handled()
		set_open(not _is_open)
		return
	if _is_open and event.is_action_pressed(&"menu"):
		get_viewport().set_input_as_handled()
		set_open(false)
		return
	for key: int in HOTBAR_KEYS.size():
		if event.is_action_pressed(HOTBAR_KEYS[key]):
			get_viewport().set_input_as_handled()
			if key == 0:
				_tap(Target.TOOL, NOWHERE)
			else:
				_tap(Target.PLACE, key - 1)
			return


## What to show. Call it once, before anything else.
func setup(inventory: Inventory, hotbar: Hotbar) -> void:
	_inventory = inventory
	_hotbar = hotbar
	for index: int in _inventory.size():
		_slots.append(_new_slot(_bag))
	_inventory.slot_changed.connect(_show_slot)
	_hotbar.changed.connect(_show_places)
	_hotbar.selected_changed.connect(_show_all)
	_show_all()
	_layout()


func is_open() -> bool:
	return _is_open


func set_open(open: bool) -> void:
	if open == _is_open:
		return
	_let_go()
	_is_open = open
	if not open and _hotbar.selected() != null and not _hotbar.has(_hotbar.selected()):
		asked.emit(PlayerAsk.tidy())
	set_process(true)
	_slide(0.0)


## Hiding also closes the bag.
func set_mode(mode: Mode) -> void:
	if mode == _mode:
		return
	_mode = mode
	_let_go()
	if mode == Mode.HIDDEN:
		set_open(false)
		_shown = 0.0
		_place()
	visible = mode != Mode.HIDDEN
	var filter: Control.MouseFilter = (
		Control.MOUSE_FILTER_STOP if mode == Mode.PLAY else Control.MOUSE_FILTER_IGNORE
	)
	for control: Control in [_bag, _dock, _handle, _drop] as Array[Control]:
		control.mouse_filter = filter
	area_changed.emit()


## Shows `text` for a moment above the hotbar.
func tell(text: String) -> void:
	_message.text = text
	_message.reset_size()
	_message.show()
	_message_left = tuning.message_time
	_place_message()
	set_process(true)


## The parts of the view that take presses now.
func taken() -> Array[Rect2]:
	var parts: Array[Rect2] = []
	if _mode != Mode.HIDDEN:
		parts.append(_dock.get_global_rect())
		parts.append(_handle.get_global_rect())
		if _shown > 0.0:
			parts.append(_bag.get_global_rect())
	return parts


## The bar with the bag closed, where nothing else should stand.
func closed_bar() -> Rect2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var bottom: float = view.y - SafeArea.current(get_viewport()).w
	return Rect2(Vector2((view.x - _dock.size.x) / 2.0, bottom - _dock.size.y), _dock.size)


func _new_slot(holder: Control) -> ItemSlot:
	var slot: ItemSlot = ItemSlot.new(tuning)
	holder.add_child(slot)
	return slot


# Places


func _layout() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var insets: Vector4 = SafeArea.current(get_viewport())
	var gap: float = tuning.slot_gap
	var step: float = tuning.slot_size + gap
	var half: float = view.x / 2.0 - maxf(insets.x, insets.z)
	_columns = columns_in(half, tuning.slot_size, gap)
	var rows: int = ceili(float(_slots.size()) / _columns)
	var left: float = (view.x - _columns * step + gap) / 2.0
	for index: int in _slots.size():
		var row: int = floori(float(index) / _columns)
		_slots[index].position = Vector2(left + (index % _columns) * step, gap + row * step)
	_height = rows * step + gap
	_bag.size = Vector2(view.x, _height + insets.w)
	_drop.size = Vector2(tuning.slot_size, tuning.slot_size)
	_drop.position = Vector2(left + _columns * step, gap)
	_shown = _height if _is_open else 0.0
	for place: int in _places.size():
		_places[place].position = Vector2((place + 1) * step, 0.0)
	_dock.size = Vector2((_places.size() + 1) * step + gap, tuning.handle_height + step)
	_row.position = Vector2(gap, tuning.handle_height)
	_handle.size = Vector2(tuning.handle_reach.x, tuning.handle_height + tuning.handle_reach.y)
	_handle.position = Vector2((_dock.size.x - _handle.size.x) / 2.0, -tuning.handle_reach.y)
	_place()


## Puts the hotbar and the bag where `_shown` says.
func _place() -> void:
	var closed: Rect2 = closed_bar()
	_dock.position = closed.position - Vector2(0.0, _shown)
	_bag.position = Vector2(0.0, closed.end.y - _shown)
	_bag.visible = _shown > 0.0
	_place_message()
	area_changed.emit()


func _is_sliding() -> bool:
	return _shown != (_height if _is_open else 0.0) and not _is_dragging_bag()


func _is_dragging_bag() -> bool:
	return _target == Target.HANDLE and _press.state == Press.State.DRAGGING


## One step of the way to open or closed.
func _slide(delta: float) -> void:
	if not _is_sliding():
		return
	var step: float = INF
	if tuning.slide_time > 0.0:
		step = _height * delta / tuning.slide_time
	_shown = move_toward(_shown, _height if _is_open else 0.0, step)
	_place()


func _place_message() -> void:
	_message.position = Vector2(
		_dock.position.x + (_dock.size.x - _message.size.x) / 2.0,
		_dock.position.y - _message.size.y - tuning.slot_gap
	)


# What is shown


func _show_all() -> void:
	for index: int in _slots.size():
		_show_slot(index)
	_show_places()


func _show_slot(index: int) -> void:
	var item: ItemKind = _inventory.item_at(index)
	_slots[index].show_item(
		item, _inventory.amount_at(index), item != null and item == _hotbar.selected(), false
	)


func _show_places() -> void:
	_tool.show_icon(ToolPicture.icon_of(_hotbar.tool()), _hotbar.selected() == null)
	for place: int in _places.size():
		var item: ItemKind = _hotbar.item_at(place)
		_places[place].show_item(
			item, 0 if item == null else _inventory.total(item),
			item != null and item == _hotbar.selected(), _hotbar.is_locked(place)
		)
	_drop.modulate = Color.WHITE if _can_drop() else DIMMED


func _can_drop() -> bool:
	return _hotbar.selected() != null and _inventory.total(_hotbar.selected()) > 0


# Pressing


func _on_gui_input(event: InputEvent, control: Control) -> void:
	# Godot also makes mouse events from the first finger, and touches from the mouse when
	# asked to. The real event comes too.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		_pointer_moved(MOUSE, control.global_position + (event as InputEventMouseMotion).position)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		_pointer_moved(drag.index, control.global_position + drag.position)
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_pointer_changed(MOUSE, control.global_position + button.position, button.pressed, button.canceled)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		_pointer_changed(touch.index, control.global_position + touch.position, touch.pressed, touch.canceled)


func _pointer_changed(pointer: int, at: Vector2, pressed: bool, canceled: bool) -> void:
	if _press.state != Press.State.IDLE and pointer != _pointer:
		return
	if pressed:
		_let_go()
		_pointer = pointer
		_find_target(at)
		_press.press(at, _target == Target.PLACE)
		set_process(true)
	elif canceled:
		_let_go()
	elif _press.state != Press.State.IDLE:
		var item: ItemKind = _dragged_item
		var target: Target = _target
		var index: int = _index
		var was_bag_drag: bool = _is_dragging_bag()
		var was_tap: bool = _press.release()
		_let_go()
		if was_tap:
			_tap(target, index)
		elif was_bag_drag:
			_end_bag_drag()
		elif item != null and _inventory.item_at(index) == item:
			var to: int = _index_at(_slots, at)
			if to != NOWHERE:
				asked.emit(PlayerAsk.move(item, index, to))


func _pointer_moved(pointer: int, at: Vector2) -> void:
	if _press.state == Press.State.IDLE or pointer != _pointer or not _press.move(at):
		return
	if _target == Target.HANDLE:
		_shown = clampf(_shown_before + _press.start.y - at.y, 0.0, _height)
		_place()
	elif _target == Target.SLOT:
		if _dragged_item == null:
			_dragged_item = _inventory.item_at(_index)
			if _dragged_item == null:
				_let_go()
				return
			_dragged.show_item(_dragged_item, _inventory.amount_at(_index), false, false)
			_dragged.show()
			_slots[_index].modulate = DIMMED
		_dragged.position = at - _dragged.size / 2.0


## Goes on to open or closed once it was dragged far enough that way, else back.
func _end_bag_drag() -> void:
	var from: float = _height if _is_open else 0.0
	if absf(_shown - from) >= _height * tuning.slide_part:
		set_open(not _is_open)


func _tap(target: Target, index: int) -> void:
	match target:
		Target.HANDLE:
			set_open(not _is_open)
		Target.TOOL:
			asked.emit(PlayerAsk.hold(_hotbar.next_tool()))
		Target.PLACE:
			var held: ItemKind = _hotbar.item_at(index)
			if held != null and held == _hotbar.selected():
				asked.emit(PlayerAsk.hold(_hotbar.tool()))
			elif held != null:
				asked.emit(PlayerAsk.select(held))
		Target.SLOT:
			var item: ItemKind = _inventory.item_at(index)
			if item != null:
				if not _hotbar.can_enter(item):
					_shake_left = tuning.shake_time
					set_process(true)
				asked.emit(PlayerAsk.choose(item))
		Target.DROP:
			if _can_drop():
				drop_pressed.emit(_hotbar.selected())


## Ends a press without doing anything; a dragged item goes back.
func _let_go() -> void:
	# The window can report losing the focus before this node is ready.
	if not is_node_ready():
		return
	_press.cancel()
	if _target == Target.SLOT and _index != NOWHERE:
		_slots[_index].modulate = Color.WHITE
	_target = Target.NOTHING
	_index = NOWHERE
	_dragged_item = null
	_dragged.hide()
	# A bag let go halfway slides on.
	set_process(true)


func _find_target(at: Vector2) -> void:
	_shown_before = _shown
	_index = _index_at(_places, at)
	if _index != NOWHERE:
		_target = Target.PLACE
	elif _tool.get_global_rect().has_point(at):
		_target = Target.TOOL
	elif _handle.get_global_rect().has_point(at):
		_target = Target.HANDLE
	elif _is_open and _drop.get_global_rect().has_point(at):
		_target = Target.DROP
	elif _is_open:
		_index = _index_at(_slots, at)
		_target = Target.SLOT if _index != NOWHERE else Target.NOTHING


func _index_at(slots: Array[ItemSlot], at: Vector2) -> int:
	for index: int in slots.size():
		if slots[index].get_global_rect().has_point(at):
			return index
	return NOWHERE
