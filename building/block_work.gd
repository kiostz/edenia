class_name BlockWork
extends Node
## Breaking and placing by this device's player: what a press on the map means, and all that is
## drawn and heard of it. Whoever reads the mouse or a finger says which point is pressed.
## `BlockRules` decides whether it works. Stand it in the level above its `SharedMap`.

## The player wants to hit or place.
signal asked(ask: PlayerAsk)
## The selected block can't stand where the player pressed.
signal refused

const NOWHERE: Vector2i = MapSquares.NOWHERE
const HIT_SOUND: AudioStream = preload("res://building/punch_hit.wav")
const NOTHING_SOUND: AudioStream = preload("res://building/punch_nothing.wav")
## In front of the block, and behind the piles that lie in front of it.
const IN_FRONT: float = 0.25

@export var tuning: BuildingTuning
@export var ground: TileMapLayer
@export var objects: TileMapLayer
## Sorts the cracks with the player and the objects.
@export var sorted: Node2D

var _rules: BlockRules
var _own: Carrier
var _squares: MapSquares
var _source: TileSetAtlasSource
var _clock: HitClock
var _is_enabled: bool = true
## The answer to an ask comes later, from another device.
var _is_answer_late: bool = false
## The square under a press that hits. NOWHERE for one that places.
var _target: Vector2i = NOWHERE
## What the held press places. Null for one that hits.
var _placing: BlockKind
## The square that press was on last.
var _last: Vector2i = NOWHERE
## Someone's feet or the reach kept that square free, which may change.
var _is_waiting: bool = false
var _cracks: Dictionary[Vector2i, BlockCracks] = {}
## Cracks not in use, out of the tree.
var _spare: Array[BlockCracks] = []
## Smoke not in use, out of the tree.
var _spare_smoke: Array[BlockSmoke] = []
## Blocks that were asked for and aren't confirmed yet, by their square.
var _promised: Dictionary[Vector2i, Promised] = {}
## Their pictures not in use, out of the tree.
var _spare_promised: Array[BlockPreview] = []
var _hit_sound: PunchSound
var _nothing_sound: PunchSound
var _far_punches: FarPunches
var _preview: BlockPreview
## The mouse moved last, not a finger.
var _has_mouse: bool = false
## What the preview was last worked out for, and whether the block fits there, feet aside.
var _seen_square: Vector2i = NOWHERE
var _seen_block: BlockKind
var _seen_fits: bool = false


func _ready() -> void:
	_source = objects.tile_set.get_source(MapSquares.SOURCE) as TileSetAtlasSource
	_clock = HitClock.new(tuning)
	_hit_sound = PunchSound.new(HIT_SOUND, tuning.punch_volume)
	_nothing_sound = PunchSound.new(NOTHING_SOUND, tuning.punch_volume)
	_far_punches = FarPunches.new(HIT_SOUND, tuning)
	add_child(_hit_sound)
	add_child(_nothing_sound)
	add_child(_far_punches)
	_preview = BlockPreview.new(tuning.preview_alpha)
	# In front of the player and the objects around it.
	_preview.z_index = 1
	# The level is still putting its nodes into the tree.
	sorted.add_child.call_deferred(_preview)
	set_process(false)
	set_physics_process(false)


func _exit_tree() -> void:
	for cracks: BlockCracks in _spare:
		cracks.free()
	_spare.clear()
	for smoke: BlockSmoke in _spare_smoke:
		smoke.free()
	_spare_smoke.clear()
	for picture: BlockPreview in _spare_promised:
		picture.free()
	_spare_promised.clear()


## Only while the mouse is used and a block is selected.
func _process(_delta: float) -> void:
	var over: Control = get_viewport().gui_get_hovered_control()
	if over != null and over.mouse_filter == Control.MOUSE_FILTER_STOP:
		_preview.hide()
	else:
		preview(_squares.square_at(ground.get_global_mouse_position()))


## Only while something is pressed.
func _physics_process(delta: float) -> void:
	_clock.advance(delta)
	_work()
	set_physics_process(_clock.is_busy())


