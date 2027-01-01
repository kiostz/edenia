class_name LoadingCover
extends CanvasLayer
## Hides a level while its saved map is put back, and keeps every press from it. Last in the
## scene, so it gets input first.


func _input(event: InputEvent) -> void:
	# What was let go must still arrive, or it would stay pressed.
	if visible and event.is_pressed():
		get_viewport().set_input_as_handled()
