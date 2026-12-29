class_name JumpMotion
extends RefCounted
## Feet height of one player: jumping, falling and standing on low objects.
## Holds no nodes, input or drawing, so a server can run the same rules.

enum State { GROUND, STANDING, AIR }

var state: State = State.GROUND
## Height of the feet above the ground, in pixels.
var feet: float = 0.0
## Upward speed in pixels per second; negative while falling.
var speed: float = 0.0
var take_off_speed: float
## Downward pull in pixels per second squared.
var gravity: float


func _init(jump_height: float, jump_time: float) -> void:
	take_off_speed = 4.0 * jump_height / jump_time
	gravity = 8.0 * jump_height / (jump_time * jump_time)


## Advances one physics tick. `surface` is the height of what is under the feet, never
## above them: 0 for the ground, or the top of a low object.
func step(delta: float, jump_pressed: bool, surface: float) -> void:
	if state != State.AIR and jump_pressed:
		speed = take_off_speed
		state = State.AIR
	elif state == State.STANDING and surface < feet:
		speed = 0.0
		state = State.AIR
	if state != State.AIR:
		return

	# The exact step for constant gravity, so the peak doesn't depend on the tick rate.
	var next: float = feet + speed * delta - 0.5 * gravity * delta * delta
	speed -= gravity * delta
	if speed <= 0.0 and next <= surface:
		feet = surface
		speed = 0.0
		state = State.STANDING if surface > 0.0 else State.GROUND
	else:
		feet = next