## Who breaks and places here, and by which rules. With `answers_late` the block is shown
## see-through until the answer comes.
func setup(rules: BlockRules, own: Carrier, answers_late: bool) -> void:
	_rules = rules
	_own = own
	_squares = rules.squares
	_is_answer_late = answers_late
	rules.square_changed.connect(_on_square_changed)
	rules.block_hit.connect(_on_block_hit)
	rules.damage_changed.connect(_on_damage_changed)
	own.hotbar.selected_changed.connect(_on_selected_changed)


## Off ends the press.
func set_enabled(enabled: bool) -> void:
	_is_enabled = enabled
	if not enabled:
		release()
		_clock.cancel()
	_update_preview()


## Says whether the mouse or a finger was used last: the preview is only for the mouse.
func use_mouse(is_mouse: bool) -> void:
	if is_mouse != _has_mouse:
		_has_mouse = is_mouse
		_update_preview()


## The player presses at `point` in the level.
func press(point: Vector2) -> void:
	_clock.cancel()
	_target = NOWHERE
	_placing = null
	if not _is_enabled or _own.hotbar.has_tool(Hotbar.Tool.WRENCH):
		return
	var square: Vector2i = _squares.square_at(point)
	var block: BlockKind = _own.hotbar.selected() as BlockKind
	if block != null and _rules.block_on(square) == null:
		_placing = block
		_last = square
		if not _place_held(square) and _rules.is_in_reach(_own, square) and _left_of(block) > 0:
			refused.emit()
		return
	_target = square
	_clock.press()
	_work()
	set_physics_process(true)


## The held press is at `point` in the level now. One that hits goes on with what is there,
## one that places fills the squares on its way.
func aim(point: Vector2) -> void:
	if _placing != null:
		_place_along(_squares.square_at(point))
	elif _target != NOWHERE and _clock.is_held():
		_target = _squares.square_at(point)


func release() -> void:
	_placing = null
	_clock.release()


## The host answered: the see-through block on `square` is a real one now, or was refused.
func end_promise(square: Vector2i) -> void:
	if not _promised.has(square):
		return
	var picture: BlockPreview = _promised[square].picture
	picture.hide()
	sorted.remove_child(picture)
	_spare_promised.append(picture)
	_promised.erase(square)
	_seen_square = NOWHERE


## Shows the selected block on `square` if it can be placed there now.
func preview(square: Vector2i) -> void:
	var block: BlockKind = _own.hotbar.selected() as BlockKind
	if square != _seen_square or block != _seen_block:
		_seen_square = square
		_seen_block = block
		_seen_fits = block != null and _is_open(block, square)
	if not _seen_fits or not _rules.is_in_reach(_own, square) or _rules.is_on_feet(block, square):
		_preview.hide()
		return
	var covered: Rect2i = _squares.squares_under(_squares.base_at(square, block.tile))
	var side: float = _squares.side()
	_preview.show_block(
		_source, block.tile, _squares.drawn_box(square, block.tile),
		Rect2(Vector2(covered.position) * side, Vector2(covered.size) * side)
	)


## From the last square to `square`: a fast pointer jumps over some.
func _place_along(square: Vector2i) -> void:
	if square == _last and not _is_waiting:
		return
	var from: Vector2i = _last
	var way: Vector2i = square - from
	var steps: int = maxi(1, maxi(absi(way.x), absi(way.y)))
	_last = square
	for step: int in range(1, steps + 1):
		# The last block of its kind is used up, or another one was selected.
		if _own.hotbar.selected() != _placing:
			_placing = null
			return
		_place_held(from + Vector2i((Vector2(way) * step / steps).round()))


## Asks for the held block on `square` if it fits there.
func _place_held(square: Vector2i) -> bool:
	_is_waiting = not _rules.is_in_reach(_own, square) or _rules.is_on_feet(_placing, square)
	if _is_waiting or _left_of(_placing) < 1 or not _is_open(_placing, square):
		return false
	if _is_answer_late:
		_promise(_placing, square)
	asked.emit(PlayerAsk.place(_placing, square))
	return true


## How many of `block` are in the bag and not promised to a square.
func _left_of(block: BlockKind) -> int:
	var left: int = _own.inventory.total(block)
	for square: Vector2i in _promised:
		if _promised[square].block == block:
			left -= 1
	return left


