# online

Playing together: a friend joins with a code, and both walk, build and talk on the host's map. A player's PC hosts, over direct links ([0013](../docs/adr/0013-player-hosted-multiplayer.md)).

## Files

- `session.gd`: `GameSession`, the autoload `Session`: alone, opening, hosting, joining or visiting; the code; who is here; lets visitors in; why it ended.
- `introducer.gd`: `Introducer`, the connection to the Worker. The only script that names WebSocket.
- `direct_links.gd`: `DirectLinks`, the links between host and visitors. The only script that names WebRTC.
- `moves.gd`: `Moves`, a child of `Session` with the messages about places.
- `changes.gd`: `Changes`, a child of `Session` with the messages about the map and the bags, as bytes. `change_packet.gd`: `ChangePacket`, what those bytes mean; it refuses a wrong message whole. `map_parcel.gd`: `MapParcel`, a whole map in pieces. What is done with them is in [world](../world/AGENTS.md).
- `talks.gd`: `Talks`, a child of `Session` with what players say, as bytes, on a channel of its own. `talk_line.gd`: `TalkLine`, one message, question or answer. `talk_packet.gd`: `TalkPacket`, its bytes; it refuses a wrong one whole and cuts a long text. `talk_queue.gd`: `TalkQueue`, the pace of one player's lines. `talk_turns.gd`: `TalkTurns`, who talks with which NPC. What is done with them is in [world](../world/AGENTS.md).
- `late_line.gd`: `LateLine`, holds messages back to try a slow connection.
- `other_players.gd`: `OtherPlayers`, stands in a level: sends this device's place, draws the others and their bubbles, and on the host checks each step. `other_player.tscn`, `other_player.gd`: `OtherPlayer`, one of them, without a body.
- `join_code.gd`, `join_check.gd`, `move_pose.gd`, `move_packet.gd`, `step_check.gd`, `late_places.gd`: the rules for codes, names and letting in, places as bytes, the host's check of a step, and drawing others a little late. No nodes, input or drawing.
- `online_tuning.gd` / `online_tuning.tres`: all numbers, the version, and the introducer's address. Change them here, never in code.
- `worker/`: the introducer, in JavaScript, with its own [README](worker/README.md). Godot skips it.
- `test/test_join_rules.tscn`, `test/test_moving.tscn`, `test/test_session.tscn`: automatic checks of the rules, of the host's check with the real `Player` walking at random, and of every way joining can go wrong. `made_up_net.gd` and `made_up_session.gd` stand in for the network. A wrong result prints an error. The real add-on and network aren't covered.
- `test/test_changes.tscn`: each message there and back, cut short, and made of random bytes. Building together is checked in [world](../world/AGENTS.md).
- `test/test_talk_rules.tscn`: the same for what players say, with its pace and the turns.
- `test/test_load_players.tscn`: load test; `--count` is everybody on the map, `--side` is host or visitor. Run from the folder that holds `edenia/`: `"$GODOT" --path edenia --position -6000,-6000 --disable-vsync --fixed-fps 60 res://online/test/test_load_players.tscn -- --count=16 --side=host`.

## How it works

- The introducer runs at Cloudflare; its address is `introducer` in `online_tuning.tres`, no secret. A game with an older address can't host or join once that address is gone. While it is empty, hosting and joining say that the code service can't be reached.
- Try it on one computer: start the game twice. To try a changed Worker, start it (`npm run dev` in `online/worker`), and the game with `-- --introducer=ws://127.0.0.1:8787`. `--no-direct-link` shows what happens when a router is in the way. `--delay=200` makes each answer 200 milliseconds later, half each way. `--map=host` and `--map=friend` give each copy a save of its own. All of them work in debug builds only.
- Joining: the Worker finds the host of a code and passes on what both need for a direct link. The visitor then says version and name over that link, and the host answers with "come in" or a reason. Only then does the visitor's level load anew.
- `Session` reports `entered` and `left`; the level loads itself anew for both ([0014](../docs/adr/0014-session-autoload.md)). `take_notice()` gives the new level the reason it ended.
- A visitor's place is 10 bytes, all places together 2 and 12 more for each player, 20 times a second, also when standing still. Lost ones aren't sent again.
- The host checks each step for speed, for what is in the way, and for height. A wrong one is put back at the last good place. The `round` goes up then, so steps already on their way don't count as wrong again.
- `StepCheck` follows the rules of `Player.tick()`. Change walking, jumping or sliding in one, and the other has to follow; `test_moving` fails otherwise.
- What a player asks for goes out with the next place, so the host judges reach from where they really were. The asks are numbered; each answer says which was the last one done. Answers go out in the tick they are made.
- The host sends how things are now ("this square is a crate"), not what was done. The same twice changes nothing, and several changes in one tick become one.
- Map, bags and "put back" share one reliable channel, so a new block always arrives before the "put back" it causes. Before a "put back", `putting_back` lets waiting changes go first.
- `DirectLinks` asks for one more reliable channel, number 1, for `Talks`. Both sides have to, or what is sent on it is lost without a word.
- A line says who it is from by number only, and the host takes that number from the link. Names come from the list of players, so nobody speaks in another's name.
- One message or question a second for each player. One that comes too early waits, at most 5 of them, on the player's device and again on the host, because a slow connection pushes lines together. Nothing overtakes: an answer stays behind its question.
- Godot prints an error for text that isn't UTF-8, so `TalkPacket` looks at the bytes first.
- A newcomer's level says it is ready; then the map comes, one piece of 16 KB with each place, and what changed meanwhile after it.
- `StepCheck` knows two things the physics doesn't: a block placed in the last ticks, and one just gone from under someone, who may go on standing there for `gone_block_time`.
- Godot sends an empty byte array as a message without an argument and then refuses it, so `Changes.READY` has one byte.
- Others are drawn 0.1 seconds late, between two known places. When news is missing they stand still.
- Any change to what is sent raises `version` in the tuning: only equal versions play together.
- Handlers of `SceneMultiplayer` never end the connection themselves: it is in the middle of its own work then. They note the reason, and `step()` ends it.
- The add-on keeps Godot from closing if a link isn't let go of, so `DirectLinks.close()` does that, and `Session` calls it when the game closes. A host who says goodbye waits up to 0.3 seconds for the visitors to hang up, or the goodbye is lost.
- When a visitor quits, the host sometimes prints `channel->isClosed()`: the link ended between two steps. Nobody misses anything.
- The Worker gives the reason for an end twice, because Godot drops a message that arrives together with the close.

