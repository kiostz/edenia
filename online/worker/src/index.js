// The introducer: turns a code into a direct link between a host and a visitor. It passes on
// what the two need to find each other, and never sees the game. README.md has the messages.
import { DurableObject } from "cloudflare:workers";

// As in online/join_code.gd.
const SIGNS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
const LENGTH = 6;
const CODE = new RegExp(`^[${SIGNS}]{${LENGTH}}$`);
const CODE_TRIES = 5;

const MOST_BYTES = 16 * 1024;
// For each visitor, both ways together.
const MOST_MESSAGES = 64;
const MOST_VISITORS = 8;
const VISITOR_TIME = 30_000;
const LARGEST_ID = 2 ** 31 - 1;
// "name" and "failed" are for the host, who otherwise couldn't say who didn't get through.
const PASSED_ON = ["name", "offer", "answer", "ice", "failed"];

// Why a connection ended. Sent twice: as a message, because closing a WebSocket can take long,
// and with the close, because Godot drops a message that arrives together with it.
const NO_MAP = "no_map";
const HOST_LEFT = "host_left";
const TOO_MANY = "too_many";
const BUSY = "busy";
const BAD_MESSAGE = "bad_message";
const TIME_UP = "time_up";

export default {
	async fetch(request, env) {
		if (request.headers.get("Upgrade") !== "websocket") {
			return new Response("This is the code service of a game.\n", { status: 426 });
		}
		const url = new URL(request.url);
		const address = request.headers.get("CF-Connecting-IP") ?? "unknown";
		if (url.pathname === "/host") {
			if (!(await env.HOSTS.limit({ key: address })).success) return refuse(TOO_MANY);
			return host(request, env, url.searchParams.get("again"));
		}
		if (url.pathname.startsWith("/join/")) {
			if (!(await env.JOINS.limit({ key: address })).success) return refuse(TOO_MANY);
			const code = url.pathname.slice("/join/".length);
			if (!CODE.test(code)) return refuse(NO_MAP);
			return room(env, code).fetch(new Request(`https://room/join/${code}`, request));
		}
		return refuse(BAD_MESSAGE);
	},
};

// `again` is the code this host had before its connection broke.
async function host(request, env, again) {
	for (let i = 0; i < CODE_TRIES; i++) {
		const code = i === 0 && CODE.test(again ?? "") ? again : newCode();
		const answer = await room(env, code).fetch(new Request(`https://room/host/${code}`, request));
		if (answer.status === 101) return answer;
	}
	return refuse(BUSY);
}

function room(env, code) {
	return env.ROOMS.get(env.ROOMS.idFromName(code));
}

function newCode() {
	let code = "";
	while (code.length < LENGTH) {
		const [byte] = crypto.getRandomValues(new Uint8Array(1));
		// Left out, or the first signs would come more often.
		if (byte < 256 - (256 % SIGNS.length)) code += SIGNS[byte % SIGNS.length];
	}
	return code;
}

// A game can't read the status of a refused WebSocket, so it is opened and closed.
function refuse(reason) {
	const [client, server] = Object.values(new WebSocketPair());
	server.accept();
	end(server, reason);
	return new Response(null, { status: 101, webSocket: client });
}

// One code: its host and the visitors who are connecting right now. It sleeps between messages,
// so everything it knows is kept with the connections.
export class Room extends DurableObject {
	async fetch(request) {
		const [, role, code] = new URL(request.url).pathname.split("/");
		const [host] = this.ctx.getWebSockets("host");
		if (role === "host") {
			if (host) return new Response(null, { status: 409 });
			return this.#open(["host"], { role }, (socket) => send(socket, { type: "code", code }));
		}
		if (!host) return refuse(NO_MAP);
		const visitors = this.ctx.getWebSockets("visitor");
		if (visitors.length >= MOST_VISITORS) return refuse(BUSY);
		let id;
		do {
			id = 2 + (crypto.getRandomValues(new Uint32Array(1))[0] % (LARGEST_ID - 1));
		} while (this.ctx.getWebSockets(`${id}`).length > 0);
		const until = Date.now() + VISITOR_TIME;
		if (visitors.length === 0) await this.ctx.storage.setAlarm(until);
		return this.#open(["visitor", `${id}`], { role, id, until, messages: 0 }, (socket) => {
			send(socket, { type: "id", id });
			send(host, { type: "join", id });
		});
	}

	webSocketMessage(socket, text) {
		const from = socket.deserializeAttachment();
		const message = read(text);
		if (!message) {
			// A host with a fault keeps its visitors.
			if (from.role !== "host") end(socket, BAD_MESSAGE);
			return;
		}
		const isHost = from.role === "host";
		const [visitor] = isHost ? this.ctx.getWebSockets(`${message.id}`) : [socket];
		const [host] = this.ctx.getWebSockets("host");
		// The visitor may have left while the host was answering.
		if (!visitor || !host) return;
		const about = visitor.deserializeAttachment();
		if (about?.role !== "join" || ++about.messages > MOST_MESSAGES) {
			end(visitor, BAD_MESSAGE);
			return;
		}
		visitor.serializeAttachment(about);
		send(isHost ? visitor : host, { type: message.type, id: about.id, data: message.data });
	}

	webSocketClose(socket) {
		end(socket);
		this.#left(socket);
	}

	webSocketError(socket) {
		this.#left(socket);
	}

	async alarm() {
		let next = Infinity;
		for (const visitor of this.ctx.getWebSockets("visitor")) {
			const { until } = visitor.deserializeAttachment();
			if (until <= Date.now()) end(visitor, TIME_UP);
			else next = Math.min(next, until);
		}
		if (next !== Infinity) await this.ctx.storage.setAlarm(next);
	}

	#open(tags, about, first) {
		const [client, server] = Object.values(new WebSocketPair());
		this.ctx.acceptWebSocket(server, tags);
		server.serializeAttachment(about);
		first(server);
		return new Response(null, { status: 101, webSocket: client });
	}

	#left(socket) {
		const about = socket.deserializeAttachment();
		if (about?.role === "host") {
			for (const visitor of this.ctx.getWebSockets("visitor")) end(visitor, HOST_LEFT);
		} else if (about) {
			const [host] = this.ctx.getWebSockets("host");
			if (host) send(host, { type: "gone", id: about.id });
		}
	}
}

function read(text) {
	if (typeof text !== "string" || new TextEncoder().encode(text).length > MOST_BYTES) return null;
	try {
		const message = JSON.parse(text);
		const isGood = PASSED_ON.includes(message?.type) && typeof message.data === "string";
		return isGood ? message : null;
	} catch {
		return null;
	}
}

function send(socket, message) {
	try {
		socket.send(JSON.stringify(message));
	} catch {
		// It closed a moment ago; its own close is handled.
	}
}

// Also answers a close from the other side, which would wait for it otherwise.
function end(socket, reason) {
	if (reason) send(socket, { type: "end", reason });
	try {
		socket.close(1000, reason);
	} catch {
		// It closed a moment ago.
	}
}
