class_name Replier
extends Node
## Answers a player as one NPC. `NpcTalk` knows only this; where the words come from is up
## to each replier. What it reports is text to show, nothing else.

## A question can be asked: after getting ready, and after each reply or summary.
@warning_ignore("unused_signal")
signal became_ready
## More of the reply. Only for showing it early: `replied` brings the final text.
@warning_ignore("unused_signal")
signal words_written(words: String)
@warning_ignore("unused_signal")
signal replied(text: String, numbers: Dictionary)
## The replier can't go on. What was asked gets no reply.
@warning_ignore("unused_signal")
signal failed(reason: String)
## The summary that `summarize()` asked for. Empty if nothing came of it.
@warning_ignore("unused_signal")
signal summarized(text: String)


func is_ready() -> bool:
	return false


## False if the message can't be asked now.
func ask(_message: String) -> bool:
	return false


## Ends the reply. What is written so far is reported by `replied`.
func stop() -> void:
	pass


## Ends the reply or summary as if it had never been asked. Only `became_ready` follows.
func cancel() -> void:
	pass


## Starts a talk, only while ready: as whom, what is remembered from earlier talks, and the
## messages to go on from. It may take a while; `became_ready` says when it is done.
func open_talk(_sheet_text: String, _summary: String, _messages: Array[Dictionary]) -> void:
	pass


## The talk so far: a player's message and its reply, in turns, each `{role, text}`.
func messages() -> Array[Dictionary]:
	return []


## Takes the last exchange out of the talk.
func forget_last() -> void:
	pass


## Sums up the talk and what was remembered before it. False if there is nothing to sum up
## or it can't be done now.
func summarize() -> bool:
	return false


func close() -> void:
	pass
