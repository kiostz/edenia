class_name FarPunches
extends Node2D
## The sound of other players' punches, each from the block it hit: quieter with distance
## from the middle of the screen, until it is silent.

var _tuning: BuildingTuning
## Used in turn: a new punch ends the oldest one.
var _sounds: Array[AudioStreamPlayer2D] = []
var _next: int = 0


func _init(sound: AudioStream, tuning: BuildingTuning) -> void:
	_tuning = tuning
	for index: int in tuning.far_punches:
		var player: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
		player.stream = sound
		player.volume_db = tuning.punch_volume
		player.max_distance = tuning.far_punch_reach
		_sounds.append(player)
		add_child(player)


func punch(at: Vector2) -> void:
	var player: AudioStreamPlayer2D = _sounds[_next]
	_next = (_next + 1) % _sounds.size()
	player.position = at
	player.pitch_scale = randf_range(1.0 - _tuning.punch_pitch, 1.0 + _tuning.punch_pitch)
	player.play()
