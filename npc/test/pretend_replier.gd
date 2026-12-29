extends Replier
## Stands in for the AI model in checks: does what a check tells it to, and writes down what
## it was asked.

var ready_now: bool = true
var asked: Array[String] = []
var talk: Array[Dictionary] = []
var summaries: Array[String] = []
var opened: int = 0
var stops: int = 0
var cancels: int = 0
var sums: int = 0
var question: String = ""


func is_ready() -> bool:
	return ready_now


func ask(message: String) -> bool:
	asked.append(message)
	question = message
	ready_now = false
	return true


func stop() -> void:
	stops += 1


func cancel() -> void:
	cancels += 1


func open_talk(_sheet: String, summary: String, from: Array[Dictionary]) -> void:
	opened += 1
	summaries.append(summary)
	talk = from.duplicate()


func messages() -> Array[Dictionary]:
	return talk.duplicate()


func forget_last() -> void:
	talk.resize(talk.size() - 2)


func summarize() -> bool:
	if talk.is_empty():
		return false
	sums += 1
	ready_now = false
	return true


func finish(text: String) -> void:
	if not text.is_empty():
		talk.append({"role": "user", "text": question})
		talk.append({"role": "assistant", "text": text})
	ready_now = true
	replied.emit(text, {})
	if ready_now:
		became_ready.emit()


func be_ready() -> void:
	ready_now = true
	became_ready.emit()


func answer(text: String) -> void:
	words_written.emit(text)
	finish(text)


func sum_up(text: String) -> void:
	ready_now = true
	summarized.emit(text)
	became_ready.emit()
