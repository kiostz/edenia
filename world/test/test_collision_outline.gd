extends Node2D
## Automatic checks of the ` key's views on both maps: collision boxes, hitboxes, squares,
## nothing.
## Drawing without errors is all that is checked, not the look.

var _finished: bool = false

@onready var _outlines: Array[CollisionOutline] = [
	$TestplayFullLevel/CollisionOutline, $TestplaySmallMap/CollisionOutline,
]


func _ready() -> void:
	@warning_ignore("missing_await")
	_run()


func _exit_tree() -> void:
	if not _finished:
		push_error("collision outline: the checks did not finish")


func _run() -> void:
	await get_tree().process_frame
	for view: CollisionOutline.View in [
		CollisionOutline.View.COLLISION, CollisionOutline.View.HIT,
		CollisionOutline.View.SQUARES, CollisionOutline.View.NOTHING,
	] as Array[CollisionOutline.View]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = KEY_QUOTELEFT
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for outline: CollisionOutline in _outlines:
			if outline._view != view or outline.visible != (view != CollisionOutline.View.NOTHING):
				push_error("collision outline: view %d instead of %d" % [outline._view, view])
		await get_tree().process_frame
		await get_tree().process_frame
	_finished = true
	print("collision outline: checks done")