## Used by other features

- `world/level_hud.gd` connects `Session` with the menu's `PlayTogetherPage` and the top bar ([world](../world/AGENTS.md), [ui](../ui/AGENTS.md)). `world/host_share.gd` and `world/visitor_share.gd` use `Changes` and `ChangePacket`, `world/shared_talk.gd` `Talks` and the rules for talking. `world/testplay_full_level.tscn` has the `OtherPlayers`.
- Uses `Player`, `PlayerLook`, `JumpMotion` and the tuning of [player](../player/AGENTS.md), and `HeightRules` of [world](../world/AGENTS.md).
- The text of a line is cleaned by `ChatMessage` of [chat](../chat/AGENTS.md).
- The player's name is in [settings](../settings/AGENTS.md).

## Decisions

- The [WebRTC add-on](../addons/webrtc_native/README.md) is version 1.2.2, unchanged, over 1.2.1 and over a build of our own: the makers' newest, with newer connection fixes. Cost if wrong: one address and one fingerprint. (2027-01-02)
- Hosting opens the host's own saved map, and it goes on being saved. A visitor sees that map with the bag they had there; their own map waits. Cost if wrong: one condition. (2027-01-02)
- Default: an ask waits for the next place, 25 milliseconds on average. Without it, filling a row while walking is often refused. Cost if wrong: one function. (2027-01-02)
- Default: map and bags use Godot's built-in reliable channel; talking has its own. Cost if wrong: one number. (2027-01-02)
- Default: a line that comes too early waits instead of being dropped. Cost if wrong: one function. (2027-01-02)
- Default: a growing answer is sent whole, at most 10 times a second. Cost if wrong: one number. (2027-01-02)
- Default: a bag is sent whole, about 100 bytes, each time it changes. Cost if wrong: one function. (2027-01-02)
- Default: who stood on a block that is gone may go on standing for 1 second; 0.5 is too short at 400 milliseconds of delay. Cost if wrong: one number. (2027-01-02)
- Default: the host checks name, version and room over the direct link, so the rules are in one place. The name also passes through the Worker, unread and not kept, or the host couldn't read "Tom couldn't connect". Cost if wrong: one message. (2027-01-02)
- Default: visitors can't send to each other through the host. Cost if wrong: one setting. (2027-01-02)
- Default: others are drawn two packets late, so one lost packet isn't seen and two in a row are a short stop. Cost if wrong: one number. (2027-01-02)
- Default: a wrong step is put back at once, without smoothing. Cost if wrong: one function. (2027-01-02)

## Scaling

Load test on the desktop PC, time per frame, median, without the network itself:

| Everybody on the map | Host | Visitor | Host sends |
|---|---|---|---|
| 1 | 0.81 ms | | 0 |
| 16 | 0.87 to 1.30 ms | 0.98 to 1.24 ms | 58 KB a second |
| 64 | 1.30 to 1.32 ms | 1.48 ms | 970 KB a second |

With 16 real copies of the game on one computer, the host sent 88 KB a second, about 0.7 Mbit/s, with everything the link adds.

Building and talking add to that what stands in [world](../world/AGENTS.md).

The host's upload breaks first: it grows with the square of the players, to an estimated 12 Mbit/s at 64. Above 32 players, send a visitor only those nearby. Two networks, a phone and failed links: NOT MEASURED.

## More

- [0013](../docs/adr/0013-player-hosted-multiplayer.md)
- [0014](../docs/adr/0014-session-autoload.md)
