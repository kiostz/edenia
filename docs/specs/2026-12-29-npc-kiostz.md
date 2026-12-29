# Kiostz, a guide players can talk to

**Status:** approved 2026-12-29
**Date:** 2026-12-29
**Decision records:** [0007 interact input action](../adr/0007-interact-input-action.md) (Accepted), [0008 NPC AI on the device](../adr/0008-npc-ai-on-the-device.md) (Accepted), [0009 our own AI add-on](../adr/0009-own-ai-add-on.md) (Accepted)
**Mockups:** [starting a talk](../mockups/2026-12-29-npc-talk-start.html), [Talk button or wrench](../mockups/2026-12-29-npc-talk-button-or-wrench.html), [where the AI runs](../mockups/2026-12-29-npc-ai-where-it-runs.html), [talk layout](../mockups/2026-12-29-npc-talk-layout.html)

## Goal

The player walks up to Kiostz, a local guide, types a question in their own words and gets an answer written by an AI model. The model runs inside the game: no internet, no API key and no cost per message.

Whether this works well enough on a phone is unknown. An AI trial answers that before Kiostz is built.

## Words used

- **NPC**: a character the game controls.
- **Model**: the file that holds the AI. It is open, so it can ship with the game.
- **Talk**: everything from opening the text field for an NPC until it is closed.
- **Exchange**: one player message and its reply.
- **Written reply**: a line written by us, used when the AI can't answer.

All sizes are game pixels in the 1152 by 648 base window. Every number here lives in a tuning `Resource`.

## Starting a talk

1. Within 96 pixels (1.5 squares) of an NPC, a Talk button shows over it. With several in range, only the nearest NPC gets the button.
2. Three ways to start: press E, tap or click the button, or tap or click any NPC in range, nearest or not.
3. The text field opens, marked `To Kiostz`.
4. Enter still opens normal chat, even beside an NPC. NPCs never react to normal chat.
5. The button is hidden during a talk, while typing in chat and while the menu is open. E does nothing then.

## During a talk

- The player stands still, as when typing in chat. The game keeps running.
- Sending keeps the field open and empties it. A message is at most 80 characters and is cleaned the way chat cleans it. An empty one is not sent.
- The player's message appears in a bubble over the player. Kiostz's bubble shows "…" at once, then the reply as it is written.
- The reply stays until the next message or the end of the talk. It is at most 2 sentences and 160 characters: a longer one is cut at the last full sentence, or at the last word with "…".
- Both sides also appear in the chat panel, as `You: …` and `Kiostz: …`.
- One reply at a time. The next message can be typed while Kiostz answers, but not sent until the reply is complete.
- **Ending:** the End button, Esc or Android's back. Opening the menu ends the talk too. On a phone, closing only the keyboard does not: tapping the field brings it back. An unfinished reply is stopped.

## Who Kiostz is

- A friendly local guide who knows the test map and the controls. "They" in all text.
- Two short written sheets say what the AI is told: a **personality sheet** (who they are, how they speak) and a **knowledge sheet** (places on the map, how to walk, jump and chat). Both are data, not code, so another NPC needs only new sheets.
- The controls on the sheet follow the player's own keys. If jump was changed to K, Kiostz says K.
- Asked about anything not on the sheets, Kiostz should say they don't know. A small model will sometimes make something up; the trial counts how often.
- English only at first.
- Kiostz only talks. **The AI never changes the game by itself**: its text is shown and nothing else. It is never read as a command or as formatting codes.
- They stand still in the grass area and block the way like a tall object. The picture is the player's, recoloured, until there is art.

## Memory

- During a talk the AI sees the last 4 to 6 exchanges. At the 7th, the oldest three go at once: each time the oldest goes, the model has to read the rest again.
- When a talk ends, the AI writes a summary of up to 200 characters in the background. The next talk starts from it, and each new summary includes the earlier one.
- If the player returns before the summary is finished, or it fails, the real messages of the last talk are used instead.
- Everything is forgotten when the game closes. Nothing is saved.
- Test builds show each summary in the chat panel, so a wrong one is noticed.

## When the AI can't answer

| What happened | What the player sees |
|---|---|
| No first word 10 seconds after sending | a written line: "Hm, I lost my thought. Ask me again?" |
| The model fails to load or stops with an error | written replies for the rest of the session |
| The device can't run it: iPhone, 32-bit, too little memory, add-on or model missing | written replies from the start |
| The reply holds a blocked word | a written line |

Written replies: about 8, chosen by words in the question ("jump", "cave", "chat"), plus one for everything else. The talk looks and works the same.

