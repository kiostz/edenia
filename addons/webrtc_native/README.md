# webrtc_native

Godot's own [WebRTC add-on](https://github.com/godotengine/webrtc-native), unchanged, version 1.2.2. It connects players' devices directly ([decision record 0013](../../docs/adr/0013-player-hosted-multiplayer.md)). Only [online/direct_links.gd](../../online/direct_links.gd) uses it. The game starts and plays alone without it.

## Set it up

```
addons/webrtc_native/setup.sh          # downloads 37 MB once; Git Bash on Windows
```

Restart the Godot editor afterwards. The download stays in `~/.cache/webrtc_native` (`WEBRTC_CACHE` changes that). After deleting `.godot`, run it again: Godot 4.8 crashes when a first `--import` finds an add-on that isn't in `.godot/extension_list.cfg`.

`setup.sh` names the exact version and its SHA-256 fingerprint. Everything it unpacks stays out of git.

## Good to know

- Version 1.2.2 hangs when Godot closes while a connection was never let go of: close it, disconnect its signals and drop every reference first ([report](https://github.com/godotengine/webrtc-native/issues/206)). `DirectLinks.close()` does.
- On Linux, 1.2.1 and older can crash while closing ([report](https://github.com/godotengine/webrtc-native/issues/195)).

## Licences

MIT, and those of the libraries inside it, in the `LICENSE.*` files that `setup.sh` unpacks. A build we give to players has to include them all.
