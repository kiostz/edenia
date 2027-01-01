# The introducer

A small program at Cloudflare that turns a code into a direct link between a host and a visitor ([decision record 0013](../../docs/adr/0013-player-hosted-multiplayer.md)). It passes on what the two need to find each other, and never sees the game. It stores and logs nothing; names and internet addresses pass through it. There is no key or password in this folder.

## Messages

JSON over a WebSocket. `/host` opens a code (`/host?again=K7PM2X` asks for the same one again), `/join/K7PM2X` uses one.

| Message | To | Means |
|---|---|---|
| `code`, `code` | host | this is your code |
| `join`, `id` | host | a visitor came |
| `gone`, `id` | host | that visitor's connection to the introducer ended |
| `id`, `id` | visitor | your number in the game |
| `name`, `offer`, `answer`, `ice`, `failed` with `data` | the other side | passed on unread; the host adds the visitor's `id` |
| `end`, `reason` | both | `no_map`, `host_left`, `too_many`, `busy`, `bad_message` or `time_up`; then it closes, with the same reason |

## Online

`npm run deploy` puts this version online, after `npx wrangler login` in the owner's Cloudflare account. For the first minutes at a new address some connections fail. `npx wrangler delete` takes it offline, and nobody can host or join then.

## Run it on this computer

Needs Node 22.19 or newer, and no account.

```
npm install     # once, about 220 MB in node_modules, out of git
npm test        # SLOW=1 adds the 30-second limit, 90 seconds
npm run dev     # then start the game with: -- --introducer=ws://127.0.0.1:8787
```

Local limits count by the minute of the clock, so the tests wait out the end of a minute.
