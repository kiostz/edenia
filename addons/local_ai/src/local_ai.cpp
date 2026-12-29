#include "local_ai.h"

#include <ggml-backend.h>
#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstring>

#ifdef _WIN32
#include <windows.h>
// After windows.h.
#include <psapi.h>
#else
#include <dlfcn.h>
#endif

using namespace godot;
using Clock = std::chrono::steady_clock;

static double ms_since(Clock::time_point start) {
	return std::chrono::duration<double, std::milli>(Clock::now() - start).count();
}

static std::mutex log_mutex;
static std::string last_error;

static void on_log(ggml_log_level level, const char *text, void *) {
	if (level == GGML_LOG_LEVEL_ERROR) {
		std::lock_guard<std::mutex> lock(log_mutex);
		last_error = text;
	}
}

// The folder this library was loaded from: the engine's processor and graphics parts lie beside it.
static std::string library_folder() {
	std::string path;
#ifdef _WIN32
	HMODULE module = nullptr;
	GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
			reinterpret_cast<LPCWSTR>(&library_folder), &module);
	wchar_t wide[4096];
	const int length = static_cast<int>(GetModuleFileNameW(module, wide, 4096));
	path.resize(WideCharToMultiByte(CP_UTF8, 0, wide, length, nullptr, 0, nullptr, nullptr));
	WideCharToMultiByte(CP_UTF8, 0, wide, length, path.data(), static_cast<int>(path.size()), nullptr, nullptr);
#else
	Dl_info info;
	if (dladdr(reinterpret_cast<void *>(&library_folder), &info) && info.dli_fname) {
		path = info.dli_fname;
	}
#endif
	const size_t slash = path.find_last_of("/\\");
	return slash == std::string::npos ? "." : path.substr(0, slash);
}

static void start_engine() {
	static std::once_flag once;
	std::call_once(once, [] {
		llama_log_set(on_log, nullptr);
		ggml_backend_load_all_from_path(library_folder().c_str());
		llama_backend_init();
	});
}

// How many bytes of `text` are whole UTF-8 characters. A model may write half a character at a time.
static size_t whole_characters(const std::string &text) {
	size_t start = text.size();
	while (start > 0 && text.size() - start < 4) {
		const unsigned char byte = static_cast<unsigned char>(text[--start]);
		if ((byte & 0xC0) == 0x80) {
			continue;
		}
		const size_t needed = byte >= 0xF0 ? 4 : byte >= 0xE0 ? 3 : byte >= 0xC0 ? 2 : 1;
		return text.size() - start >= needed ? text.size() : start;
	}
	return text.size();
}

LocalAi::~LocalAi() {
	unload();
}

bool LocalAi::load_model(const String &path, const Dictionary &from) {
	if (worker.joinable()) {
		return false;
	}
	options = Options();
	options.context = from.get("context", options.context);
	options.threads = from.get("threads", options.threads);
	options.max_tokens = from.get("max_tokens", options.max_tokens);
	options.top_k = from.get("top_k", options.top_k);
	options.temperature = from.get("temperature", options.temperature);
	options.top_p = from.get("top_p", options.top_p);
	options.presence_penalty = from.get("presence_penalty", options.presence_penalty);
	if (from.has("seed")) {
		options.seed = static_cast<uint32_t>(static_cast<int64_t>(from["seed"]));
	}
	model_path = path.utf8().get_data();
	quit = false;
	stopping = false;
	has_question = false;
	worker = std::thread(&LocalAi::run, this);
	return true;
}

bool LocalAi::give(std::vector<Message> messages, bool only_read) {
	if (!ready || busy) {
		return false;
	}
	{
		std::lock_guard<std::mutex> lock(mutex);
		question = std::move(messages);
		has_question = true;
		only_prepare = only_read;
		stopping = false;
		busy = true;
	}
	wake.notify_one();
	return true;
}

bool LocalAi::prepare(const String &system_text) {
	return give({ { "system", system_text.utf8().get_data() } }, true);
}

bool LocalAi::ask(const TypedArray<Dictionary> &messages) {
	std::vector<Message> list;
	for (int64_t i = 0; i < messages.size(); i++) {
		const Dictionary message = messages[i];
		list.push_back({ String(message.get("role", "user")).utf8().get_data(), String(message.get("text", "")).utf8().get_data() });
	}
	return give(std::move(list), false);
}

