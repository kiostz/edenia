class_name SavedLevel
extends Node
## Keeps a level's map, piles and bag in its save: hands over all of it at one moment, and
## puts it back at the start, a part in each frame. A host's save holds the visitors' bags
## too. A visitor's device puts back the host's map in the same way and saves nothing.
## Stand it in the level above its `LevelHud`.

signal loaded
signal trouble_changed(trouble: GameSave.Trouble)

enum Part { COMING, TAKE_AWAY, BLOCKS, PILES, DONE }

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
@export var shared_map: SharedMap
@export var catalog: ItemCatalog
## Each map has a file of its own.
@export var map_name: String = "main"

## The file. Checks set one of their own before the level is in the tree. Empty: nothing is
## read or written.
var path: String = ""

## The squares that NPCs stand on.
var _taken: Array[Vector2i] = []
var _save: GameSave = GameSave.new()
## What is being put back, and how far that is.
var _data: SaveData
var _part: Part = Part.DONE
var _next: int = 0


## What someone carries, as the save holds it.
static func bag_of(who: Carrier) -> SavedBag:
	var bag: SavedBag = SavedBag.new()
	for slot: int in who.inventory.size():
		bag.items.append(who.inventory.item_at(slot))
		bag.amounts.append(who.inventory.amount_at(slot))
	for place: int in Hotbar.PLACES:
		bag.hotbar.append(who.hotbar.item_at(place))
		bag.locked.append(1 if who.hotbar.is_locked(place) else 0)
	bag.order = who.hotbar.order()
	bag.selected = who.hotbar.selected_place() + 1
	bag.tool = who.hotbar.tool()
	return bag


## The squares and piles of a level, without bags.
static func map_now(map: SharedMap) -> SaveData:
	var data: SaveData = SaveData.new()
	var squares: Dictionary[Vector2i, BlockKind] = map.block_rules.changed_squares()
	for square: Vector2i in squares:
		data.add_square(square, squares[square])
	for pile: Pile in map.piles.all():
		data.add_pile(pile.item, pile.amount, pile.box.get_center(), LIES[map.piles.lies_of(pile)])
	return data


static func fill(who: Carrier, bag: SavedBag) -> void:
	who.inventory.put_back(bag.items, bag.amounts)
	who.hotbar.put_back(bag.hotbar, bag.locked, bag.order, bag.selected - 1, bag.tool)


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
func watch(npcs: Array[Npc]) -> void:
	if shared_map.is_visitor():
		if not path.is_empty():
			_save.finish_earlier(path)
		shared_map.map_came.connect(_on_map_came)
		_part = Part.COMING
		_start_loading()
		return
	for npc: Npc in npcs:
		_taken.append(shared_map.block_rules.squares.square_at(npc.global_position))
	shared_map.set_taken(_taken)
	if path.is_empty():
		return
	var content: Dictionary = _save.open(path)
	shared_map.changed.connect(_save.touch)
	shared_map.guest_left.connect(_save.write_now)
	if content.is_empty():
		_save.start()
		return
	_data = SaveData.from_plain(content, catalog)
	_part = Part.TAKE_AWAY
	piles.clear()
	_put_some_back()
	if is_loading():
		_start_loading()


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
	var data: SaveData = map_now(shared_map)
	data.owner = bag_of(shared_map.own)
	data.visitors = shared_map.bags_now()
	return data.to_plain()


func _start_loading() -> void:
	shared_map.set_on(false)
	set_process(true)
	# A block put back where they stand would push them away.
	player.set_physics_process(false)


func _on_map_came(data: SaveData) -> void:
	_data = data
	_part = Part.TAKE_AWAY
	piles.clear()


## Blocks of the made map go first: one that was moved by a square needs the room.
func _put_some_back() -> void:
	if _part == Part.COMING:
		return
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
			return shared_map.block_rules.take_away(_data.square_at(index))
		Part.BLOCKS:
			var block: BlockKind = _data.block_at(index) as BlockKind
			if block != null:
				shared_map.block_rules.put_back(block, _data.square_at(index))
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
	if shared_map.is_visitor():
		_data = null
		shared_map.go_on()
		loaded.emit()
		return
	fill(shared_map.own, _data.owner)
	shared_map.bags = _data.visitors
	_data = null
	_place_player()
	shared_map.set_on(true)
	shared_map.pile_rules.wait_under(shared_map.own)
	_save.start()
	loaded.emit()


## The start place may be built over.
func _place_player() -> void:
	var feet: Vector2 = player.feet()
	var place: Vector2 = shared_map.block_rules.free_place_near(feet, player.feet_radius(), _taken)
	if place != feet:
		player.put_at(player.position + place - feet, 0.0)
