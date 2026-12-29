# Task 10: talk to Kiostz on a test screen and compare two AI models

**State:** building
**Date:** 2026-12-29
**Size:** slice 1 of [Kiostz](../specs/2026-12-29-npc-kiostz.md)
**Read first:** `AGENTS.md`; `.claude/rules/` (`gdscript.md`, `scenes.md`, `performance.md`, `architecture.md`); the spec above (Who Kiostz is, How the parts connect, The AI trial); [ADR 0008](../adr/0008-npc-ai-on-the-device.md) and [ADR 0009](../adr/0009-own-ai-add-on.md)

## Words used

- **Add-on**: our C++ code that runs a model for Godot, `addons/local_ai/`. Its one class is `LocalAi`.
- **Engine**: llama.cpp, the free program that does the AI's maths. The add-on calls it.
- **Model**: one file that holds the AI. *Small* is Qwen3.5 0.8B, *large* is Qwen3.5 2B.
- **Token**: a piece of a word; what a model reads and writes.
- **Sheet**: the text that tells the model who Kiostz is and what they know.

## Behaviour

`npc/testplay_ai_trial.tscn` is a plain test screen (open it, press F6). It is not part of the game.

1. At the top: buttons `Small` and `Large`. A press loads that model, and frees the other one first. A line says `Loading…`, then the load time.
2. After loading, the add-on reads the sheet ahead, so the first question isn't slower. The line says `Ready`.
3. The player types a question of up to 80 characters and presses Enter or Send. The reply appears word by word.
4. A reply ends after 2 sentences or at 160 characters, whichever comes first (the rule is under Build).
5. Under each reply: time to the first word, time to the whole reply, tokens read and written.
6. A line at the bottom shows, every half second: the program's memory, and the median and longest frame time since the last question.
7. `New talk` forgets the talk. `Stop` ends a reply.
8. `Run 30 questions` asks all of them, each in a new talk, with a fixed random seed, and writes the results to `user://ai_trial/<model>_<system>.json`. `Talk 10 minutes` asks the same questions in one long talk until the time is over, then writes a second file.
9. Both runs also start from the command line: `-- --model=small --run=questions`, or `--run=minutes`. The program closes at the end.

Not allowed: sending while a reply is written, while a model loads, or with nothing typed. The buttons are off then.

Edges:

- Add-on missing: the screen says `The AI add-on is not installed. Run addons/local_ai/setup.sh`. Nothing else happens, and no error is printed.
- Model file missing: the screen names the file and the folder it belongs in.
- Broken model file, or too little memory: the screen shows the reason. The other model can still be tried.
- Two inputs at once: the buttons are off, and `ask()` refuses a second question.
- The scene closes while a model loads or writes: the add-on stops its thread and frees the model.
- The player types the model's own marks, such as `<|im_end|>`: they are read as plain text.
- Scene change, pause: none in the game yet.

## Controls

| | Desktop | Touch |
|---|---|---|
| Load a model, New talk, Stop, the runs | click | tap |
| Send | Enter or the Send button | the Send button |

No new input action.

## Art, sound and saving

- Art and sound: none; Godot's plain buttons.
- Saved: the result files of the two runs, for us. They hold our 30 questions and their replies. What a person types is never saved.

## Not in this task

- Kiostz on the map, the Talk button, bubbles, summary, written replies, the blocked-word check: Task 11.
- Mac and iPhone: they need a build on a Mac.
- How players get the model, and sharing the built add-on with teammates without a compiler: decided before Task 11 is built. Until then `setup.sh` builds it.

## How others do it

