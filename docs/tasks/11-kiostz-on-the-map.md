# Task 11: walk up to Kiostz and talk with them

**State:** done
**Date:** 2026-12-30
**Size:** slice 2 of [Kiostz](../specs/2026-12-29-npc-kiostz.md)
**Read first:** `AGENTS.md` and all of `.claude/rules/`; the spec above; [0007](../adr/0007-interact-input-action.md), [0008](../adr/0008-npc-ai-on-the-device.md), [0009](../adr/0009-own-ai-add-on.md); the pages of `npc/`, `chat/`, `world/`, `player/`, `settings/`, `ui/`; "Traps in check scripts" in [task 06](06-change-keys.md)

## Words used

- **Replier**: the part that writes Kiostz's answers. One uses the AI model, one uses lines written by us.
- **Exchange**: one player message and its reply.
- **Sheet**: the text that tells the model who Kiostz is and what they know.
- **Add-on**: our C++ code that runs the model, `addons/local_ai/`.

## Behaviour

**Starting.** Kiostz stands on the grass of the full test level, 5.5 squares east of where the player starts.

1. At 96 pixels or less from an NPC, a Talk button shows over it. With several in range, only the nearest gets it. Distance is from the player's ground position to the NPC's.
2. E, the button, or a click or tap on any NPC in range starts the talk. A click on one out of range does nothing.
3. The button shows the player's own key in front of "Talk" on a computer, and only "Talk" on a phone.
4. It is hidden during a talk, while typing in chat and while the menu is open. E does nothing then.
5. Enter opens normal chat, also beside Kiostz. Kiostz never reacts to it.

**Talking.**

1. The text field opens with `To Kiostz` on the left and an End button on the right. The player stands still; the game runs on.
2. Send or Enter sends 1 to 80 cleaned characters and empties the field, which stays open. An empty message is not sent and the talk goes on.
3. The message shows over the player as in chat. Kiostz's bubble shows "…" at once, then the reply word by word. It stays until the next message or the end of the talk.
4. During a reply the player can type, but Send is grey and Enter keeps the text.
5. The chat panel gets `You: …` when sent and `Kiostz: …` when the reply is complete.
6. End, Esc, Android's back, the chat button in the top bar, or opening the menu ends the talk. An unfinished reply is stopped; the words shown so far go in the panel.
7. On a phone, closing only the keyboard doesn't end it, and neither does a tap beside the field. Tapping the field brings the keyboard back.

**Memory.**

- The AI sees the last 4 to 6 exchanges; at the 7th the oldest three go (built in Task 10).
- At the end of a talk with at least one finished exchange, the AI writes a summary of at most 200 characters in the background. It is told the earlier summary, so the new one includes it. It covers only the exchanges the AI still sees.
- The next talk starts from the summary. If it isn't finished, failed, is empty or holds a blocked word, the real messages of the last talk are used, and the earlier summary is kept.
- Test builds add `Kiostz remembers: …` to the chat panel.
- Everything is forgotten when the level or the game closes.

**When the AI can't answer.**

| What happened | What the player sees |
|---|---|
| No first word 10 seconds after sending, loading included | "Hm, I lost my thought. Ask me again?" The model goes on being used. |
| Loading fails, or the model stops with an error | the written replier answers this question and all later ones until the level closes |
| Add-on or model missing, iPhone, 32-bit, or less than 1,500 MB of memory available | written replies from the start |
| A blocked word in the player's message | the message shows, the AI doesn't get it, Kiostz says a written line |
| A blocked word in the reply | the reply stops before that word and the written line replaces it |

The label reads `Kiostz (AI)` while the model is used, else `Kiostz`. Written replies look the same as others, after a short "…".

**Edges.**