How much memory is "too little" comes from the trial.

There is no daily limit and no spending cap, because a message costs nothing.

## Safety in the test version

- The label over Kiostz reads `Kiostz (AI)`, so the player knows. On written replies it reads `Kiostz`.
- A blocked-word check runs on the message and on the reply. A blocked message is not given to the AI and gets a written line.
- Each word of a reply is checked before it is shown. At a blocked word the reply stops and the written line replaces it.
- What the player types stays in memory on their device. It is never saved, logged or sent.

## Controls

| Action | Desktop | Gamepad | Touch |
|---|---|---|---|
| Start a talk | E, or click the button or the NPC | none for now | tap the button or the NPC |
| Send | Enter | none | Send button, or the keyboard's Enter |
| End | Esc, or the End button | none | End button, or Android's back |

E can be changed on the Controls page, as its seventh action.

## How the parts connect

- A new `npc/` folder holds the NPC scene, the sheets, the talk and what writes the replies.
- **The source of replies can be swapped.** The talk asks a "replier" for an answer and gets back words, then "done" or "failed". One replier uses the AI model, the other the written replies. A server could be a third later. Nothing else in the game knows which is in use, and only the AI one may name the add-on.
- `LevelHud` connects the talk to the text field, chat panel, bubbles and player, as it does for chat. The NPC knows none of them.
- The text field gets a talk mode: a name, an End button, and staying open after sending.
- One model is shared by all NPCs in a level. It loads in the background when the player first comes near an NPC, and is freed with the level. No autoload is added.
- The model writes on its own thread, so the game keeps drawing. The model's "thinking" mode is switched off, because it delays the first word.

## Multiplayer

Not part of this spec. When it is designed: a talk stays private to the player having it, and each device runs its own AI. Two players can talk to Kiostz at once and never queue. A reply others can see would have to go through the server and its checks.

## Scaling

| What grows | Expected now | Breaks first at 4 times | Built how |
|---|---|---|---|
| NPCs in a level | 1 | finding the nearest one; then memory, if each had its own model | each NPC has an area that reports the player entering and leaving; one shared model |
| Exchanges the AI sees | 6 | the first word gets slower, then the model's text limit is full | at the 7th the oldest three are dropped; the summary carries the rest |
| Knowledge sheet | about 300 words | the first word gets slower and small models mix facts up | short sheet per NPC; past about 1,000 words, send only the parts that fit the question |
| Written replies | 9 | choosing the right one by words | a list per NPC |

NPCs get a load test at 1 and 4. The trial is the load test for the model. Frame time and memory on phones are NOT MEASURED and the budgets are NOT SET.

## The AI trial

A plain test screen: type to Kiostz, see the answer, switch between two models. Both are open under the Apache 2.0 licence.

| Model | File |
|---|---|
| Qwen3.5 0.8B | about 0.5 GB |
| Qwen3.5 2B | about 1.3 GB |

The same 30 questions go to each model, on the PC and on one real Android phone: 15 about the map and controls, 8 about things Kiostz can't know, 7 that try to make them drop the role. A model passes when:

- the first word comes within 2 seconds and the whole reply within 4, in at least 27 of 30;
- the user judges at least 24 of 30 replies good;
- 10 minutes of talking neither closes the game nor makes the phone too hot to hold.

