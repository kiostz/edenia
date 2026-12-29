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

@export_group("Memory of earlier talks")
## Most characters in the summary of a talk.
@export var summary_length: int = 200
## Asks the model for the summary, as one more message at the end of a talk.
@export_multiline var summary_request: String = "Stop talking as Kiostz now. In one short sentence, write what the player said about themselves: first their name if they told it, then what they like or want. Then write what they asked about. Begin with: The player"
## Goes in front of the next talk's first message.
@export var memory_line: String = "(Your note from earlier talks: %s)"

@export_group("Model")
## Beside the game's program, where players get the model with the game. Looked in first.
@export var folder_beside_program: String = "ai_models"
@export_dir var model_folder: String = "user://ai_models"
## With less available memory than this, in MB, the model isn't loaded.
@export var least_memory_mb: int = 1500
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
