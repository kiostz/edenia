#pragma once
// LocalAi: runs one open AI model inside the game, on its own thread. The engine is llama.cpp.
// Every signal is sent on the main thread, from _process().

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <llama.h>

#include <atomic>
#include <condition_variable>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

class LocalAi : public godot::Node {
	GDCLASS(LocalAi, godot::Node)

public:
	LocalAi() = default;
	~LocalAi() override;

	// Starts loading in the background. False if a model is already loading or loaded.
	bool load_model(const godot::String &path, const godot::Dictionary &options);
	// Reads the system text ahead, so that the first reply only has to read the question.
	bool prepare(const godot::String &system_text);
	// Starts a reply. messages: [{role, text}], roles "system", "user", "assistant". False if not ready.
	bool ask(const godot::TypedArray<godot::Dictionary> &messages);
	void stop();
	void unload();
	bool is_ready() const { return ready; }
	bool is_busy() const { return busy; }
	// Memory of the whole program in MB, the model included. 0 where it is not known.
	static double memory_mb();
	void _process(double delta) override;

protected:
	static void _bind_methods();

private:
	struct Message {
		std::string role;
		std::string text;
	};
	struct Event {
		enum Kind { LOADED, LOAD_FAILED, PREPARED, WORDS, FINISHED, FAILED } kind;
		std::string text;
		double seconds = 0;
		int read = 0, reused = 0, written = 0, context = 0;
		double read_ms = 0, first_ms = 0, total_ms = 0;
		bool stopped = false;
	};
	struct Options {
		int context = 2048, threads = 4, max_tokens = 80, top_k = 20;
		float temperature = 0.7f, top_p = 0.8f, presence_penalty = 0.0f;
		uint32_t seed = LLAMA_DEFAULT_SEED;
	};

	std::thread worker;
	std::mutex mutex;
	std::condition_variable wake;
	std::deque<Event> events;
	std::vector<Message> question;
	bool has_question = false;
	bool only_prepare = false;
	int unloads = 0; // events of a freed model are dropped
	std::atomic<bool> quit{ false }, stopping{ false }, writing{ false }, ready{ false }, busy{ false };
	Options options;
	std::string model_path;

	// Used by the worker only.
	llama_model *model = nullptr;
	llama_context *context = nullptr;
	llama_sampler *sampler = nullptr;
	llama_batch_ext *batch = nullptr;
	const llama_vocab *vocab = nullptr;
	std::vector<llama_token> seen; // what the model's memory holds now
	std::vector<llama_token> system_tokens; // what `system_state` was saved after
	std::vector<uint8_t> system_state;

	void run();
	bool open_model(std::string &error);
	void close_model();
	void reply(const std::vector<Message> &messages, bool only_read);
	bool give(std::vector<Message> messages, bool only_read);
	void add_text(std::vector<llama_token> &tokens, const std::string &text, bool special) const;
	bool read(const std::vector<llama_token> &tokens, size_t from, size_t to);
	void send(Event event);
};
