class_name ItemPicture
extends RefCounted
## Draws an item's icon and amount the same way in slots and piles.

const OUTLINE: Color = Color(0.1, 0.1, 0.1)


## The icon in the middle of `box`, as large as fits without changing its shape.
static func draw_icon(on: CanvasItem, item: ItemKind, box: Rect2) -> void:
	var size: Vector2 = item.icon.get_size()
	size *= minf(box.size.x / size.x, box.size.y / size.y)
	on.draw_texture_rect(item.icon, Rect2(box.get_center() - size / 2.0, size), false)


## The amount with its last sign ending at `corner`.
static func draw_amount(on: CanvasItem, amount: int, corner: Vector2, text_size: int) -> void:
	var font: Font = ThemeDB.fallback_font
	var text: String = str(amount)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
	var at: Vector2 = corner - Vector2(width, font.get_descent(text_size))
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, 6, OUTLINE)
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size)
