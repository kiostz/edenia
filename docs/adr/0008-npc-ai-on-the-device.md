# 0008: Run the NPC's AI model on the player's device, through NobodyWho

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- GDExtension compatibility — https://docs.godotengine.org/en/4.8/tutorials/scripting/cpp/about_godot_cpp.html — an extension made for an earlier version should work in later minor versions, not the other way round.
- `ClassDB.class_exists`, `instantiate` — https://docs.godotengine.org/en/4.8/classes/class_classdb.html — tell whether a class is available and create it by name, so the game still runs without the plugin.
- `OS.get_memory_info` — https://docs.godotengine.org/en/4.8/classes/class_os.html — `physical` and `available` in bytes; a value can be -1 when unknown.
- `res://` and `user://` — https://docs.godotengine.org/en/4.8/tutorials/io/data_paths.html — `res://` is likely read-only in a running game; `user://` is always writable.
- Android bundles — https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html — Google Play takes AAB files, which need a Gradle build. The page says nothing about large files.

Not engine APIs, from the plugin's own docs: a model can be [loaded from `res://`](https://docs.nobodywho.ooo/godot/downloading-models); one model can serve [several chats](https://docs.nobodywho.ooo/godot/chat); its Android libraries are [64-bit only](https://docs.nobodywho.ooo/godot/).

## Context

NPC replies are written by an AI model ([spec](../specs/2026-12-29-npc-kiostz.md)). Where it runs decides cost, privacy, download size and which phones are supported. The game has no server and no networking. An API key can never ship inside the game, because anyone can take it out.

## Decision

An open model inside the game, working offline, run by the NobodyWho plugin. It sits behind a replier that can be swapped, with written replies where the AI can't run. Ruled by the user on 2026-12-29. The AI trial can stop this decision.

## Options considered

### A. Built into the game (picked)

- Pros: works offline; no cost per message; no key; the player's text never leaves the device.
- Cons: 0.5 to 1.3 GB more to download; needs a strong enough phone; weaker answers than a large online model; no iPhone version for Godot.
- Breaks first as load grows: memory, on phones with 6 GB or less. More players cost nothing.
- Standard way? Not settled. inZOI [runs its AI characters on the PC](https://www.pcgamer.com/hardware/graphics-cards/with-nvidia-ace-taking-up-1-gb-of-vram-in-inzoi-team-green-will-need-to-up-its-memory-game-if-ai-npcs-take-off-in-pc-gaming); Fortnite runs its own online. No phone game that publishes its numbers was found.
- Why it wins: the user wants it offline, and there is no server to hold a key.
- Risk if ignored: a bill that grows with every message, and a game that loses its NPCs when the service stops.

### B. An online provider, through our own server

- Pros: the best answers; a small download; works on every phone.
- Cons: a server to build, pay for and protect; needs internet; the player's text goes to another company.
- Breaks first as load grows: the monthly bill, then free-plan limits (Groq 100 messages a day, OpenRouter 50 to 1,000).
- Standard way? Yes for large online games: [Fortnite](https://dev.epicgames.com/documentation/en-us/fortnite/llm-conversations-in-unreal-editor-for-fortnite).
- Why it loses: not offline, and it needs the game's first server. It is the next choice if the trial fails.

### C. The open model on a server we rent

- Pros: no provider; works on every phone.
- Cons: about $200 a month for one graphics server, even with no players.
- Breaks first as load grows: many talks at once; players queue until a second server is rented.
- Standard way? No game source found.
- Why it loses: the highest fixed cost, and still not offline.

**The plugin.** Two ways to run a model inside Godot were weighed: NobodyWho, or our own wrapper around the same engine (llama.cpp). NobodyWho wins because it already covers Windows, Mac, Linux and Android. A wrapper of our own means C++ builds for each platform and upkeep with each Godot version. Its licence (EUPL 1.2) allows commercial use; changes to the plugin itself would have to be published.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | NOT MEASURED (budget NOT SET) | none | the AI trial |
| Memory | about 1 to 2.6 GB while the model is loaded (budget NOT SET) | estimated | the plugin's guide for Android: twice the model file. The game itself used about 88 MB on the PC |
| Build size | 0.5 to 1.3 GB plus the plugin's library (budget NOT SET) | estimated | the model files' sizes; the plugin download is 362 MB for all platforms together |

This is by far the largest cost in the game so far.

## Rules it adds

- Only the AI replier may name NobodyWho; everything else talks to the replier, and the game must start and play without the plugin or the model (0008).
- AI text is only ever shown: never run it, never read it as a command or formatting, and never let it change game state (0008).
- One loaded model per level, shared by all its NPCs (0008).
- Never put an API key in the game (0008).
- Keep the plugin's libraries and the model files out of git; the download script names their exact versions (0008).

## Validation

The AI trial proves or stops it: both models on the PC and on one real Android phone, against the limits in the spec. The trial also checks that the plugin loads in Godot 4.8 and in an Android build. The Kiostz slice then runs its checks with the plugin removed, to prove the written replies take over.

## Depends on / Supersedes

none
