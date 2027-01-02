class_name TalkQueue
extends RefCounted
## When the lines of one player may go on. Messages and questions share a pace, and so do
## wishes for a turn and growing answers each. Too early, a line waits, and nothing overtakes
## it. The player's own device and the host each have one, so that lines which the connection
## pushed together aren't lost.

## Messages and questions that may wait are counted apart; this is for all lines together.
const MOST_IN_ALL: int = 16

var _pace: float
var _growing_pace: float
var _most_waiting: int
var _waiting: Array[TalkLine] = []
var _next_words: float = -INF
var _next_wish: float = -INF
var _next_growing: float = -INF


func _init(tuning: OnlineTuning) -> void:
	_pace = tuning.line_pace
	_growing_pace = 1.0 / tuning.answers_per_second
	_most_waiting = tuning.most_lines_waiting


## False if too many wait already; the line is gone then. `now` is in seconds.
func add(line: TalkLine, now: float) -> bool:
	# An answer holds all of what it was before.
	if line.is_answer() and not _waiting.is_empty() and _waiting[-1].kind == TalkLine.Kind.GROWING:
		_waiting[-1] = line
		return true
	if _is_words(line) and not (_waiting.is_empty() and now >= _next_words):
		if _waiting.filter(_is_words).size() >= _most_waiting:
			return false
	if _waiting.size() >= MOST_IN_ALL:
		return false
	_waiting.append(line)
	return true


## The next line that may go on now, or null. Ask again until nothing comes.
func next(now: float) -> TalkLine:
	if _waiting.is_empty():
		return null
	var line: TalkLine = _waiting[0]
	if _is_words(line):
		if now < _next_words:
			return null
		_next_words = now + _pace
	elif line.kind == TalkLine.Kind.WANTS_TURN:
		if now < _next_wish:
			return null
		_next_wish = now + _pace
	elif line.kind == TalkLine.Kind.GROWING:
		if now < _next_growing:
			return null
		_next_growing = now + _growing_pace
	_waiting.remove_at(0)
	return line


func _is_words(line: TalkLine) -> bool:
	return line.kind == TalkLine.Kind.SAID or line.kind == TalkLine.Kind.ASKED
