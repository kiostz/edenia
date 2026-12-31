class_name ItemSlot
extends Control
## Draws one slot of the bag or hotbar, with an item or a tool. It is drawn again only when what it shows changes.

const BACK: Color = Color(0.369, 0.369, 0.369)
const LOCK: Color = Color(0.98, 0.78, 0.46)
const CORNER: float = 6.0
## Over the icon when there is none left.
const NONE_LEFT: Color = Color(BACK, 0.7)

var tuning: InventoryTuning
## Without a background, for the item that follows the pointer.
var is_bare: bool = false

var _item: ItemKind
## Shown instead of an item.
var _icon: Texture2D
var _amount: int = 0
var _is_selected: bool = false
var _is_locked: bool = false
var _back: StyleBoxFlat = StyleBoxFlat.new()


func _init(numbers: InventoryTuning) -> void:
	tuning = numbers
	size = Vector2(tuning.slot_size, tuning.slot_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_back.bg_color = BACK
	_back.border_color = Color.WHITE
	_back.set_corner_radius_all(roundi(CORNER))


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	if not is_bare:
		_back.set_border_width_all(3 if _is_selected else 0)
		draw_style_box(_back, box)
	var side: Vector2 = Vector2(tuning.icon_size, tuning.icon_size)
	if _icon != null:
		draw_texture_rect(_icon, Rect2(box.get_center() - side / 2.0, side), false)
	if _item == null:
		return
	ItemPicture.draw_icon(self, _item, Rect2(box.get_center() - side / 2.0, side))
	if _amount == 0:
		draw_rect(Rect2(box.get_center() - side / 2.0, side), NONE_LEFT)
	ItemPicture.draw_amount(self, _amount, size - Vector2(5.0, 1.0), tuning.amount_text_size)
	if _is_locked:
		draw_rect(Rect2(6.0, 12.0, 12.0, 9.0), LOCK)
		draw_arc(Vector2(12.0, 12.0), 4.0, PI, TAU, 8, LOCK, 2.0)


func show_item(item: ItemKind, amount: int, is_selected: bool, is_locked: bool) -> void:
	if item == _item and amount == _amount and is_selected == _is_selected and is_locked == _is_locked:
		return
	_item = item
	_amount = amount
	_is_selected = is_selected
	_is_locked = is_locked
	queue_redraw()


func show_icon(icon: Texture2D, is_selected: bool) -> void:
	if icon == _icon and is_selected == _is_selected:
		return
	_icon = icon
	_is_selected = is_selected
	queue_redraw()
