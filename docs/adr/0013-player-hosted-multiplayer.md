# 0013: A player's PC hosts, over direct WebRTC links

**Status:** Accepted (2027-01-01)
**Date:** 2027-01-01
**Engine version:** 4.8.stable.official.6b1d9928d

## APIs checked

- `WebRTCMultiplayerPeer.create_server`, `create_client`, `add_peer`: https://docs.godotengine.org/en/4.8/classes/class_webrtcmultiplayerpeer.html. The host is number 1; each link has reliable, unreliable and ordered channels, and more can be added; Android needs the internet permission.
- `WebRTCPeerConnection.initialize`, `create_offer`, `add_ice_candidate`, `poll`: https://docs.godotengine.org/en/4.8/classes/class_webrtcpeerconnection.html. The two sides exchange a few texts through some other way, then connect; `STATE_FAILED` reports a refused link. The page doesn't mention that desktop and phones need an add-on; the [add-on's page](https://github.com/godotengine/webrtc-native) does.
- `WebSocketPeer`: https://docs.godotengine.org/en/4.8/classes/class_websocketpeer.html. Talks to a web service, encrypted with a `wss://` address; the certificate is checked.
- `@rpc`, channels: https://docs.godotengine.org/en/4.8/tutorials/networking/high_level_multiplayer.html. The node must have the same path on both sides; separate channels don't hold each other up; "treat all client input as untrusted".
- `SceneMultiplayer.allow_object_decoding`, `server_relay`, `auth_callback`: https://docs.godotengine.org/en/4.8/classes/class_scenemultiplayer.html. Decoding objects can run foreign code and is off by default; a new player can be checked before being let in.
- `OfflineMultiplayerPeer`: https://docs.godotengine.org/en/4.8/classes/class_offlinemultiplayerpeer.html. The default when alone; this device then counts as the server.

Not engine APIs: [webrtc-native 1.2.2](https://github.com/godotengine/webrtc-native/releases) (MIT licence), whose build script covers Windows, Mac, Linux, Android and iPhone. It says Godot 4.3 or later. NOT tried on 4.8.

## Context

Players want to build together, from PCs and phones, and also alone without internet. Who decides, and how devices reach each other, shapes every feature that changes the map or a bag. Home routers refuse calls from outside, so two homes need help to find each other.

## Decision

One player's PC hosts and decides everything. Up to 16 players, the host included; phones only join. A small Cloudflare Worker turns a code into an introduction; after that all game data goes over direct WebRTC links. There is no relay: a refused link shows an error. The host's rules don't depend on the screen, so a rented server could run them later.

The user ruled all of this on 2026-12-31, for the best speed and without rent.

## Options considered

### A. A player hosts; WebRTC links; a Worker introduces (picked)

- Pros: no rent; the shortest way between players; no router settings; one way for PC and phone; the Worker sees no game data.
- Cons: the map is open only while its owner plays; some networks refuse direct links; the host can cheat; a second C++ add-on.
- Breaks first as load grows: the host's upload, about 0.6 Mbit/s with 16 players and 8 with 64 (estimated).
- Standard way? Yes for building with friends: Stardew Valley, [Terraria](https://terraria.wiki.gg/wiki/Multiplayer) and [Minecraft](https://minecraft.wiki/w/Multiplayer) let a player host (community wikis). Godot's own [example](https://github.com/godotengine/godot-demo-projects/tree/master/networking/webrtc_signaling) introduces WebRTC players through a small web service.
- Why it wins: it meets every ruling, and Godot's maintainers make the add-on.
- Risk if ignored: rent from the first day, or friends who have to change their router.

### B. A player hosts; Epic Online Services connects them

- Pros: free; includes a relay, so more friends get through.
- Cons: an account with Epic and its terms; a community add-on; a large library on phones.
- Breaks first as load grows: the host's upload, as in A.
- Standard way? Yes, it is made for this ([Epic's page](https://dev.epicgames.com/docs/epic-online-services/multiplayer/nat-p2p-interface/p2p-reference)).
- Why it loses: the user chose the Worker. It is the fallback if A's add-on fails on 4.8 or phones.

### C. A rented server

- Pros: always open; nobody can cheat; every network works.
- Cons: rent, upkeep and protection; every step takes the longer way through the server.
- Breaks first as load grows: the monthly bill.
- Standard way? Yes for open worlds with strangers, as [Growtopia](https://www.gamedeveloper.com/business/two-guys-made-an-mmo-the-growtopia-postmortem).
- Why it loses: friends on one map don't need it, and it isn't offline.

## Cost

| Cost | Number | Measured or estimated | How |
|---|---|---|---|
| Frame time | desktop 1.3 ms with 16 players and 1.5 ms with 64, against 0.8 ms alone (budget 16.6 ms); phone NOT MEASURED (budget 33.3 ms) | measured 2027-01-02, without the network | `online/test/test_load_players.tscn` |
| Memory | 99 MB with 16 players, 102 MB with 64 (budget 1.5 GB); phone NOT MEASURED | measured 2027-01-02, desktop | same load test |
| Host's upload | 0.7 Mbit/s with 16 players | measured 2027-01-02, 16 copies on one Mac | the system's counter, `nettop` |
| Building together | 1.1 to 1.7 ms for the host with 16 players and 2.2 to 4.0 ms with 64; 16 and 190 KB a second more to send | measured 2027-01-02, without the network | `world/test/test_load_together.tscn` |
| Talking together | 3.7 to 4.0 ms for the host with 16 players and 9.3 ms with 64; 26 and 375 KB a second more to send | measured 2027-01-02, without the network | `world/test/test_load_talk.tscn` |
| Build size | NOT MEASURED (budget: none). The add-on's download is 37 MB for all platforms together | measured, download only | release page |

## Rules it adds

- The host decides every change to map, piles and bags. A visitor's device asks, and shows the result when it comes (0013).
- Playing alone goes the same way, with this device as host. Never write a second set of rules for it (0013).
- The host checks who asks, reach, amount and free squares. Never trust a value from another device (0013).
- Send item ids, squares and plain numbers, never nodes, paths or objects. Don't turn on `allow_object_decoding` ([docs](https://docs.godotengine.org/en/4.8/classes/class_scenemultiplayer.html)) (0013).
- Positions go unreliable and ordered; map and bags reliable; chat reliable on a channel of its own (0013).
- Host rules hold no input, camera or drawing (0013).
- Only `online/` may name WebRTC, WebSocket or the Worker, and the game must start and play alone without the add-on (0013).
- No game data goes through the Worker, and no key or secret is in the game (0013).

`AGENTS.md` names the second exception to "GDScript only": this add-on, and the Worker's JavaScript in `online/worker/`.

## Validation

The first slice: a PC and a phone on two networks walk on one map, with delay, upload and refused links written down. Then a check with 4 players and 1,000 random actions in which no item is lost or copied, and the load test at 16 and 64.

## Depends on / Supersedes

Builds on [0002](0002-map-objects-as-tiles.md) and [0012](0012-game-save.md). [0008](0008-npc-ai-on-the-device.md) stands: each device runs its own AI, and its text only shows.