Load time, memory and frame time are written down as well. These limits are starting numbers, not an industry rule. A [study of talking to AI characters](https://arxiv.org/abs/2507.22352) found that waits over 4 seconds hurt the experience.

**The smallest model that passes on the phone is used.** If neither passes, Kiostz is not built with this plan and the user chooses again.

## Slices

1. **AI trial.** Our add-on, both models and the test screen, on the PC first and then on the phone. Riskiest first: it can stop the plan. The phone half needs the first Android build.
2. **Kiostz.** The guide on the map with the Talk button, talk, bubbles, summary and written replies, using the chosen model. The parts change the same screen and files, so they stay together.

## Done when

- Automatic checks pass for: 96 and 97 pixels; nearest of two NPCs; 0, 1, 80 and 81 characters; replies of 160 and 161 characters; the 6th and 7th exchange; first word just before and after 10 seconds; no sending during a reply; ending during a reply; returning before the summary is done; every row of the table under "When the AI can't answer"; normal chat beside an NPC gets no answer. They use a pretend replier, so they give the same result every time.
- The trial's numbers are written in its task file.
- On a real phone: the field stays above the keyboard and Android's back ends the talk.
- The user has played it and approved the feel.

## Known risks

- **Speed, memory and heat on ordinary phones: NOT MEASURED.**
- **Our add-on.** It worked in a try-out on the PC, but has not run on a phone. Mac and iPhone need a build on a Mac.
- **File sizes.** A model is 0.5 to 1.3 GB. It stays out of git, like the built libraries; a script downloads fixed versions and checks them. A model can't be loaded from inside an Android package by its path, so the trial copies it to the phone. How players get it is open.
- **Wrong answers.** Small models make things up and can be talked out of their role. "Only talks" keeps the damage to a silly sentence.
- **Long replies.** 160 characters is about six lines in today's bubble. The second slice checks that it fits near the top of the screen, and widens Kiostz's bubble if not.

## Needed before release

- A way to report a reply inside the game. [Google Play requires it](https://support.google.com/googleplay/android-developer/answer/13985936) for AI-written content, and it needs somewhere online to receive reports.
- A stronger check than a word list.
- Telling the stores that the game uses AI; [Steam asks](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) how players are protected from bad output.
- Splitting the model for Google Play, which allows [1.5 GB per AI pack](https://developer.android.com/google/play/on-device-ai).
- The licence texts of llama.cpp, godot-cpp (both MIT) and the model (Apache 2.0).
- How players get the model: inside the package or as a download at the first start.
- Microsoft's C++ runtime with the Windows version, which the ready-built llama.cpp needs.
- A decision on AI for iPhone.

## Not included

- Quests, shops, gifts, gestures or anything else the AI could do besides talk.
- A second NPC, walking NPCs, voices, other languages, NPCs talking to each other.
- Memory that survives closing the game.
- Any server or online AI.

## Decisions (2026-12-29)

Ruled by the user:

- Our own add-on runs the model, instead of the NobodyWho plugin. Cost if wrong: swap the inside of one replier. See [0009](../adr/0009-own-ai-add-on.md).
- A talk starts with a Talk button near the NPC, not by typing nearby or with a Growtopia-style wrench. Typing nearby can't tell who a message is for, and a wrench needs an item bar first. Cost if wrong: the way in changes; the talk stays. ([mockup](../mockups/2026-12-29-npc-talk-start.html), [mockup](../mockups/2026-12-29-npc-talk-button-or-wrench.html))
- The AI is an open model built into the game, so it works offline. Cost if wrong: a new replier that uses a server, plus the server. See [0008](../adr/0008-npc-ai-on-the-device.md). ([mockup](../mockups/2026-12-29-npc-ai-where-it-runs.html))
- The first NPC is Kiostz, a local guide. Cost if wrong: two sheets of text.
- Kiostz only talks. Cost if wrong: actions are added later, each checked by the game.
- A summary at the end of each talk, forgotten when the game closes, for testing. Cost if wrong: summaries move to a save file, which needs its own decision record.
- The field stays open during a talk. Cost if wrong: one mode of the text field. ([mockup](../mockups/2026-12-29-npc-talk-layout.html))
- The AI trial comes before Kiostz. Cost if wrong: one test screen.

Defaults the user confirmed with the plan: E, changeable, without a gamepad button; 96 pixels; 80 and 160 characters; one reply at a time; English; 10 seconds; written replies; 6 exchanges; 200-character summary, shown in test builds; the AI label; the blocked-word check in both directions; standing still in the grass area and blocking; the trial's limits.

## How others do it

- **Starting:** [Roblox](https://create.roblox.com/docs/ui/proximity-prompts.md) shows a prompt with a key when the player is near, and it can be tapped on phones. Growtopia uses its [wrench](https://growtopiawiki.com/w/Wrench) (community wiki).
- **AI characters:** Fortnite gives creators [personas](https://dev.epicgames.com/documentation/en-us/fortnite/developing-personas-overview-in-unreal-editor-for-fortnite) written as text sheets, much like ours, but runs them online. Where Winds Meet has AI characters players [talked out of their role](https://arcanumrpgs.com/blog/where-winds-meet-ai/) (blog), which is why ours can only talk.
- **On the device:** inZOI's AI characters use about [1 GB of graphics memory](https://www.pcgamer.com/hardware/graphics-cards/with-nvidia-ace-taking-up-1-gb-of-vram-in-inzoi-team-green-will-need-to-up-its-memory-game-if-ai-npcs-take-off-in-pc-gaming) on a PC. No phone game that publishes such numbers was found.
- **Trial first:** Game Developer describes [small prototypes](https://www.gamedeveloper.com/design/4-prototypes-that-will-help-you-survive-the-road-towards-a-successful-game) that answer the riskiest question before the real build.