double LocalAi::memory_mb() {
#ifdef _WIN32
	PROCESS_MEMORY_COUNTERS counters;
	if (GetProcessMemoryInfo(GetCurrentProcess(), &counters, sizeof(counters))) {
		return counters.WorkingSetSize / 1048576.0;
	}
#else
	if (FILE *file = std::fopen("/proc/self/status", "r")) {
		char line[256];
		long kilobytes = 0;
		while (std::fgets(line, sizeof(line), file)) {
			if (std::strncmp(line, "VmRSS:", 6) == 0) {
				std::sscanf(line + 6, "%ld", &kilobytes);
				break;
			}
		}
		std::fclose(file);
		return kilobytes / 1024.0;
	}
#endif
	return 0;
}

void LocalAi::stop() {
	stopping = true;
}

void LocalAi::unload() {
	{
		std::lock_guard<std::mutex> lock(mutex);
		quit = true;
		stopping = true;
	}
	wake.notify_one();
	if (worker.joinable()) {
		worker.join();
	}
	events.clear();
	has_question = false;
	unloads++;
	ready = false;
	busy = false;
}

void LocalAi::_process(double) {
	std::deque<Event> now;
	{
		std::lock_guard<std::mutex> lock(mutex);
		now.swap(events);
	}
	const int before = unloads;
	for (const Event &event : now) {
		if (before != unloads) {
			return; // whoever got the last signal freed the model
		}
		const String text = String::utf8(event.text.c_str());
		switch (event.kind) {
			case Event::LOADED:
				ready = true;
				emit_signal("loaded", event.seconds);
				break;
			case Event::LOAD_FAILED:
				worker.join();
				emit_signal("load_failed", text);
				break;
			case Event::PREPARED:
				busy = false;
				emit_signal("prepared", event.read_ms);
				break;
			case Event::WORDS:
				emit_signal("words_written", text);
				break;
			case Event::FINISHED: {
				Dictionary numbers;
				numbers["read"] = event.read;
				numbers["reused"] = event.reused;
				numbers["written"] = event.written;
				numbers["context"] = event.context;
				numbers["read_ms"] = event.read_ms;
				numbers["first_ms"] = event.first_ms;
				numbers["total_ms"] = event.total_ms;
				numbers["stopped"] = event.stopped;
				busy = false;
				emit_signal("reply_finished", numbers);
				break;
			}
			case Event::FAILED:
				busy = false;
				emit_signal("reply_failed", text);
				break;
		}
	}
}

void LocalAi::send(Event event) {
	std::lock_guard<std::mutex> lock(mutex);
	events.push_back(std::move(event));
}

void LocalAi::run() {
	const Clock::time_point start = Clock::now();
	start_engine();
	std::string error;
	if (!open_model(error)) {
		close_model();
		Event event{ Event::LOAD_FAILED };
		event.text = error;
		send(event);
		return;
	}
	Event event{ Event::LOADED };
	event.seconds = ms_since(start) / 1000.0;
	send(event);
	while (true) {
		std::vector<Message> messages;
		bool only_read = false;
		{
			std::unique_lock<std::mutex> lock(mutex);
			wake.wait(lock, [this] { return quit || has_question; });
			if (quit) {
				break;
			}
			messages = std::move(question);
			only_read = only_prepare;
			has_question = false;
		}
		reply(messages, only_read);
	}
	close_model();
}

