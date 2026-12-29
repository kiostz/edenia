# npc

Characters the computer plays. So far only the AI trial: a test screen to talk to Kiostz, whose replies an AI model on the device writes.

## Files

- `npc_sheet.gd` / `kiostz.tres`: `NpcSheet`, what the model is told: name, personality, knowledge.
- `ai_tuning.gd` / `ai_tuning.tres`: lengths, exchanges kept, the model files and their settings. Change numbers here, never in code.
- `ai_replier.gd`: `AiReplier`, a node that answers as one NPC. The only script that names the add-on `LocalAi`.
- `reply_text.gd`: `ReplyText`, cleans and cuts a reply. No nodes.
- `testplay_ai_trial.tscn`: the test screen. `trial_questions.gd` / `trial_questions.tres`: its 30 questions.
- `test/test_ai_replier.tscn`: automatic checks with a pretend add-on. `test/test_load_ai.tscn`: load test on the full test level.

## How it works

- `start()` loads a model in the background, then the model reads the sheet ahead. `ready_to_talk` means a question can be asked.
- `ask()` sends the sheet, the talk so far and the question. `words_written` brings the reply early; `replied` brings the final text, which is what the talk keeps.
- A reply is stopped once 2 sentences or more than 160 characters are written, then cut.
- The model reads only what is new. When the start of a talk changes it reads the talk again from the sheet on, so three exchanges are dropped at once at the 7th.
- What the model writes is text to show. Nothing in the game acts on it.
- The add-on and the models are not in git: run `addons/local_ai/setup.sh`. Without them `is_installed()` is false or `failed` says why, and the game goes on.

## Used by other features

- Nothing yet. It uses `ChatMessage` of [chat](../chat/AGENTS.md).

## Decisions

- Our own add-on runs the model ([0009](../docs/adr/0009-own-ai-add-on.md)). Cost if wrong: the inside of one replier. (2026-12-29)
- The model runs on the player's device ([0008](../docs/adr/0008-npc-ai-on-the-device.md)). Cost if wrong: another replier. (2026-12-29)
- Kiostz uses the small model, Qwen3.5 0.8B, for now. Cost if wrong: another file name. (2026-12-30)

## Scaling

- Exchanges the model sees: 6. At 24, reading the talk again after a drop takes about 2 seconds on the PC.
- Knowledge: about 300 words. Past about 1,000, send only what fits the question.
- Models in memory: one, 1 to 2 GB.

## More

[Spec](../docs/specs/2026-12-29-npc-kiostz.md), [Task 10](../docs/tasks/10-ai-trial.md), [the add-on](../addons/local_ai/README.md)
