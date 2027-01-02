# npc

Characters the computer plays. Kiostz stands on the full test level: the player walks up, talks, and gets replies from an AI model on the device, or written ones when no model can run.

## Files

- `npc.tscn`, `npc.gd`: `Npc`, the character: body, picture, name label, bubble, the area that notices the player and the one that takes clicks. Place it under `Sorted`, set `sheet` and `replies`, and add it to `npcs` of the level's `LevelHud`.
- `talk_button.tscn`, `talk_button.gd`: `TalkButton`, the button over the nearest NPC in reach, and the `interact` key. While another player talks with the NPC it says so and does nothing.
- `npc_talk.gd`: `NpcTalk`, the rules of a talk: what is sent and shown, the wait, blocked words, the summary, the change to written replies.
- `replier.gd`: `Replier`, what `NpcTalk` knows of whoever answers. `ai_replier.gd`: `AiReplier`, the AI model; the only script that names the add-on `LocalAi`. `written_replier.gd`: `WrittenReplier`, our own lines.
- `npc_sheet.gd` / `kiostz.tres`: `NpcSheet`, what the model is told. `written_replies.gd` / `kiostz_replies.tres`: `WrittenReplies`, the lines and the words that call for them.
- `npc_tuning`, `ai_tuning`, `npc_bubble`, `blocked_words` (`.tres`): reach, times and sizes; model, lengths and prompts; the bubble; the list of words. Change numbers and texts here, never in code.
- `key_names.gd`: `KeyNames`, the player's keys for `{jump}` and the like in sheets and lines. `reply_text.gd`: `ReplyText`, cleans and cuts a reply.
- `testplay_ai_trial.tscn`: a test screen for the model alone, with the 30 questions of `trial_questions`.
- `test/`: `test_npc_talk` (rules, with `pretend_replier.gd`), `test_npc_in_level` (keys and screen), `test_ai_replier` (with a pretend add-on), `test_load_npcs` and `test_load_ai` (load tests).

## How it works

- `LevelHud` connects everything ([world](../world/AGENTS.md)): `Npc` and `TalkButton` say who, `ChatField` brings the messages, `NpcTalk` says what to show.
- While playing together an NPC talks with one player at a time, and everybody sees the questions and the answers being written. `SharedTalk` of [world](../world/AGENTS.md) asks the host for the turn before the field opens; `NpcTalk` knows nothing of it. Each player's own device writes the answers to them.
- While the NPC says something, the grey button hides, and Talk is below the feet: over the head it would cover the answer.
- The label says "(AI)" also after an AI answer from another player's device.
- The model loads when the player first comes near an NPC, and stays until the level closes.
- The model may still be busy with an old reply or a summary. So `NpcTalk` writes down what is wanted, and `_go_on()` hands over one step each time the replier is ready. Words that arrive when nothing was asked are ignored.
- Only whole words are shown, each checked first, so a blocked word is never seen in part.
- The model copies sentences it finds in the talk, and then gets stuck on them. So `AiReplier` holds back a sentence that starts like an earlier one of 12 letters or more. If it is the same, a first sentence means asking once more without the talk, and a second one is left out. A reply that repeats anyway isn't kept in the talk.
- After a talk the model writes a summary, which goes in front of the next talk's first message. Until it is there, the last talk's real messages are used. All of it is gone when the level closes.
- When the model fails, written replies take over until the level closes, for the open question too.
- The model reads only what is new. When the start of a talk changes it reads the talk again from the sheet on, so three exchanges are dropped at once at the 7th.
- What the model writes is text to show. Nothing in the game acts on it.
- `Npc.input_event` comes only after controls had their chance, so a button over an NPC wins. Fingers are read as touches; Godot's extra mouse events from them are skipped. It comes after the map too, so `LevelHud` asks `is_at()` first and leaves such a press alone ([building](../building/AGENTS.md)).
- The add-on and the model are not in git: run `addons/local_ai/setup.sh`. The game looks for the model in `ai_models` beside the program, then in `user://ai_models`.

## Used by other features

- `world/level_hud.tscn` holds `TalkButton` and `NpcTalk`; `world/testplay_full_level.tscn` holds Kiostz.
- It uses `ChatMessage`, `SpeechBubble` and `ChatTuning` of [chat](../chat/AGENTS.md), the player's pictures, and `ControlsPage.key_name()` of [ui](../ui/AGENTS.md).

## Decisions

- Our own add-on runs the model ([0009](../docs/adr/0009-own-ai-add-on.md)). Cost if wrong: the inside of one replier. (2026-12-29)
- The model runs on the player's device ([0008](../docs/adr/0008-npc-ai-on-the-device.md)). Cost if wrong: another replier. (2026-12-29)
- Kiostz uses the small model, Qwen3.5 0.8B, without having to pass the trial first. Cost if wrong: another file name, and wrong answers until then. (2026-12-30)
- Players get the model with the game, from the store. Cost if wrong: a download screen and hosting. (2026-12-30)
- Talking is its own input action, E at the start ([0007](../docs/adr/0007-interact-input-action.md)). Cost if wrong: players relearn a key. (2026-12-30)
- Default: a reply is drawn in front of the player's own bubble, which can hide part of it. Both are in the chat panel. Cost if wrong: one number. (2026-12-30)
- Default: the sheet describes how Kiostz talks and tells them not to introduce themselves. With "a friendly local guide" and "stay Kiostz", the model recited that. Cost if wrong: a text. (2026-12-30)
- Default: how freely the model picks words stays at 0.3. At 0.7 it made up facts. Cost if wrong: one number. (2026-12-30)
- Default: a blocked word counts only as a whole word, with simple disguises. Cost if wrong: some get through; a release needs a stronger check. (2026-12-30)
- Default: below 1,500 MB of available memory, written replies. Cost if wrong: one number. (2026-12-30)
- An NPC talks with one player at a time, until that player ends the talk, over one question per turn and over several answers at once. Everybody sees the answer being written. Cost if wrong: `TalkTurns`. (2027-01-02)
- Default: 60 seconds without a question, or without more of an answer, end a talk while together. Typing doesn't count, so a changed game can't keep the NPC that way. Cost if wrong: one number. (2027-01-02)
- Default: a question with a blocked word shows to everyone, like a chat message. Cost if wrong: one condition. (2027-01-02)

## Scaling

| Frame time on the desktop PC, median (p95) | 1 NPC | 4 NPCs |
|---|---|---|
| Out of reach | 0.50 (0.60) ms | 0.53 (0.66) ms |
| In reach | 0.54 (0.65) ms | 0.56 (0.68) ms |
| Replies growing | 0.57 (0.72) ms | 0.66 (1.04) ms |

- Measured without the model. The small model on the PC (i7-14700F): first word 0.08 s median, whole reply 0.5 s median and 1.1 s at most, the program at most 1,058 MB. Budgets for frame time and memory: `.claude/rules/performance.md`; reply time has none. Phones NOT MEASURED. Bubbles whose text changes break first, and only one NPC talks at a time.
- Players who want the same NPC: with 2 the wait is short, with 8 it can be minutes. More NPCs help, as each has a turn of its own.
- Exchanges the model sees: 6. At 24, reading the talk again after a drop takes about 2 seconds on the PC.
- Knowledge: about 300 words. Past about 1,000, send only what fits the question.
- Models in memory: one, about 1 GB, however many NPCs.
- The small model is weak at summaries: in a small try it kept the player's name in 2 of 4, and once took a friend's name for the player's.

## More

- [the add-on](../addons/local_ai/README.md)
