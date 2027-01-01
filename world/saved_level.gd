class_name SavedLevel
extends Node
## Keeps a level's map, piles and bag in its save: hands over all of it at one moment, and
## puts it back at the start, a part in each frame. Playing together nothing is saved.
## Stand it in the level above its `LevelHud`.

signal loaded
signal trouble_changed(trouble: GameSave.Trouble)

enum Part { TAKE_AWAY, BLOCKS, PILES, DONE }

const FOLDER: String = "user://maps"
const EXTENSION: String = ".save"
## A scene below this folder is a check, which must not touch the player's save.
const CHECKS: String = "/test/"
const MAP_ARGUMENT: String = "--map="
## How a pile lies, in the level and in the file.
const LIES: Dictionary[Piles.Lies, SaveData.Lies] = {
	Piles.Lies.ON_GROUND: SaveData.Lies.ON_GROUND,
	Piles.Lies.ON_BLOCK: SaveData.Lies.ON_BLOCK,
	Piles.Lies.UNDER_BLOCK: SaveData.Lies.UNDER_BLOCK,
}

@export var player: Player
@export var piles: Piles
@export var block_work: BlockWork
@export var catalog: ItemCatalog
## Each map has a file of its own.
@export var map_name: String = "main"

## The file. Checks set one of their own before the level is in the tree. Empty: nothing is
## read or written.
var path: String = ""

var _inventory: Inventory
var _hotbar: Hotbar
## The squares that NPCs stand on.
var _taken: Array[Vector2i] = []
var _save: GameSave = GameSave.new()
## What is being put back, and how far that is.
var _data: SaveData
var _part: Part = Part.DONE
var _next: int = 0
## Their bags wait in the file until they come back.
var _visitors: Dictionary[String, SavedBag] = {}


func _ready() -> void:
	set_process(false)
	if path.is_empty():
		path = _usual_path()
	_save.collect = _collect
	_save.trouble_changed.connect(trouble_changed.emit)
	add_child(_save)


## Only while loading.
func _process(_delta: float) -> void:
	_put_some_back()


## Starts reading. Afterwards `is_loading()` says whether it takes more than this frame.
func watch(inventory: Inventory, hotbar: Hotbar, npcs: Array[Npc]) -> void:
	_inventory = inventory
	_hotbar = hotbar
	if path.is_empty():
		return
	if (get_node(^"/root/Session") as GameSession).is_together():
		_save.finish_earlier(path)
		return
	for npc: Npc in npcs:
		_taken.append(block_work.square_at(npc.global_position))
	var content: Dictionary = _save.open(path)
	block_work.map_changed.connect(_save.touch)
	piles.changed.connect(_save.touch)
	_inventory.slot_changed.connect(_save.touch.unbind(1))
	_hotbar.changed.connect(_save.touch)
	_hotbar.selected_changed.connect(_save.touch)
	if content.is_empty():
		_save.start()
		return
	_data = SaveData.from_plain(content, catalog)
	_part = Part.TAKE_AWAY
	piles.set_enabled(false)
	piles.clear()
	_put_some_back()
	if is_loading():
		set_process(true)
		# A block put back where they stand would push them away.
		player.set_physics_process(false)


func is_loading() -> bool:
	return _part != Part.DONE


func trouble() -> GameSave.Trouble:
	return _save.current_trouble()


func _usual_path() -> String:
	for scene: Node in get_tree().root.get_children():
		if CHECKS in scene.scene_file_path:
			return ""
	var file: String = map_name
	if OS.is_debug_build():
		for argument: String in OS.get_cmdline_user_args():
			var wanted: String = argument.trim_prefix(MAP_ARGUMENT)
			if wanted != argument and wanted.is_valid_filename():
				file = wanted
	return FOLDER.path_join(file + EXTENSION)


## Everything at this moment. Nobody changes it later, so another thread can write it.
func _collect() -> Dictionary:
	var data: SaveData = SaveData.new()
	var squares: Dictionary[Vector2i, BlockKind] = block_work.changed_squares()
	for square: Vector2i in squares:
		data.add_square(square, squares[square])
	for pile: Pile in piles.all():
		data.add_pile(pile.item, pile.amount, pile.box.get_center(), LIES[piles.lies_of(pile)])
	data.owner = _bag_now()
	data.visitors = _visitors
	return data.to_plain()


func _bag_now() -> SavedBag:
	var bag: SavedBag = SavedBag.new()
	for slot: int in _inventory.size():
		bag.items.append(_inventory.item_at(slot))
		bag.amounts.append(_inventory.amount_at(slot))
	for place: int in Hotbar.PLACES:
		bag.hotbar.append(_hotbar.item_at(place))
		bag.locked.append(1 if _hotbar.is_locked(place) else 0)
	bag.order = _hotbar.order()
	bag.selected = _hotbar.selected_place() + 1
	bag.tool = _hotbar.tool()
	return bag


## Blocks of the made map go first: one that was moved by a square needs the room.
func _put_some_back() -> void:
	var steps: int = GameSave.TUNING.steps_per_frame
	while steps > 0 and _part != Part.DONE:
		if _next == _size_of(_part):
			_next = 0
			_part = (_part + 1) as Part
			continue
		if _put_back(_next):
			steps -= 1
		_next += 1
	if _part == Part.DONE:
		_end_loading()


func _size_of(part: Part) -> int:
	return _data.pile_count() if part == Part.PILES else _data.square_count()


## False if there was nothing to do.
func _put_back(index: int) -> bool:
	match _part:
		Part.TAKE_AWAY:
			return block_work.take_away(_data.square_at(index))
		Part.BLOCKS:
			var block: BlockKind = _data.block_at(index) as BlockKind
			if block != null:
				block_work.put_back(block, _data.square_at(index))
			return block != null
	piles.put_back(
		_data.pile_item(index), _data.pile_amount(index), _data.pile_place(index),
		LIES.find_key(_data.pile_lies(index))
	)
	return true


func _end_loading() -> void:
	if is_processing():
		set_process(false)
		player.set_physics_process(true)
	var bag: SavedBag = _data.owner
	_inventory.put_back(bag.items, bag.amounts)
	_hotbar.put_back(bag.hotbar, bag.locked, bag.order, bag.selected - 1, bag.tool)
	_visitors = _data.visitors
	_data = null
	_place_player()
	piles.set_enabled(true)
	piles.wait_under_player()
	_save.start()
	loaded.emit()


## The start place may be built over.
func _place_player() -> void:
	var feet: Vector2 = player.feet()
	var place: Vector2 = block_work.free_place_near(feet, player.feet_radius(), _taken)
	if place != feet:
		player.put_at(player.position + place - feet, 0.0)
