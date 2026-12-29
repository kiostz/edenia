# local_ai

Our C++ add-on that runs an AI model inside the game, on the player's device ([decision record 0009](../../docs/adr/0009-own-ai-add-on.md)). It has one class, `LocalAi`; only [npc/ai_replier.gd](../../npc/ai_replier.gd) uses it. The game starts and plays without it.

## Set it up

You need Windows with Git Bash, and Android Studio's SDK with CMake 3.22.1 (SDK Manager, SDK Tools, Show Package Details). For Android also NDK 28.2.13676358.

```
addons/local_ai/setup.sh          # this PC, and both models: about 2.1 GB to download
addons/local_ai/setup.sh android  # phones: about 90 MB more
```

Restart the Godot editor afterwards. Downloads stay in `~/.cache/local_ai` (`LOCAL_AI_CACHE` changes that), models in the game's `user://ai_models`. Mac and iPhone aren't set up yet.

## Files

- `setup.sh`: downloads fixed versions, checks each one's SHA-256 fingerprint, builds and installs. A new version means a new address and fingerprint here, or in `src/llama_headers.txt`.
- `src/`: the code. `local_ai.h` describes each function.
- `local_ai.gdextension.in`: `setup.sh` makes `local_ai.gdextension` from it. That file, `windows/` and `android/` stay out of git: Godot prints an error at every start for an add-on whose library is missing.

## Good to know

- Godot 4.8 crashes when a first `--import` finds an add-on that isn't in `.godot/extension_list.cfg`. `setup.sh` adds it. After deleting `.godot`, run `setup.sh pc` again.
- A model's memory is wiped when it is broken off while reading. So `stop()` lets a word being written finish, and the text read ahead is kept as a copy.
- The Windows libraries of llama.cpp need Microsoft's Visual C++ runtime on the player's PC.
- An Android export needs Compress Native Libraries on, because llama.cpp looks for its processor variants as files in a folder.

## Licences

llama.cpp and godot-cpp: MIT. LLVM's OpenMP library (`libomp`) and the runtime built into our library: Apache 2.0 with LLVM exceptions. The Qwen3.5 models: Apache 2.0. A build we give to players has to include these texts.