- The first message is sent while the model loads: "…" shows and the question is asked once the model is ready.
- The talk ends during a reply or while "…" shows: the model stops. Its late words are ignored, also in a new talk started at once.
- E and a click in the same frame: one talk starts.
- E is held down: the field stays free of e's. It doesn't start again after the talk ends until E is pressed anew.
- Another NPC is talked to: the same model reads the other sheet. A summary still being written is dropped, and the real messages are kept.
- A key is changed in the menu: the button shows it at once, and the sheet is read again before the next question.
- Walls between player and NPC don't matter. Pause and scene change: the game has none. Closing the level stops and frees the model.

## Controls

| | Desktop | Touch |
|---|---|---|
| Start a talk | E (can be changed, seventh row of the Controls page), or click the button or the NPC | tap the button or the NPC, also with a second finger while the first is on the joystick |
| Send | Enter or the Send button | the Send button or the keyboard's Enter |
| End | Esc or the End button | the End button or Android's back |

New input action `interact` on E, decided in [0007](../adr/0007-interact-input-action.md). No gamepad button.

## Art, sound and saving

- Art: the player's sprites and shadow with a colour over them, until there is art. Button, label and field: plain drawn boxes like the chat's.
- Sound: none in the game yet.
- Saved: only the changed `interact` key, as one more number in the settings file ([0005](../adr/0005-settings-file-and-autoload.md)). A file from before this task still loads: E, or, if the player gave E to another action, that action's start key. Nothing of a talk is saved or logged.

## Not in this task

- Judging the model, the 30 questions, 10-minute talks and phone tests: when the user asks.
- The store packages that carry the model file: with the first real builds. Google's page doesn't say whether our model's format may go in an AI pack; check it then.
- The add-on for Mac: needs a build on a Mac. Until then a Mac shows written replies.
- A second NPC in the level, walking NPCs, voices, actions by the AI, reporting a reply: see the spec.

## How others do it