bool LocalAi::open_model(std::string &error) {
	llama_model_params model_params = llama_model_default_params();
	model_params.n_gpu_layers = 0;
	model_params.progress_callback = [](float, void *self) { return !static_cast<LocalAi *>(self)->quit; };
	model_params.progress_callback_user_data = this;
	model = llama_model_load_from_file(model_path.c_str(), model_params);
	if (!model) {
		std::lock_guard<std::mutex> lock(log_mutex);
		error = "the model could not be loaded: " + last_error;
		return false;
	}
	vocab = llama_model_get_vocab(model);
	llama_context_params context_params = llama_context_default_params();
	context_params.n_ctx = options.context;
	context_params.n_batch = 512;
	context_params.n_ubatch = 512;
	context_params.n_threads = options.threads;
	context_params.n_threads_batch = options.threads;
	context_params.abort_callback = [](void *self) { 
		// Breaking off wipes the model's memory, so a reply being written stops between two words.
		const LocalAi *ai = static_cast<LocalAi *>(self);
		return ai->stopping.load() && !ai->writing.load();
	};
	context_params.abort_callback_data = this;
	context = llama_init_from_model(model, context_params);
	if (!context) {
		std::lock_guard<std::mutex> lock(log_mutex);
		error = "not enough memory for the talk: " + last_error;
		return false;
	}
	batch = llama_batch_ext_init(context);
	sampler = llama_sampler_chain_init(llama_sampler_chain_default_params());
	if (options.presence_penalty > 0.0f) {
		llama_sampler_chain_add(sampler, llama_sampler_init_penalties(llama_vocab_n_tokens(vocab), 64, 1.0f, 0.0f, options.presence_penalty));
	}
	llama_sampler_chain_add(sampler, llama_sampler_init_top_k(options.top_k));
	llama_sampler_chain_add(sampler, llama_sampler_init_top_p(options.top_p, 1));
	llama_sampler_chain_add(sampler, llama_sampler_init_temp(options.temperature));
	llama_sampler_chain_add(sampler, llama_sampler_init_dist(options.seed));
	return true;
}

void LocalAi::close_model() {
	llama_sampler_free(sampler);
	if (batch) {
		llama_batch_ext_free(batch);
	}
	if (context) {
		llama_free(context);
	}
	if (model) {
		llama_model_free(model);
	}
	sampler = nullptr;
	batch = nullptr;
	context = nullptr;
	model = nullptr;
	seen.clear();
	system_tokens.clear();
	system_state.clear();
}

void LocalAi::add_text(std::vector<llama_token> &tokens, const std::string &text, bool special) const {
	const int length = static_cast<int>(text.size());
	std::vector<llama_token> piece(length + 8);
	const int count = llama_tokenize(vocab, text.c_str(), length, piece.data(), static_cast<int>(piece.size()), false, special);
	tokens.insert(tokens.end(), piece.begin(), piece.begin() + std::max(count, 0));
}

bool LocalAi::read(const std::vector<llama_token> &tokens, size_t from, size_t to) {
	const size_t step = llama_n_batch(context);
	while (from < to) {
		const size_t end = std::min(from + step, to);
		llama_batch_ext_clear(batch);
		for (size_t i = from; i < end; i++) {
			const int32_t index = llama_batch_ext_add_token(batch, 0, tokens[i]);
			const llama_pos place = static_cast<llama_pos>(i);
			llama_batch_ext_set_pos(batch, index, &place);
			llama_batch_ext_set_output_logits(batch, index, i + 1 == to);
		}
		if (llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch) != 0) {
			// What the memory holds is unknown now, so forget it all.
			llama_memory_clear(llama_get_memory(context), true);
			seen.clear();
			return false;
		}
		seen.insert(seen.end(), tokens.begin() + from, tokens.begin() + end);
		from = end;
	}
	return true;
}

