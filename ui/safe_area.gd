class_name SafeArea
extends RefCounted
## The space to keep free at each screen edge for a phone's notch, rounded corners and
## home line.


## Left, top, right and bottom in game pixels, never below 0. `safe` and `window` are in
## window pixels; `scale` is how many of those one game pixel takes.
static func insets(safe: Rect2, window: Vector2, scale: Vector2) -> Vector4:
	return Vector4(
		maxf(0.0, safe.position.x / scale.x),
		maxf(0.0, safe.position.y / scale.y),
		maxf(0.0, (window.x - safe.end.x) / scale.x),
		maxf(0.0, (window.y - safe.end.y) / scale.y)
	)


## The insets for `viewport` now. Zero on computers: there Godot reports the desktop
## without its taskbar, which says nothing about our window.
static func current(viewport: Viewport) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	return insets(
		Rect2(DisplayServer.get_display_safe_area()),
		Vector2(DisplayServer.window_get_size()),
		viewport.get_final_transform().get_scale()
	)