- [Roblox proximity prompts](https://create.roblox.com/docs/ui/proximity-prompts.md) (docs): a prompt with its key over the thing, only near it, and it can be tapped. We take all three.
- [Godot's Area2D](https://docs.godotengine.org/en/4.8/classes/class_area2d.html) (docs): areas report who enters and leaves. We use one per NPC, and measure distances only for those reported. No game source for picking the nearest was found.
- [Ubisoft's NEO NPC](https://news.ubisoft.com/en-us/article/5qXdxhshJBXoanFZApdG3L) (studio, prototype): writers shape the character, and filters watch what the player types. We take the written sheet and a check on both sides. Their filter isn't described.
- [Less Is More](https://arxiv.org/html/2604.24636v2) (study of a word game on a phone): small models get worse in long talks; always keep a written fallback. Hence the dropped exchanges and the written replies.
- [Steam](https://partner.steamgames.com/doc/sdk/uploading) (docs): files come with the game, and updates fetch only the parts that changed. [Google Play](https://developer.android.com/google/play/on-device-ai) (docs): AI packs up to 1.5 GB; the kinds that download after the install give a real file path, which our add-on needs.
- [Epic's Setup.bat](https://dev.epicgames.com/documentation/en-us/unreal-engine/downloading-source-code-in-unreal-engine) (engine maker) downloads the engine's ready-made files, and [Godot's add-on template](https://github.com/godotengine/godot-cpp-template) publishes built files with a release. We do the same.
- Not found: how a game writes a memory summary or a fallback line.

## Decisions

- Ruled: Kiostz uses the small model, Qwen3.5 0.8B. The rule that a model must pass the trial first is gone; the trial's other tests run when the user asks — the user's call — cost if wrong: another file name, and wrong answers or slow phones until then (2026-12-30)
- Ruled: players get the model with the game, from the store — works offline, nothing to host — cost if wrong: a download screen and hosting (2026-12-30)
- Ruled: teammates get the built add-on as a zip from the repo's GitHub releases page, fetched and checked by `setup.sh`; built files stay out of git — one command, no compiler — cost if wrong: one part of a script (2026-12-30)
- Default: `Replier` becomes the shared parent of both repliers, and `AiReplier` gets the functions under Build. Task 10 had planned to leave it unchanged, but it can't yet write a summary, drop a reply or change its sheet.
- Default: the summary goes in front of the talk's first message, not into the sheet, so the model doesn't read the sheet again.
- Default: Kiostz's bubble is up to 360 pixels wide, the player's stays 240. 160 characters take about 5 lines instead of 8.
- Default: the button lies above the touch joystick's area, so that area can't swallow a tap on it.
- Default: the Controls page calls the action "Talk". Its rows scroll, since seven don't fit in 648 pixels.
- Default: a blocked word counts only as a whole word, so harmless words that contain one pass. Simple disguises (0 for o, 1 for i, 3 for e, @ or 4 for a, $ or 5 for s, 7 for t, and ! for i inside a word) are caught; spaces between letters are not. The list starts with about 40 English words and is a plain file.
- Default: Kiostz's bubble is drawn in front of the player's, which covered the reply when both stood side by side.
- Default: a reply that starts with an earlier sentence is asked once more without the talk (page of `npc/`).
- Default: 1,500 MB of available memory. The model needed about 950 MB on the PC; the rest is a margin. Phones: NOT MEASURED. Unknown counts as enough.

## Build

### Files

| File | Job |
|---|---|
| `project.godot` | the action `interact`: E by its place on the keyboard, dead zone 0.2 as `jump` |
| `settings/settings.gd` | `interact` last in `ACTIONS` |
| `ui/controls_page.gd`, `.tscn` | the name "Talk"; `Rows` inside a `ScrollContainer` with `follow_focus` |
| `ui/game_menu.gd` | `is_phone()` |
| `chat/chat_field.gd`, `.tscn` | the talk mode, below |
| `chat/speech_bubble.gd` | `hold(text)`: one message without an end time, whose text can change without flicker; `let_go()` |
| `npc/npc.gd`, `npc/npc.tscn` | `Npc`: body, picture, label, bubble, near area, tap area |
| `npc/npc_tuning.gd`, `.tres` | `NpcTuning`: the values below |
| `npc/npc_bubble.tres` | a `ChatTuning` with 1 message and 360 pixels |
| `npc/talk_button.gd`, `.tscn` | `TalkButton`: follows the nearest NPC on the screen; reports `chosen(npc)` |
| `npc/npc_talk.gd` | `NpcTalk`: the talk itself, below. No interface |
| `npc/replier.gd` | `Replier`: what both repliers can do |
| `npc/ai_replier.gd` | extends `Replier` |
| `npc/written_replier.gd` | `WrittenReplier`: picks a line by words |
| `npc/written_replies.gd`, `npc/kiostz_replies.tres` | `WrittenReplies`: 8 lines with their words (walk, jump, cave, water, village, brick hall, chat, menu), one for everything else, the lost thought line and the blocked word line |
| `npc/blocked_words.gd`, `.tres` | `BlockedWords`: the list and `holds(text)` |
| `npc/npc_sheet.gd`, `npc/kiostz.tres` | `text(names)` fills in the keys: `{move_up}`, `{jump}`, `{chat}`, `{interact}` and so on |
| `npc/key_names.gd` | `KeyNames.of(settings)`: action to key name, through `ControlsPage.key_name()` |
| `npc/ai_tuning.gd` | the folder beside the program, least memory, summary length |
| `npc/testplay_ai_trial.gd` | passes the key names |
| `world/level_hud.gd`, `.tscn` | holds `TalkButton` and `NpcTalk`, `@export var npcs: Array[Npc]`, connects everything |
| `world/testplay_full_level.tscn` | Kiostz in `Sorted` at (512, 672), given to `LevelHud` |
| `npc/test/test_npc_talk.*`, `npc/test/test_npc_in_level.*`, `npc/test/test_load_npcs.*` | checks and load test |
| `addons/local_ai/setup.sh`, `README.md` | the ready-made zip, below |

The spec, row 11 and the pages of `npc/`, `chat/`, `world/`, `settings/`, `ui/` and `player/` follow in the same commit.

### Npc

```
Npc (StaticBody2D, layer 1: blocks like a tall object)
  Shadow, AnimatedSprite2D (player's, coloured), CollisionShape2D (circle 12, as the player's)
  NameLabel
  SpeechBubble (npc_bubble.tres)
  Near (Area2D, scans the player's layer, circle a little over 96)
  Tap (Area2D, input_pickable, rectangle of the drawing)
```

The player's body is on layer 1 like walls, so `Near` takes only bodies that are a `Player`. Signals: `player_came(npc)`, `player_left(npc)`, `tapped(npc)`. Functions: `say(text)`, `stop_saying()`, `show_ai(on)`, `set_bubble_top_margin()`. It knows nothing of the talk, the field or the panel.

### TalkButton

A `CanvasLayer` on layer 2: above the touch controls (1), below the bar (3). Holds the list of near NPCs, and runs `_process` only while it isn't empty. `static func nearest(at: Vector2, npcs: Array[Npc], reach: float) -> Npc` measures exactly; null if none. `set_enabled(on)` as in `ChatField`. E comes from unhandled key input. It handles touches itself and ignores the mouse events Godot makes from them, as `TouchSlider` does, so a second finger works. It stays on the screen and below the bar.

### NpcTalk

States: `IDLE`, `LISTENING`, `WAITING` (sent, no word shown), `ANSWERING`.

- `prepare(npc)` on first coming near: picks the replier and starts loading. `begin(npc)`, `send(text) -> bool`, `end()`, `advance(delta)`: the clock, called from `_process` while `WAITING`, and by the checks.
- Signals: `reply_changed(text)`, `reply_finished(text)`, `summary_written(text)`, `ai_changed(on)`.
- Shown text ends at the last complete word until the reply is finished. Every complete word goes through `BlockedWords` before it is shown.
- Per NPC it keeps the summary and the last talk's messages.
- `use_replier(replier)` lets the checks give a pretend one.

### Replier

- Signals: `became_ready` (each time a question can be asked), `words_written(words)`, `replied(text, numbers)`, `failed(reason)`, `summarized(text)`.
- `is_ready()`, `ask(text) -> bool`, `stop()` (keeps what is written), `cancel()` (keeps nothing, reports no reply), `open_talk(sheet_text, summary, messages)`, `messages()`, `summarize() -> bool`, `close()`.
- `AiReplier.can_run(tuning) -> bool`: the class exists, a model file is found, enough memory is available. The first folder with the file wins: `ai_models` beside the program, then `user://ai_models`.
- `open_talk()` with another sheet text reads that sheet ahead with the add-on's `prepare()`. The model is not loaded again. The C++ code doesn't change.
- `summarize()` asks for the summary as one more message, whose exchange isn't kept.

### ChatField in a talk

- `open_talk(npc_name)`. Its messages come by `talk_message(text)`, the end by `talk_ended`. `typing_changed` comes as in chat, so `LevelHud` switches the player and touch controls as before.
- `set_can_send(on)`. While off, Send is grey and Enter keeps the text.
- Differences from chat: Enter keeps editing (`keep_editing_on_text_submit`); Esc is taken in `_input()` and ends the talk; losing the keyboard or the focus doesn't close it; a touch outside is ignored. If the field isn't being edited, Enter starts editing again.
- `toggle()` and `set_enabled(false)` end the talk.

### setup.sh

- `setup.sh`: fetches the ready-made zip from the repo's releases page, checks its SHA-256 fingerprint, unpacks it, lists the add-on for Godot, then fetches the small model. No compiler needed.
- If GitHub refuses, as for a private repo without signing in, it prints the page to open in the browser and the folder to put the zip in. Run again, it goes on from there.
- `setup.sh build`: compiles for this PC, what `pc` did. `setup.sh android` stays. `setup.sh models`: both models.
- `setup.sh pack`: makes `local_ai-<number>-windows.zip` from the built files plus the licence texts of llama.cpp, godot-cpp and LLVM, and prints its fingerprint for the script. The user uploads it as release `local-ai-<number>`. A Mac zip later is one more line.

### Engine APIs used

- `Area2D.body_entered`, `body_exited` — https://docs.godotengine.org/en/4.8/classes/class_area2d.html — need `monitoring`; what is seen depends on `collision_mask`.
- `CollisionObject2D.input_event` — https://docs.godotengine.org/en/4.8/classes/class_collisionobject2d.html — for unhandled mouse and touch events; needs `input_pickable` and a collision layer. It doesn't say whether controls come first: a check covers it.
- `LineEdit.keep_editing_on_text_submit`, `editing_toggled`, `edit()` — https://docs.godotengine.org/en/4.8/classes/class_lineedit.html — Enter then doesn't end editing.
- `CanvasLayer.layer` — https://docs.godotengine.org/en/4.8/classes/class_canvaslayer.html — equal layers draw in no fixed order, so the button gets its own number.
- `ScrollContainer.follow_focus` — https://docs.godotengine.org/en/4.8/classes/class_scrollcontainer.html — scrolls to the focused row, also a nested one.
- `OS.get_memory_info`, `get_executable_path`, `is_debug_build` — https://docs.godotengine.org/en/4.8/classes/class_os.html — `available` in bytes, -1 if unknown; `is_debug_build` is true in the editor and test builds.

Tuning values (in `npc/npc_tuning.tres`; the last three in `npc/ai_tuning.tres`):

| Value | Start | Unit |
|---|---|---|
| reach | 96 | pixels |
| wait for the first word | 10 | seconds |
| "…" before a written reply | 0.5 | seconds |
| button size | 112 by 48 | pixels |
| button above the ground position (over the label) | 92 | pixels |
| label text size | 16 | pixels |
| summary length | 200 | characters |
| least available memory | 1500 | MB |
| model folder beside the program | `ai_models` | |

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| NPCs in a level | 1 | 4 | with a model each, memory; ours share one | an area per NPC reports the player ([Area2D](https://docs.godotengine.org/en/4.8/classes/class_area2d.html)); distances only for near ones |
| NPCs near at once | 1 | 4 | taps on overlapping pictures | the nearest gets the button; fine until dozens stand in one spot |
| Exchanges the AI sees | 6 | 24 | the first word, about 2 seconds on the PC at 24 (Task 10) | three dropped at once |
| Written replies | 9 | 36 | the wrong line is picked | words per line, the most matches win; past about 40 give words a weight |
| Blocked words | 40 | 160 | nothing measurable: one lookup per word | a dictionary, made once |

## Tests first

`test_npc_talk`, no level, with a pretend replier and a pretend add-on, within 120 frames:

- `nearest()`: 96 → found; 97 → none; two at 50 and 60 → the one at 50; none near → null.
- Messages: 0 characters or spaces → not sent; 1 and 80 → sent; 81 → not sent; during a reply → refused.
- Shown text: "Hello wor" → "Hello"; finished → all of it.
- Clock: 9.99 seconds without a word → still waiting; 10.01 → the lost thought line, and the next question goes to the model; a first word at 9.99 → no line, however long the rest takes. The late reply of a cancelled question changes nothing.
- Sent while loading → asked once ready.
- Every row of the table "When the AI can't answer", and the label after each. A failure during a reply → the same question gets a written reply.
- `BlockedWords`: the word alone, in capitals, with a full stop, disguised → blocked; inside a longer harmless word → not. In a message → the replier isn't asked. In a reply → the word is never in any `reply_changed`, also when it arrives in two pieces.
- Ending: before the first word, during a reply, twice in a row, and starting again at once.
- Summary: 200 and 201 characters; none after a talk without an exchange; back before it is ready → last messages; failed, empty or blocked → last messages and the old summary; the second summary's request holds the first.
- 6th and 7th exchange with a summary → the summary is still in the first message.
- Keys: jump on K → the sheet and the written jump line say K; no `{` is left in any text.
- Written replies: one question per line, one that fits none, one that fits two.
- Folder beside the program before `user://`; memory of 1,499 and 1,500 MB, and unknown.

`test_npc_in_level`, on the small map with two NPCs, simulated keys and a pretend replier:

- E in range starts; out of range, in the menu, in chat and during a talk it does nothing. E typed in the field is only a letter. A changed key works and shows on the button.
- Enter beside Kiostz opens normal chat, and nobody answers.
- The field stays open after sending; Enter during a reply keeps the text; Esc, End, the back button, the chat button and the menu each end the talk once; a closed keyboard doesn't.
- The player can't walk during a talk and can afterwards. Kiostz blocks the way, also in a jump.
- Bubbles: "…", growing text, 160 characters on the screen near the top and in each corner, gone at the end. The panel's lines.

Added to existing checks: the seventh action, an old settings file with and without E in use, and the Controls page inside 648 pixels.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke, with the add-on | `smoke` (project.md) | last line `smoke: pass` | pass, 77 of 77 |
| Smoke, without it | `smoke` on a copy without `local_ai.gdextension`, `windows/`, `android/` | last line `smoke: pass` | pass, 77 of 77 |
| Talk rules | `npc/test/test_npc_talk.tscn`, headless | no error | pass, 103 checks |
| In the level | `npc/test/test_npc_in_level.tscn`, headless | no error | pass, 75 checks |
| Real model in the level | real window, full test level: three questions, end, summary, talk again | replies come, the panel shows the summary, the label says (AI) | replies come (first word 0.1 to 0.2 s, 1.2 to 2.0 s for the first question), label and summary show. The summaries themselves are often wrong: see the page of `npc/` |
| Repeated sentences | real model, two scripted talks of 8 messages (teasing, facts), 4 runs each | hardly any reply holds a sentence said before | found by the user: 22 of 64 before, 1 of 64 after; the rule itself is in `test_ai_replier` |
| Without the model | rename the model file, the same three questions | written replies, label `Kiostz`, no error printed | pass |
| Look | real window at 1152 by 648 and 1404 by 648: button, field, long reply near the top edge, Controls page | nothing cut off or covered; screenshots shown to the user | seen at both sizes; the reply was covered by the player's bubble, fixed |
| Touch controls | real window, `world/testplay_phone.tscn`: tap button and NPC, also with a second finger while the joystick is held; Send; End | each works | pass |
| Taps on the NPC | the same window: a control lies over the NPC | only the control reacts | pass |
| Clean end | close the level while the model loads, writes and sums up | exit code 0 within 2 seconds | pass: exit 0 in all three, no errors |
| Setup without a compiler | `setup.sh` in a fresh copy, with the zip already in the download folder | the add-on works, nothing is compiled | pass, 2 seconds; the add-on loads |
| Setup, wrong zip | change one byte of the zip | it stops and names the file | pass |
| Setup from the releases page | after the user has uploaded the zip | downloads, or names the page and folder | names the page and folder; the download itself waits for the upload |
| Load, expected count | `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://npc/test/test_load_npcs.tscn -- --count=1`: at rest, near, during a reply | recorded, budget NOT SET | 0.50, 0.54, 0.57 ms median on the PC; budget NOT SET |
| Load, 4 times | the same with `--count=4` | recorded | 0.53, 0.56, 0.66 ms median |
| Phone: field above the keyboard, Android's back, memory, heat | a real phone | NOT MEASURED until the user asks and there is an Android build | |
| Feature pages | read the six pages against the diff | every line is true, and Decisions hold this task's rulings | done |
| Mac low-end run | needs the Mac | NOT MEASURED | |
| Feel | the user plays `world/testplay_full_level.tscn` | the user says yes | "ok for now" (2026-12-30) |
