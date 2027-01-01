class_name Pile
extends Node2D
## Items of one kind lying on the map. It only draws them; `Piles` decides everything. Its
## position is where it is sorted with the player, and the drawing is moved from there.

## How far the amount sticks out of the icon.
const AMOUNT_OUT: float = 8.0

## Its name among the piles of a level, the same on every device.
var number: int = 0
var item: ItemKind
var amount: int = 0
## The square that the middle of `box` is on.
var square: Vector2i = Vector2i.ZERO
## Height of what it lies on: 0 on the ground.
var height: float = 0.0
## Height of a low block that was put on it: from on top of that it can be touched too.
var height_over: float = 0.0
## The icon's box on the ground, in the level. Touching it picks the pile up.
var box: Rect2 = Rect2()
## Another pile lies on it: two numbers in one spot can't be read.
var is_covered: bool = false

var _tuning: InventoryTuning
## Seconds left of flying to its place, and where from.
var _flying: float = 0.0
var _from: Vector2 = Vector2.ZERO


func _init(tuning: InventoryTuning) -> void:
	_tuning = tuning
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


## Only while it flies.
func _process(delta: float) -> void:
	_flying = maxf(0.0, _flying - delta)
	set_process(_flying > 0.0)
	queue_redraw()


func _draw() -> void:
	var middle: Vector2 = drawn_middle()
	var part: float = _way()
	draw_set_transform(middle - position, 0.0, Vector2.ONE * lerpf(_tuning.drop_scale, 1.0, part))
	var drawn: Rect2 = Rect2(-box.size / 2.0, box.size)
	ItemPicture.draw_icon(self, item, drawn)
	if not is_covered:
		ItemPicture.draw_amount(
			self, amount, drawn.end + Vector2(AMOUNT_OUT, AMOUNT_OUT), _tuning.amount_text_size
		)


func set_amount(now: int) -> void:
	if now != amount:
		amount = now
		queue_redraw()


func set_covered(now: bool) -> void:
	if now != is_covered:
		is_covered = now
		queue_redraw()


## Lies still at `at` from now on.
func put(at: Rect2, sort_line: float) -> void:
	box = at
	position = Vector2(at.get_center().x, sort_line)
	_flying = 0.0
	set_process(false)
	queue_redraw()


## Sorts it at `sort_line` from now on. The drawing stays where it is.
func sort_at(sort_line: float) -> void:
	position.y = sort_line
	queue_redraw()


## Shows it small at `from` in the level, growing on its way to its place. Only the drawing
## moves: it can be picked up at once.
func fly_from(from: Vector2) -> void:
	_from = from
	_flying = _tuning.drop_time
	set_process(true)
	queue_redraw()


## Where the middle of the icon is drawn now, in the level.
func drawn_middle() -> Vector2:
	return _from.lerp(resting_middle(), _way()) if _flying > 0.0 else resting_middle()


## The same once it lies still.
func resting_middle() -> Vector2:
	return box.get_center() + Vector2.UP * height


## Whether feet at that height can touch it.
func is_level_with(feet_height: float) -> bool:
	return is_equal_approx(feet_height, height) or (
		height_over > 0.0 and is_equal_approx(feet_height, height_over)
	)


## Whether a circle on the ground meets the icon's box.
func meets(middle: Vector2, radius: float) -> bool:
	return middle.distance_squared_to(middle.clamp(box.position, box.end)) <= radius * radius


## How much of the way it has flown, from 0 to 1: fast at first.
func _way() -> float:
	return 1.0 if _flying <= 0.0 else ease(1.0 - _flying / _tuning.drop_time, 0.4)