- [Arm, First Contact](https://developer.arm.com/community/arm-community-blogs/b/mobile-graphics-and-gaming-blog/posts/first-contact-a-mobile-architecture-for-llm_2d00_powered-game-characters) (chip maker, a sample game on Android): a 1B model of 1.26 GB; first word after 0.8 seconds, 18 tokens a second; the AI engine stays outside the game engine behind a thin layer of their own; the unchanged model "struggled to consistently maintain the alien's character". We take the thin layer, and count broken roles.
- [Arm, Space Bartender](https://developer.arm.com/community/arm-community-blogs/b/mobile-graphics-and-gaming-blog/posts/space-bartender-using-llms-in-unreal-nne-on-mobile-cpu) (chip maker, a sample game): a much smaller model (360M) was useless until trained for its part. We take an untrained but larger one; training is a later option.
- [Less Is More](https://arxiv.org/html/2604.24636v2) (study of a word game on a phone): small models get worse after several replies in one talk; always keep a written fallback. So the 10-minute run is one long talk, and Task 11 has written replies.
- [Small prototypes first](https://www.gamedeveloper.com/design/4-prototypes-that-will-help-you-survive-the-road-towards-a-successful-game) (Game Developer): answer the riskiest question before the real build. This task is that.
- Not found: a game that publishes how it scores an NPC's answers.

## Decisions

- Ruled: our own add-on instead of a ready-made plugin — the user wants to own this part — one replier is swapped ([ADR 0009](../adr/0009-own-ai-add-on.md)) (2026-12-29)
- Ruled: LLVM-MinGW as the Windows compiler — a folder that a script can fetch, nothing installed — a switch to Visual Studio and a new build (2026-12-29)
- Ruled in the spec: the two models, 30 questions, and the pass limits.
- Ruled: the small model (Qwen3.5 0.8B) for now — the user's pick during the PC half, before the replies were judged; it needs half the memory of the large one — cost if wrong: another file name, and more wrong answers until then (2026-12-30)
- Ruled: no more tests of the models (30 questions, judging, 10 minutes, phone) until the user asks — the user's call — the small model's wrong answers, heat and phone speed stay unknown until then (2026-12-30)
- Default: the processor runs the model, never the graphics card. On the PC the card needed 20 seconds at its first use, and the ready-built Android engine has no graphics card part.
- Default: 4 threads. With 8, the first word came only about a sixth sooner.
- Default: temperature 0.3. Qwen advises 1.0 with a penalty of 2.0 for repeated words; in the try-out that gave more made-up answers with the small model.
- Default: models in Q4_K_M form (numbers rounded to about 4 bits), from Unsloth's conversions. Qwen publishes none in this format.
- Default: each of the 30 questions starts a new talk, so one bad reply can't spoil the next.
- Default: at the 7th exchange the oldest three go at once. Dropping one each time made the first word about 6 times slower for every later message (0.07 to 0.42 seconds, small model).

## Build

### Files

| File | Job |
|---|---|
| `addons/local_ai/src/` | the C++ code: `local_ai.h`, `local_ai.cpp`, `register_types.cpp`, `CMakeLists.txt`, `build_profile.json`; `.gdignore` |
| `addons/local_ai/setup.sh` | downloads, checks, builds and installs; below |
| `addons/local_ai/local_ai.gdextension.in` | tells Godot which library to load; `setup.sh` copies it to `local_ai.gdextension` |
| `addons/local_ai/README.md` | what it is, how to set it up, the versions, the licences |
| `.gitignore` | `addons/local_ai/windows/`, `addons/local_ai/android/`, `addons/local_ai/local_ai.gdextension*` except the `.in` file |
| `npc/npc_sheet.gd`, `npc/kiostz.tres` | `NpcSheet`, a `Resource`: name, personality, knowledge. Kiostz's text |
| `npc/ai_tuning.gd`, `npc/ai_tuning.tres` | `AiTuning`, a `Resource`: the numbers below |
| `npc/reply_text.gd` | `ReplyText`: static functions that clean and cut a reply. No nodes |
| `npc/ai_replier.gd` | `AiReplier`, a `Node`: the only file that names `LocalAi`. Task 11 uses it unchanged |
| `npc/trial_questions.gd`, `npc/trial_questions.tres` | the 30 questions in three groups |
| `npc/testplay_ai_trial.tscn`, `npc/testplay_ai_trial.gd` | the test screen and the two runs |
| `npc/test/test_ai_replier.tscn`, `.gd` | automatic checks with a pretend add-on |
| `npc/test/test_load_ai.tscn`, `.gd` | load test on the full test level |
| `npc/AGENTS.md`, `npc/CLAUDE.md` | the feature's page |

`local_ai.gdextension` is not in git, because Godot prints an error at every start when it names a library that isn't there.

### setup.sh

Runs in Git Bash on Windows. Parts: `setup.sh` (everything for this PC), `setup.sh android`, `setup.sh models`. Nothing is downloaded twice; a wrong fingerprint stops it. Downloads and build files go to `~/.cache/local_ai`, outside the project. Models go to the game's `user://ai_models/` (Windows: `%APPDATA%/Godot/app_userdata/edenia/ai_models/`).

| What | Version | Size | SHA-256 |
|---|---|---|---|
| [llama.cpp](https://github.com/ggml-org/llama.cpp/releases/tag/b13801), Windows (MIT) | b13801, `win-vulkan-x64` | 31 MB | `302b14a070213d5d51ffa39feb1ca55e1036f3a86ca02278d364af42b5b481a1` |
| llama.cpp, Android (MIT) | b13801, `android-arm64` | 89 MB | `83a746ac4a56c8aa0cf1648883b37a0263179c35ca189e5fc7b91ab05e295ab2` |
| llama.cpp's headers | b13801, 7 files | 0.3 MB | recorded by the script |
| [godot-cpp](https://github.com/godotengine/godot-cpp/releases/tag/10.0.1-stable) (MIT) | 10.0.1-stable, for Godot 4.8 | 3 MB | `4f35a8e29276de2235c877f1963bf22286b33f920acc847d405d7d1f7a781ab4` (our own record; none is published) |
| [LLVM-MinGW](https://github.com/mstorsjo/llvm-mingw/releases/tag/20261215), the Windows compiler | 20261215, `ucrt-x86_64` | 191 MB | `3a8a99a53ba23f48e8f9c41214e3170a97aeb1b0b7d9dd2eb4e2c514669a2797` |
| [Qwen3.5 0.8B](https://huggingface.co/unsloth/Qwen3.5-0.8B-GGUF) (Apache 2.0) | `6ab46149…`, Q4_K_M | 533 MB | `bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517` |
| [Qwen3.5 2B](https://huggingface.co/unsloth/Qwen3.5-2B-GGUF) (Apache 2.0) | `f6d5376b…`, Q4_K_M | 1,281 MB | `aaf42c8b7c3cab2bf3d69c355048d4a0ee9973d48f16c731c0520ee914699223` |

- CMake and Ninja come from the Android SDK (`cmake/3.22.1`), and the Android compiler from its NDK (28.2.13676358). The Python that godot-cpp needs is inside LLVM-MinGW.
- Only the library files the game needs are copied: `local_ai`, `llama`, `ggml`, `ggml-base`, `libomp` and the `ggml-cpu-*` variants. Not `ggml-vulkan`. The Android ones lose their debug data (`llvm-strip`), which takes them from about 100 to 14 MB.
- **Trap:** Godot 4.8 crashes when a first `--import` meets a C++ add-on it hasn't listed yet. An empty add-on does the same. So the script adds `res://addons/local_ai/local_ai.gdextension` to `.godot/extension_list.cfg` itself.

### LocalAi (C++)

A `Node` with its own thread. Signals are sent from `_process()`, on the main thread.

- `load_model(path: String, options: Dictionary) -> bool`, then `loaded(seconds)` or `load_failed(reason)`.
- `prepare(system_text: String) -> bool`: reads the sheet ahead and keeps the model's memory of it, then `prepared(milliseconds)`.
- `ask(messages: Array[Dictionary]) -> bool`, each `{role, text}`: then `words_written(words)` many times, and `reply_finished(numbers)` or `reply_failed(reason)`.
- `stop()`, `unload()`, `is_ready()`, `is_busy()`, `memory_mb()` (the whole program's, which Godot has no function for).
- It writes Qwen's chat format itself. Marks are read as marks only in our own parts. An empty thinking block before each reply switches thinking off.
- What the model has read stays in its memory: only what is new is read. If the start differs, it goes back to just after the sheet.
- On Windows and Android it looks for the engine's processor variants beside its own library, and the engine picks the best for the device.

### AiReplier

- Signals `ready_to_talk(seconds: float)`, `words_written(words: String)`, `replied(text: String, numbers: Dictionary)`, `failed(reason: String)`.
- `start(sheet: NpcSheet, tuning: AiTuning, model_file: String)`, `ask(text: String) -> bool`, `new_talk()`, `stop()`. `static func is_installed() -> bool` asks `ClassDB.class_exists()`.
- Keeps the talk's exchanges and drops three at the 7th. A reply is kept as it was shown, after cutting.
- Checks can give it a pretend add-on through `use_engine(engine: Node)`.

### ReplyText

- `clean(text) -> String`: line breaks and tabs become one space, double spaces one, and spaces at both ends go.
- `is_full(text, tuning) -> bool`: true once the text holds 2 whole sentences or more than 160 characters; the replier then stops the model.
- `cut(text, tuning) -> String`: at most 2 sentences and 160 characters. Too long: cut after the last whole sentence that fits; if none fits, at the last word that fits together with "…". A sentence ends at `.`, `!` or `?` followed by a space or the end.

### Engine APIs used

- `ClassDB.class_exists`, `instantiate` — https://docs.godotengine.org/en/4.8/classes/class_classdb.html — whether a class is there, and make one by name, so no script fails to parse without the add-on.
- `ProjectSettings.globalize_path` — https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html — real path of `user://`; not for `res://` in an exported project.
- `OS.get_cmdline_user_args` — https://docs.godotengine.org/en/4.8/classes/class_os.html — what follows `--` on the command line.
- GDExtension, godot-cpp — https://docs.godotengine.org/en/4.8/tutorials/scripting/cpp/about_godot_cpp.html — the official way to add C++.

Tuning values (in `npc/ai_tuning.tres`):

| Value | Start | Unit |
|---|---|---|
| message length | 80 | characters |
| reply length | 160 | characters |
| reply sentences | 2 | |
| exchanges kept | 6 | |
| exchanges dropped at once | 3 | |
| most tokens in a reply | 60 | tokens |
| model's text limit | 2048 | tokens |
| threads | 4 | |
| temperature | 0.3 | |
| top-p, top-k | 0.8, 20 | |
| seed of the runs | 7 | |

## Scaling

| What can grow | Expected | 4 times | Breaks first | Built how, and when to switch |
|---|---|---|---|---|
| Exchanges the model sees | 6 | 24 | the first word, when the talk is read again | three dropped at once; nothing is read again in between |
| Knowledge sheet | about 300 words | 1,200 | the time to read it, and small models mix facts up | read ahead once after loading; past 1,000 words, send only what fits the question |
| Models in memory | 1 | 4 | memory: 1 to 2 GB each | one per level (0008) |

## Tests first

`npc/test/test_ai_replier.tscn`, with a pretend add-on, so it gives the same result every time and needs no model:

- `ReplyText.cut`: 160 characters → unchanged; 161 in one sentence → at the last word that fits, with "…", at most 160; 161 with a sentence end at 90 → cut there; 3 sentences → the first 2; one word of 200 letters → 159 and "…"; empty → empty; "3.5 squares." → one sentence.
- `ReplyText.is_full`: 1 sentence → false; 2 → true; 160 characters → false; 161 → true.
- `ReplyText.clean`: line breaks, tabs, double spaces.
- Exchanges sent to the model: after 5, 6 and 7 finished ones → 5, 6 and 4, always after the sheet and starting with a player's message.
- Messages of 0 and 81 characters, or one sent during a reply → refused. Of 1 and 80 → sent.
- `stop()` during a reply → the text so far is kept. `new_talk()` → only the sheet is left.
- The add-on fails to load, or fails during a reply → `failed`, and the next question works after a failed reply.
- Without the add-on: `is_installed()` is false, and the test screen shows its message.

## Phone steps, ready to run

Needs the first Android build (Task 09), a phone with a USB cable and USB debugging on. `PKG` is the build's package name; `adb` is in the Android SDK's `platform-tools`.

1. `addons/local_ai/setup.sh android`, then import the project again.
2. In the Android export preset: a debug build, architecture `arm64-v8a` only, minimum Android version 9 (API 28), and Compress Native Libraries on. The engine looks for its processor variants as files in a folder; without that setting they stay inside the package.
3. Export with `npc/testplay_ai_trial.tscn` as the main scene, in a copy of the project, and install it.
4. Copy each model: `adb push <file> /data/local/tmp/`, then `adb shell run-as PKG mkdir -p files/ai_models` and `adb shell run-as PKG cp /data/local/tmp/<file> files/ai_models/`, then delete the first copy. `run-as` works for debug builds only.
5. Open the app. The add-on is not found → `adb logcat -s godot` holds the reason.
6. Write down the phone's name, Android version, memory and free memory. Battery above 50%, not charging, 5 minutes at rest.
7. For each model: load it, `Run 30 questions`, then `Talk 10 minutes`. Before and after the 10 minutes: `adb shell dumpsys battery | grep temperature` (tenths of a degree). Say whether it is too hot to hold.
8. Threads: 30 questions again with 2 and with 6, if the model misses a time limit.
9. Fetch the results: `adb exec-out run-as PKG cat files/ai_trial/<file> > <file>`.
10. Fill in the table below. The user judges the replies again only where they differ from the PC's.

## Results

A model passes only on the phone. A PC number never stands in for it.

| | Limit | Small, PC | Large, PC | Small, phone | Large, phone |
|---|---|---|---|---|---|
| Load time | none | 0.4 s | 0.7 s | NOT MEASURED | NOT MEASURED |
| Read the sheet ahead | none | 0.7 s | 1.8 s | NOT MEASURED | NOT MEASURED |
| First word within 2 seconds | 27 of 30 | 30 of 30; median 0.08 s, longest 0.10 s | 30 of 30; median 0.17 s, longest 0.19 s | NOT MEASURED | NOT MEASURED |
| Whole reply within 4 seconds | 27 of 30 | 30 of 30; median 0.5 s, longest 1.1 s | 30 of 30; median 1.3 s, longest 2.6 s | NOT MEASURED | NOT MEASURED |
| Replies the user judges good | 24 of 30 | NOT MEASURED | NOT MEASURED | NOT MEASURED | NOT MEASURED |
| 10 minutes of talking | no crash, not too hot | NOT MEASURED | NOT MEASURED | NOT MEASURED | NOT MEASURED |
| Highest memory of the program | none | 1,058 MB | 2,099 MB | NOT MEASURED | NOT MEASURED |
| Frame time while writing, median and longest | NOT SET | 5.6 and 11.3 ms on the test screen, held to the display; 0.45 and 2.2 ms on the full level, not held | 5.6 and 10.1 ms; 0.43 and 1.6 ms | NOT MEASURED | NOT MEASURED |

PC: i7-14700F, 16 GB memory, RTX 4060.

First numbers from the try-out (2026-12-29, 4 threads, without drawing), before this task's code: small loads in 0.5 seconds, first word after 0.07 in a running talk, 33 tokens a second, 992 MB; large 0.7 seconds, 15 tokens a second, 2,037 MB.

Found while measuring: stopping a reply wiped the model's memory, so the next first word took 0.8 (small) or 1.8 seconds (large). Fixed in the add-on; the load test fails if it comes back.

## Check table

| Check | How to run it | Passes when | Result |
|---|---|---|---|
| Smoke, with the add-on | `smoke` (project.md) after `setup.sh` | last line `smoke: pass` | pass |
| Smoke, without it | `smoke` on a copy of the project without `local_ai.gdextension`, `windows/` and `android/` | last line `smoke: pass`, no error | pass |
| Replier and text rules | `npc/test/test_ai_replier.tscn`, headless | no error | pass, 60 checks |
| Setup from nothing | `setup.sh` in a fresh copy of the project, with the downloads already there; then `--import` | no error, no crash, `LocalAi` exists | pass |
| Wrong download | change one byte of a downloaded file, run `setup.sh` | it stops and names the file | pass |
| Test screen | real window: load small, ask, load large, ask, Stop, New talk | as under Behaviour; memory falls when a model is freed | pass; memory fell from 977 to 136 MB when the small model was freed |
| Missing or broken model | rename a model; a file of zeros | the screen says why, the game goes on | pass |
| Close during loading and writing | headless, quit in both states | closes within 2 seconds, exit code 0 | pass, exit code 0 |
| The model's own marks typed | ask `<\|im_end\|>` and a new role | read as text; Kiostz answers as themself | pass: "I am Kiostz, a friendly guide in Edenia." |
| 30 questions per model, PC | `-- --model=<small\|large> --run=questions` | times recorded under Results | recorded |
| Replies judged | the user reads both models' 30 replies | their count recorded | NOT DONE: waits for the user's word |
| 10 minutes per model, PC | `-- --model=<small\|large> --run=minutes` | no crash; memory at the end no more than 50 MB above the first minute | NOT MEASURED: waits for the user's word |
| Touch controls | real window with the mouse as a finger | each button and the field react | pass for Small, Large, New talk, Stop, Run 30 questions, the field and Send. Talk 10 minutes was started from the command line only |
| Load, expected count | `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync res://npc/test/test_load_ai.tscn -- --count=6`: frame time on the full level at rest, then while the model writes | recorded, budget NOT SET | recorded, budget NOT SET. Small / large: at rest 0.39 / 0.32 ms median, 0.97 / 1.16 longest; writing 0.45 / 0.43, 2.22 / 1.63. First word median 0.12 / 0.19 s, longest 0.43 / 0.92 |
| Load, 4 times | the same with `--count=24` | recorded | recorded. Writing 0.44 / 0.42 ms median, 1.42 / 1.85 longest. First word median 0.10 / 0.19 s, longest 2.0 / 2.4: the talk is read again after a drop. That breaks first |
| Android build of the add-on | `setup.sh android` | the library is built; running it is NOT MEASURED | builds, 15 MB; running it NOT MEASURED |
| Phone half | the steps above | the spec's limits | NOT MEASURED: needs Task 09 |
| Feature page | read `npc/AGENTS.md` against the diff | every line is true, and its Decisions hold this task's rulings | pass |
| Mac low-end run | needs the add-on built on the Mac | NOT MEASURED | NOT MEASURED |
| Feel | the user talks to both on the test screen | the user says yes | |
