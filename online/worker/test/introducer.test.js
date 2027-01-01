// Runs the introducer on this computer and talks to it as the game does. No account needed.
import { after, before, test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const PORT = 8791;
const ROOT = `ws://127.0.0.1:${PORT}`;
const state = mkdtempSync(join(tmpdir(), "introducer-"));
let server;
// The limit on joins counts every test here.
let joins = 0;

class Client {
	constructor(path) {
		if (path.startsWith("/join/")) joins++;
		this.messages = [];
		this.waiting = [];
		this.socket = new WebSocket(ROOT + path);
		this.closed = new Promise((done) => this.socket.addEventListener("close", done));
		this.socket.addEventListener("message", (e) => {
			this.messages.push(JSON.parse(e.data));
			this.waiting.shift()?.();
		});
	}
	async next(time) {
		if (this.messages.length === 0) {
			await within(new Promise((done) => this.waiting.push(done)), "a message", time);
		}
		return this.messages.shift();
	}
	// The reason the introducer gives, which comes last.
	async end() {
		let message;
		do message = await this.next();
		while (message.type !== "end");
		this.socket.close();
		return message.reason;
	}
	send(message) {
		this.socket.send(typeof message === "string" ? message : JSON.stringify(message));
	}
}

function within(promise, what, time = 5000) {
	let timer;
	const late = new Promise((_, fail) => {
		timer = setTimeout(() => fail(new Error(`no ${what} within ${time} ms`)), time);
	});
	return Promise.race([promise, late]).finally(() => clearTimeout(timer));
}

async function open() {
	const host = new Client("/host");
	const { type, code } = await host.next();
	assert.equal(type, "code");
	return { host, code };
}

async function enter(host, code) {
	const visitor = new Client(`/join/${code}`);
	const { type, id } = await visitor.next();
	assert.equal(type, "id");
	assert.deepEqual(await host.next(), { type: "join", id });
	return { visitor, id };
}

before(async () => {
	// The local limits count by the minute of the clock, and no test may run across two.
	const left = 60_000 - (Date.now() % 60_000);
	if (left < 15_000) await new Promise((done) => setTimeout(done, left));
	server = spawn(
		"node_modules/.bin/wrangler",
		["dev", "--local", "--port", `${PORT}`, "--persist-to", state, "--show-interactive-dev-session=false"],
		{ stdio: ["ignore", "pipe", "pipe"], env: { ...process.env, WRANGLER_SEND_METRICS: "false" } },
	);
	let log = "";
	const ready = new Promise((done, fail) => {
		const look = (data) => {
			log += data;
			if (log.includes("Ready on")) done();
		};
		server.stdout.on("data", look);
		server.stderr.on("data", look);
		server.on("exit", () => fail(new Error(log)));
	});
	await within(ready, "start", 30_000).catch((error) => {
		throw new Error(`${error.message}\n${log}`);
	});
});

after(async () => {
	const ended = new Promise((done) => server.on("exit", done));
	server.kill("SIGTERM");
	await ended;
	rmSync(state, { recursive: true });
});

test("a host gets a code, and the same one again after a break", async () => {
	const { host, code } = await open();
	assert.match(code, /^[A-HJKMNP-Z2-9]{6}$/);
	const other = new Client(`/host?again=${code}`);
	assert.notEqual((await other.next()).code, code, "two hosts share a code");
	host.socket.close();
	await within(host.closed, "close");
	let again;
	for (let i = 0; i < 10 && again !== code; i++) {
		const back = new Client(`/host?again=${code}`);
		again = (await back.next()).code;
		back.socket.close();
		await within(back.closed, "close");
	}
	assert.equal(again, code);
	other.socket.close();
});

test("an unknown or impossible code", async () => {
	assert.equal(await new Client("/join/AAAAAA").end(), "no_map");
	assert.equal(await new Client("/join/AAAAA0").end(), "no_map");
});

test("passes on between a visitor and the host, and to nobody else", async () => {
	const { host, code } = await open();
	const one = await enter(host, code);
	const two = await enter(host, code);
	assert.notEqual(one.id, two.id);
	one.visitor.send({ type: "offer", data: "my offer", id: two.id });
	assert.deepEqual(await host.next(), { type: "offer", id: one.id, data: "my offer" });
	host.send({ type: "answer", id: one.id, data: "my answer" });
	assert.deepEqual(await one.visitor.next(), { type: "answer", id: one.id, data: "my answer" });
	assert.equal(two.visitor.messages.length, 0, "a visitor got what was for another");
	// To someone who isn't there: nothing happens.
	host.send({ type: "ice", id: 5, data: "x" });
	host.send("nonsense");
	two.visitor.send({ type: "failed", data: "" });
	assert.deepEqual(await host.next(), { type: "failed", id: two.id, data: "" });
	two.visitor.socket.close();
	assert.deepEqual(await host.next(), { type: "gone", id: two.id });
	host.socket.close();
	assert.equal(await one.visitor.end(), "host_left");
	assert.equal(await new Client(`/join/${code}`).end(), "no_map", "the code outlives its host");
});

test("refuses what is too large, too much or not a message", async () => {
	const { host, code } = await open();
	const frame = JSON.stringify({ type: "ice", data: "" }).length;
	const large = await enter(host, code);
	large.visitor.send({ type: "ice", data: "x".repeat(16 * 1024 - frame) });
	assert.equal((await host.next()).data.length, 16 * 1024 - frame);
	large.visitor.send({ type: "ice", data: "x".repeat(16 * 1024 - frame + 1) });
	assert.equal(await large.visitor.end(), "bad_message");
	assert.equal((await host.next()).type, "gone");

	const many = await enter(host, code);
	for (let i = 0; i < 65; i++) many.visitor.send({ type: "ice", data: `${i}` });
	for (let i = 0; i < 64; i++) assert.equal((await host.next()).data, `${i}`);
	assert.equal(await many.visitor.end(), "bad_message");
	assert.equal((await host.next()).type, "gone");

	const wrong = await enter(host, code);
	wrong.visitor.send({ type: "code", data: "AAAAAA" });
	assert.equal(await wrong.visitor.end(), "bad_message");
	host.socket.close();
});

test("the 9th visitor at once, and the 21st join in a minute", async () => {
	const { host, code } = await open();
	const inside = [];
	for (let i = 0; i < 8; i++) inside.push(await enter(host, code));
	assert.equal(await new Client(`/join/${code}`).end(), "busy");
	assert.ok(joins < 20, `the tests before took ${joins} joins`);
	while (joins < 20) assert.equal(await new Client("/join/AAAAAA").end(), "no_map");
	assert.equal(await new Client("/join/AAAAAA").end(), "too_many");
	host.socket.close();
	for (const { visitor } of inside) assert.equal(await visitor.end(), "host_left");
});

test("a visitor who takes more than 30 seconds", { skip: !process.env.SLOW }, async () => {
	// The limit on joins is full for a minute.
	await new Promise((done) => setTimeout(done, 61_000));
	const { host, code } = await open();
	const { visitor } = await enter(host, code);
	assert.deepEqual(await visitor.next(35_000), { type: "end", reason: "time_up" });
	host.socket.close();
});