func _is_open(block: BlockKind, square: Vector2i) -> bool:
	if not _promised.is_empty():
		var covered: Rect2i = _covered(block, square)
		for other: Vector2i in _promised:
			if covered.intersects(_covered(_promised[other].block, other)):
				return false
	return _rules.is_open(block, square)


func _covered(block: BlockKind, square: Vector2i) -> Rect2i:
	return _squares.squares_under(_squares.base_at(square, block.tile))


func _promise(block: BlockKind, square: Vector2i) -> void:
	var promised: Promised = Promised.new()
	promised.block = block
	promised.picture = (
		BlockPreview.new(tuning.preview_alpha) if _spare_promised.is_empty()
		else _spare_promised.pop_back()
	)
	_promised[square] = promised
	_seen_square = NOWHERE
	sorted.add_child(promised.picture)
	promised.picture.show_block(_source, block.tile, _squares.drawn_box(square, block.tile), Rect2())


## One punch, if it is time for one. It may meet nothing, or something that can't be broken.
func _work() -> void:
	if _target == NOWHERE or not _clock.wants_hit():
		return
	var cell: Vector2i = _squares.object_on(_target) if _rules.is_in_reach(_own, _target) else NOWHERE
	(_nothing_sound if cell == NOWHERE else _hit_sound).punch(tuning.punch_pitch)
	if cell == NOWHERE or _rules.block_at(cell) == null:
		return
	if _is_answer_late:
		_show_smoke(cell, tuning.hit_puffs)
	asked.emit(PlayerAsk.hit(cell))


func _on_block_hit(cell: Vector2i, number: int, is_last: bool) -> void:
	if number != _own.number:
		_far_punches.punch(_squares.middle_of(cell))
	# The smoke of an own hit that isn't the last came with the punch.
	if is_last or number != _own.number or not _is_answer_late:
		_show_smoke(cell, tuning.break_puffs if is_last else tuning.hit_puffs)


func _on_square_changed(_square: Vector2i) -> void:
	_seen_square = NOWHERE


func _on_damage_changed(cell: Vector2i) -> void:
	if _rules.damage(cell) == 0:
		_remove_cracks(cell)
		return
	if not _cracks.has(cell):
		var fresh: BlockCracks = BlockCracks.new() if _spare.is_empty() else _spare.pop_back()
		_cracks[cell] = fresh
		sorted.add_child(fresh)
	var tile: Vector2i = objects.get_cell_atlas_coords(cell)
	_cracks[cell].show_damage(
		_source, tile, float(_rules.damage(cell)) / _rules.block_at(cell).hardness,
		_squares.drawn_box(cell, tile), _squares.sort_line_of(cell) + IN_FRONT
	)


func _remove_cracks(cell: Vector2i) -> void:
	if not _cracks.has(cell):
		return
	sorted.remove_child(_cracks[cell])
	_spare.append(_cracks[cell])
	_cracks.erase(cell)


func _show_smoke(cell: Vector2i, puffs: int) -> void:
	var smoke: BlockSmoke
	if _spare_smoke.is_empty():
		smoke = BlockSmoke.new()
		smoke.finished.connect(_keep_smoke.bind(smoke), CONNECT_DEFERRED)
	else:
		smoke = _spare_smoke.pop_back()
	sorted.add_child(smoke)
	var tile: Vector2i = objects.get_cell_atlas_coords(cell)
	smoke.puff(
		_squares.drawn_box(cell, tile), _squares.sort_line_of(cell) + IN_FRONT * 2.0,
		puffs, tuning.puff_time, objects.scale.x
	)


func _keep_smoke(smoke: BlockSmoke) -> void:
	sorted.remove_child(smoke)
	_spare_smoke.append(smoke)


func _update_preview() -> void:
	var is_on: bool = _is_enabled and _has_mouse and _own.hotbar.selected() is BlockKind
	set_process(is_on)
	if not is_on:
		_preview.hide()


## The wrench doesn't hit, also when it is taken up while a press is held.
func _on_selected_changed() -> void:
	if _own.hotbar.has_tool(Hotbar.Tool.WRENCH):
		_clock.cancel()
	_update_preview()


class Promised extends RefCounted:
	var block: BlockKind
	var picture: BlockPreview
