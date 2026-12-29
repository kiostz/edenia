# 0009: Run the NPC's AI model with our own add-on around llama.cpp

**Status:** Accepted (2026-12-29)
**Date:** 2026-12-29
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- GDExtension and godot-cpp — https://docs.godotengine.org/en/4.8/tutorials/scripting/cpp/about_godot_cpp.html — Godot's official way to add C++ without rebuilding the engine; the same library works in the editor and in an exported game; an add-on made for 4.8 should work in later minor versions, not in earlier ones.
- `ClassDB.class_exists`, `instantiate` — https://docs.godotengine.org/en/4.8/classes/class_classdb.html — tell whether a class is available and create it by name, so the game runs without the add-on.
- `ProjectSettings.globalize_path` — https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html — turns `user://` into a real path; does not work for `res://` in an exported project.
- `user://` — https://docs.godotengine.org/en/4.8/tutorials/io/data_paths.html — always writable, also in an exported project.
- Compiling on Windows — https://docs.godotengine.org/en/4.8/engine_details/development/compiling/compiling_for_windows.html — recommends Visual Studio; MinGW-LLVM is a listed alternative.

Not engine APIs: the functions of `llama.h` at [llama.cpp b13801](https://github.com/ggml-org/llama.cpp/releases/tag/b13801), read in that version's header.

## Context

[0008](0008-npc-ai-on-the-device.md) runs an open model on the player's device and picked the NobodyWho plugin for it. Godot has no such feature: its [FAQ](https://docs.godotengine.org/en/4.8/about/faq.html) leaves advanced AI to add-ons, and a Godot member [closed](https://github.com/godotengine/godot-proposals/issues/15321) a request for official guidance. The user asked what else there is and chose to build our own.

The makers of llama.cpp publish it ready-built for Windows and Android, so only a thin layer between it and Godot is ours. A try-out on 2026-12-29 proved the layer on the PC: it loads in Godot 4.8 and both models answer.

## Decision

Our own GDExtension, `addons/local_ai/`, written in C++ with godot-cpp, around the ready-built llama.cpp. Ruled by the user on 2026-12-29. This replaces only the plugin choice in 0008; the rest of 0008 stands: on the device, offline, behind a replier that can be swapped, with written replies where the AI can't run. It is also the one exception to "GDScript only" in `AGENTS.md`.

Windows and Android come first. Mac and iPhone need a build on a Mac.

## Options considered

### A. Our own add-on around llama.cpp (picked)

- Pros: small (one class, 577 KB on Windows); only what we need; iPhone stays possible; the player's text can't pose as the model's own marks, because we decide what is read as a mark; llama.cpp can read a model from inside a larger file, which may later let it ship in the Android package.
- Cons: C++ to maintain that nobody else fixes; a build for each platform; llama.cpp changes its functions often, so its version stays fixed until we choose to update.
- Breaks first as load grows: memory on phones, as with every way of running a model on the device.
- Standard way? An add-on is what Godot's FAQ points to. Arm also [wrote its own thin layer](https://developer.arm.com/community/arm-community-blogs/b/mobile-graphics-and-gaming-blog/posts/first-contact-a-mobile-architecture-for-llm_2d00_powered-game-characters) between a ready engine and a game on Android. No game source names a standard add-on for Godot.
- Why it wins: the user's ruling, and the try-out worked the same day.
- Risk if ignored: we depend on a plugin with an unanswered report that it fails to load on Android.

### B. NobodyWho

- Pros: ready-made; maintained (14.0.0 on 2026-12-10); Windows, Mac, Linux and Android.
- Cons: no iPhone version for Godot; an [open report](https://github.com/nobodywho-ooo/nobodywho/issues/383) that it fails to load on Android; also carries speech and more; its licence asks us to publish changes to it.
- Breaks first as load grows: memory on phones.
- Standard way? The most active add-on for this. Not tried on 4.8 by us.
- Why it loses: the user prefers to own this part. It is the fallback if ours costs too much upkeep.

### C. Our own add-on around Google's LiteRT-LM

- Pros: made for phones, iPhone included; Arm's test picked it.
- Cons: needs models in its own format, so the two chosen Qwen files don't work.
- Breaks first as load grows: memory on phones.
- Standard way? Used by Arm in a sample; no Godot add-on found.
- Why it loses: other models would have to be chosen again. It is the next choice if our add-on is too slow on the phone.

## Cost

Measured in the try-out on the desktop PC (i7-14700F, 4 processor threads, no graphics card). The budget table says NOT SET in every row.

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | none seen in an empty scene without drawing: 6.90 ms median with and without a reply being written (budget NOT SET). In the game and on phones: NOT MEASURED | measured | time between frames during 14 questions |
| Memory | whole program 992 MB with the 0.8B model and 2,037 MB with 2B, against 122 MB without (budget NOT SET). Phones: NOT MEASURED | measured | highest working set, Windows |
| Build size | libraries 36 MB on Windows with the graphics card part, about 28 MB without; about 14 MB on Android; plus the model, 533 or 1,281 MB (budget NOT SET) | measured | file sizes, Android ones without debug data |

## Rules it adds

- Only the AI replier may name `LocalAi`; everything else talks to the replier, and the game must start and play without the add-on or the model (0008, 0009).
- C++ only in `addons/local_ai/`, and only what GDScript can't do: running the model. Cutting, checking and showing text stays in GDScript (0009).
- Never read the player's text or the model's reply as the model's own marks (0009).
- Keep built libraries, llama.cpp and model files out of git; `addons/local_ai/setup.sh` names their exact versions and fingerprints (0008, 0009).

They replace the two lines of 0008 on the same subjects in `.claude/rules/architecture.md`.

## Validation

The AI trial (Task 10): both models on the PC, then on one real Android phone, against the spec's limits. `smoke` runs once with the add-on and once without it. The add-on loads on Android only once the phone half has shown it.

## Depends on / Supersedes

Builds on [0008](0008-npc-ai-on-the-device.md) and replaces its plugin choice only.
