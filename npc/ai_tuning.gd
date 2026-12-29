class_name AiTuning
extends Resource
## Values for talking with an NPC that an AI model answers for.

## Most characters in the player's message.
@export var message_length: int = 80
## Most characters and sentences in a reply as it is shown.
@export var reply_length: int = 160
@export var reply_sentences: int = 2
## Most exchanges the model sees. One more drops the oldest `exchanges_dropped` at once:
## each time the start of a talk changes, the model has to read all of it again.
@export var exchanges_kept: int = 6
@export var exchanges_dropped: int = 3

@export_group("Model")
@export_dir var model_folder: String = "user://ai_models"
@export var small_model: String = "Qwen3.5-0.8B-Q4_K_M.gguf"
@export var large_model: String = "Qwen3.5-2B-Q4_K_M.gguf"
## Processor threads the model may use.
@export var threads: int = 4
## Most tokens (pieces of words) the model can see: sheet, talk and reply together.
@export var context: int = 2048
@export var reply_tokens: int = 60
## How freely the model picks words. 0 is always the likeliest one.
@export var temperature: float = 0.3
@export var top_p: float = 0.8
@export var top_k: int = 20


## What the add-on needs to load a model. `random_seed` below 0 means a new one each time.
func model_options(random_seed: int = -1) -> Dictionary:
	var options: Dictionary = {
		"threads": threads, "context": context, "max_tokens": reply_tokens,
		"temperature": temperature, "top_p": top_p, "top_k": top_k,
	}
	if random_seed >= 0:
		options["seed"] = random_seed
	return options
