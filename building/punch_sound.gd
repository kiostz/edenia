class_name PunchSound
extends AudioStreamPlayer
## One sound of the player's own punches.

## A sound can be longer than the time between two punches.
const AT_ONCE: int = 3


func _init(sound: AudioStream, volume: float) -> void:
	stream = sound
	volume_db = volume
	max_polyphony = AT_ONCE


## A little higher or lower each time, or a held press sounds like a machine.
func punch(pitch_change: float) -> void:
	pitch_scale = randf_range(1.0 - pitch_change, 1.0 + pitch_change)
	play()