// Qwen's chat format. Only our own marks are read as marks: a player who types one gets plain text.
void LocalAi::reply(const std::vector<Message> &messages, bool only_read) {
	const Clock::time_point start = Clock::now();
	std::vector<llama_token> tokens;
	size_t system_end = 0;
	for (const Message &message : messages) {
		// The empty thinking block switches thinking off. It stays in earlier replies too, so the
		// model's memory of the talk still matches and only the new message has to be read.
		add_text(tokens, "<|im_start|>" + message.role + "\n" + (message.role == "assistant" ? "<think>\n\n</think>\n\n" : ""), true);
		add_text(tokens, message.text, false);
		add_text(tokens, "<|im_end|>\n", true);
		if (message.role == "system" && system_end == 0) {
			system_end = tokens.size();
		}
	}
	if (!only_read) {
		add_text(tokens, "<|im_start|>assistant\n<think>\n\n</think>\n\n", true);
	}

	Event done{ Event::FINISHED };
	if (tokens.size() + options.max_tokens > llama_n_ctx(context)) {
		Event event{ Event::FAILED };
		event.text = "the talk is too long for the model";
		send(event);
		return;
	}

	// Keep what the model has already read; go back to just after the system text if the rest differs.
	// At least one token is always read, because the next word comes from the last one read.
	size_t same = 0;
	while (same < seen.size() && same + 1 < tokens.size() && seen[same] == tokens[same]) {
		same++;
	}
	llama_memory_t memory = llama_get_memory(context);
	if (same < seen.size()) {
		if (same > 0 && llama_memory_seq_rm(memory, 0, static_cast<llama_pos>(same), -1)) {
			seen.resize(same);
		} else {
			llama_memory_clear(memory, true);
			seen.clear();
		}
	}
	// The same after a break-off, which leaves the memory empty.
	const size_t saved = system_tokens.size();
	if (seen.empty() && saved > 0 && saved < tokens.size() && std::equal(system_tokens.begin(), system_tokens.end(), tokens.begin()) &&
			llama_state_seq_set_data(context, system_state.data(), system_state.size(), 0) > 0) {
		seen = system_tokens;
	}
	const size_t reused = seen.size();
	bool ok = true;
	if (seen.size() < system_end) {
		ok = read(tokens, seen.size(), system_end);
		if (ok) {
			system_state.resize(llama_state_seq_get_size(context, 0));
			llama_state_seq_get_data(context, system_state.data(), system_state.size(), 0);
			system_tokens = seen;
		}
	}
	ok = ok && read(tokens, seen.size(), tokens.size());
	done.read = static_cast<int>(tokens.size() - reused);
	done.reused = static_cast<int>(reused);
	done.read_ms = ms_since(start);

	if (only_read && (ok || stopping)) {
		Event event{ Event::PREPARED };
		event.read_ms = done.read_ms;
		send(event);
		return;
	}

	llama_sampler_reset(sampler);
	writing = true;
	std::string waiting;
	while (ok && !stopping && done.written < options.max_tokens) {
		const llama_token token = llama_sampler_sample(sampler, context, -1);
		if (llama_vocab_is_eog(vocab, token)) {
			break;
		}
		char piece[256];
		const int length = llama_token_to_piece(vocab, token, piece, sizeof(piece), 0, false);
		waiting.append(piece, std::max(length, 0));
		done.written++;
		const size_t whole = whole_characters(waiting);
		if (whole > 0) {
			if (done.first_ms == 0) {
				done.first_ms = ms_since(start);
			}
			Event event{ Event::WORDS };
			event.text = waiting.substr(0, whole);
			waiting.erase(0, whole);
			send(event);
		}
		tokens.push_back(token);
		ok = read(tokens, tokens.size() - 1, tokens.size());
	}
	writing = false;
	if (!ok && !stopping) {
		Event event{ Event::FAILED };
		event.text = "the model stopped with an error";
		send(event);
		return;
	}
	done.stopped = stopping;
	done.total_ms = ms_since(start);
	done.context = static_cast<int>(seen.size());
	send(done);
}

void LocalAi::_bind_methods() {
	ClassDB::bind_method(D_METHOD("load_model", "path", "options"), &LocalAi::load_model, DEFVAL(Dictionary()));
	ClassDB::bind_method(D_METHOD("prepare", "system_text"), &LocalAi::prepare);
	ClassDB::bind_method(D_METHOD("ask", "messages"), &LocalAi::ask);
	ClassDB::bind_method(D_METHOD("stop"), &LocalAi::stop);
	ClassDB::bind_method(D_METHOD("unload"), &LocalAi::unload);
	ClassDB::bind_method(D_METHOD("is_ready"), &LocalAi::is_ready);
	ClassDB::bind_method(D_METHOD("is_busy"), &LocalAi::is_busy);
	ADD_SIGNAL(MethodInfo("loaded", PropertyInfo(Variant::FLOAT, "seconds")));
	ADD_SIGNAL(MethodInfo("load_failed", PropertyInfo(Variant::STRING, "reason")));
	ClassDB::bind_static_method("LocalAi", D_METHOD("memory_mb"), &LocalAi::memory_mb);
	ADD_SIGNAL(MethodInfo("prepared", PropertyInfo(Variant::FLOAT, "milliseconds")));
	ADD_SIGNAL(MethodInfo("words_written", PropertyInfo(Variant::STRING, "words")));
	ADD_SIGNAL(MethodInfo("reply_finished", PropertyInfo(Variant::DICTIONARY, "numbers")));
	ADD_SIGNAL(MethodInfo("reply_failed", PropertyInfo(Variant::STRING, "reason")));
}
