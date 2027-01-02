class_name TalkTurns
extends RefCounted
## On the host: who talks with which NPC. Each NPC talks with one player at a time, until
## that player ends the talk, leaves, or is silent for too long. NPCs and players are numbers.

var _silence: float
var _turns: Dictionary[int, Turn] = {}


func _init(silence: float) -> void:
	_silence = silence


## The player who talks with `npc`, or `TalkLine.NOBODY`.
func player_of(npc: int) -> int:
	return _turns[npc].player if _turns.has(npc) else TalkLine.NOBODY


## The NPCs someone talks with.
func taken() -> Array[int]:
	return _turns.keys()


## True if `player` has the turn now.
func take(npc: int, player: int, now: float) -> bool:
	if _turns.has(npc):
		return _turns[npc].player == player
	for other: int in _turns:
		if _turns[other].player == player:
			return false
	_turns[npc] = Turn.new(player, now)
	return true


## Whether `player` may ask now: in their turn, and not before the last question is answered.
func ask(npc: int, player: int, now: float) -> bool:
	if player_of(npc) != player or _turns[npc].is_asked:
		return false
	_turns[npc].is_asked = true
	_turns[npc].since = now
	return true


## Whether an answer to `player` is awaited. A finished one ends the question.
func answer(npc: int, player: int, is_finished: bool, now: float) -> bool:
	if player_of(npc) != player or not _turns[npc].is_asked:
		return false
	_turns[npc].is_asked = not is_finished
	_turns[npc].since = now
	return true


## True if `player` had the turn.
func end(npc: int, player: int) -> bool:
	return player_of(npc) == player and _turns.erase(npc)


## An NPC whose player has been silent for too long, or -1. An answer that doesn't go on counts
## as silence too, so nobody keeps an NPC by asking alone.
func silent(now: float) -> int:
	for npc: int in _turns:
		if now - _turns[npc].since >= _silence:
			return npc
	return -1


class Turn extends RefCounted:
	var player: int
	var since: float
	var is_asked: bool = false

	func _init(whose: int, now: float) -> void:
		player = whose
		since = now
