class_name LevelHud
extends Node
## The on-screen controls of a level: top bar, menu, chat, touch controls, bag, talking with
## NPCs and playing together. Connects them to each other, to the player, the piles, the
## blocks, the NPCs, the session and the save.
## A level gives it the player and stands it below the player in the scene, so the player is
## ready first.

## The closed bar covers another part of the top of the screen, in view pixels: a notch
## appeared or went away. Not sent for the first value; ask `covered_top()` at the start.
signal covered_top_changed(height: float)

## Seconds for which the bar says what happened, such as that a visitor couldn't connect.
const NEWS_TIME: float = 6.0
## What an NPC says until the first word of an answer.
const THINKING: String = "…"

@export var player: Player
## Everyone in the level who can be talked to.
@export var npcs: Array[Npc] = []
## The level's map and bags. Without it nothing can be picked up, dropped or built, and the
## bag is empty.
@export var shared_map: SharedMap
## Breaking and placing on the level's map. Without it a press on the map does nothing.
@export var block_work: BlockWork
## Keeps the map and the bag. Without it every start is a new one.
@export var saved_level: SavedLevel

var _is_typing: bool = false
## The menu shows the real touch controls below its touch page.
var _is_touch_page_open: bool = false
## The last value the level knows: from `covered_top_changed`, or read at the start.
var _covered: float = 0.0
## Who the player talks with, or null.
var _talking_to: Npc
## Who this device's player is for the rules, with the bag and the hotbar.
var _own: Carrier
var _inventory: Inventory
var _hotbar: Hotbar
## For each NPC the other player whose answer it shows or showed last.
var _answered: Dictionary[Npc, int] = {}
## An AI answer came from another player's device.
var _has_heard_ai: bool = false
## The last try was to join, so it can be tried again.
var _was_joining: bool = false
## What the bar says about the save. Empty when all is well.
var _save_line: String = ""

@onready var _settings: GameSettings = get_node(^"/root/Settings")
@onready var _session: GameSession = get_node(^"/root/Session")
@onready var _touch_controls: TouchControls = $TouchControls
@onready var _chat_field: ChatField = $ChatField
@onready var _chat_panel: ChatPanel = $ChatPanel
@onready var _top_bar: TopBar = $TopBar
@onready var _menu: GameMenu = $GameMenu
@onready var _talk_button: TalkButton = $TalkButton
@onready var _talk: NpcTalk = $NpcTalk
@onready var _shared_talk: SharedTalk = $SharedTalk
@onready var _bag: BagPanel = $BagPanel
@onready var _drop_dialog: DropDialog = $DropDialog
@onready var _map_press: MapPress = $MapPress
@onready var _cover: LoadingCover = $LoadingCover


func _ready() -> void:
	_covered = covered_top()
	_chat_field.typing_changed.connect(_on_chat_typing_changed)
	_chat_field.message_posted.connect(_on_chat_message_posted)
	_chat_field.space_changed.connect(_top_bar.set_lowest)
	_top_bar.chat_pressed.connect(_chat_field.toggle)
	_top_bar.menu_pressed.connect(_menu.open.bind(false))
	_menu.opened_changed.connect(_on_menu_opened_changed)
	_menu.touch_page_changed.connect(_on_touch_page_changed)
	_menu.quit_chosen.connect(get_tree().quit)
	_top_bar.moved.connect(_on_top_bar_moved)
	_connect_talk()
	_connect_bag()
	_connect_map()
	_connect_save()
	_connect_session()
	# The bar found its place before anything was connected.
	_on_top_bar_moved()


func _exit_tree() -> void:
	_settings.changed.disconnect(_show_keys)
	_session.state_changed.disconnect(_show_session)
	_session.players_changed.disconnect(_show_session)
	_session.failed.disconnect(_on_session_failed)
	_session.someone_failed.disconnect(_on_someone_failed)
	_session.entered.disconnect(_load_anew)
	_session.left.disconnect(_load_anew)


func _notification(what: int) -> void:
	# Android's back button.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if _is_typing:
			_chat_field.toggle()
		elif _drop_dialog.visible:
			_drop_dialog.close()
		elif _bag.is_open():
			_bag.set_open(false)
		else:
			_menu.go_back()


## Height of the strip at the top of the view that the closed bar covers, notch included.
func covered_top() -> float:
	return _top_bar.closed_bottom()


func _on_top_bar_moved() -> void:
	_place_chat_panel()
	player.set_bubble_top_margin(covered_top())
	for npc: Npc in npcs:
		npc.set_bubble_top_margin(covered_top())
	if shared_map != null and shared_map.other_players != null:
		shared_map.other_players.set_bubble_top_margin(covered_top())
	_talk_button.top_margin = covered_top()
	_touch_controls.set_covered(_top_bar.bottom())
	if covered_top() != _covered:
		_covered = covered_top()
		covered_top_changed.emit(_covered)


## Hidden while the touch page is open. The bar keeps the panel's height meanwhile.
func _place_chat_panel() -> void:
	var height: float = 0.0 if _is_touch_page_open else _top_bar.panel_height()
	_chat_panel.place(_top_bar.top_inset(), height)


func _on_chat_typing_changed(typing: bool) -> void:
	_is_typing = typing
	_update_controls()


func _on_menu_opened_changed(open: bool) -> void:
	if open:
		_drop_dialog.close()
	_update_chat_field()
	_update_controls()


func _on_drop_dialog_opened_changed(_open: bool) -> void:
	_update_chat_field()
	_update_controls()


func _update_chat_field() -> void:
	_chat_field.set_enabled(not (_cover.visible or _menu.is_open() or _drop_dialog.visible))


func _on_touch_page_changed(open: bool) -> void:
	_is_touch_page_open = open
	_touch_controls.set_editing(open)
	_top_bar.visible = not open
	_place_chat_panel()
	_update_bag()
	_update_touch_controls.call_deferred()


## Loading, typing, which a talk is too, the menu and the drop dialog each keep the controls
## off.
func _is_free() -> bool:
	return not (_cover.visible or _is_typing or _menu.is_open() or _drop_dialog.visible)


## The one place that switches the controls.
func _update_controls() -> void:
	var is_free: bool = _is_free()
	player.set_controls_enabled(is_free)
	_talk_button.set_enabled(is_free)
	if block_work != null:
		block_work.set_enabled(is_free)
	if not is_free:
		_map_press.cancel()
	_update_bag()
	_update_touch_controls.call_deferred()


func _on_chat_message_posted(_sender_id: int, text: String) -> void:
	_show_own(text)
	_shared_talk.say(text)


func _show_own(text: String) -> void:
	player.say(text)
	_chat_panel.add_message(_shared_talk.own_name(), text)


## Shown on the touch page. Otherwise hidden while typing, behind the menu and the drop
## dialog. The bar and the chat panel only cover them. On the touch page a press on the jump
## button still presses it, but there the player ignores it.
## Called deferred: hidden in the middle of a touch, the joystick would let go of the
## finger holding it.
func _update_touch_controls() -> void:
	_touch_controls.visible = _is_touch_page_open or _is_free()


# Bag, hotbar and piles


func _connect_bag() -> void:
	_own = Carrier.new(_session.own_id(), _bag.tuning.bag_slots) if shared_map == null else shared_map.own
	_inventory = _own.inventory
	_hotbar = _own.hotbar
	_bag.area_changed.connect(_on_bag_area_changed)
	_bag.drop_pressed.connect(_on_drop_pressed)
	_drop_dialog.opened_changed.connect(_on_drop_dialog_opened_changed)
	_drop_dialog.chosen.connect(_on_drop_chosen)
	_bag.setup(_inventory, _hotbar)
	if shared_map == null:
		_bag.asked.connect(_own.do)
	else:
		_bag.asked.connect(shared_map.ask)
		shared_map.told.connect(_on_told)


## The hotbar also shows on the touch page, so the player sees which place is taken.
func _update_bag() -> void:
	if _is_free():
		_bag.set_mode(BagPanel.Mode.PLAY)
	elif _is_touch_page_open or _drop_dialog.visible:
		_bag.set_mode(BagPanel.Mode.LOOK)
	else:
		_bag.set_mode(BagPanel.Mode.HIDDEN)


func _on_bag_area_changed() -> void:
	_touch_controls.set_taken(_bag.taken())
	_touch_controls.keep_free(_bag.closed_bar())


func _on_told(line: Carrier.Line) -> void:
	_bag.tell(Carrier.text_of(line))


func _on_drop_pressed(item: ItemKind) -> void:
	if shared_map != null:
		_drop_dialog.open(item, _inventory.total(item), not _menu.is_phone())


func _on_drop_chosen(item: ItemKind, amount: int) -> void:
	shared_map.ask(PlayerAsk.drop(item, amount))


# Pressing on the map


func _connect_map() -> void:
	_map_press.is_for_map = _is_for_map
	if block_work == null:
		return
	block_work.refused.connect(_on_told.bind(Carrier.Line.NO_ROOM))
	_map_press.pressed.connect(_on_map_pressed)
	_map_press.held.connect(_on_map_held)
	_map_press.released.connect(block_work.release)
	_map_press.mouse_moved.connect(block_work.use_mouse.bind(true))


## The joystick and the jump button let presses go on to the map, and an NPC gets them only
## after it.
func _is_for_map(at: Vector2, is_finger: bool) -> bool:
	if block_work == null or not _is_free() or (is_finger and _touch_controls.takes(at)):
		return false
	var point: Vector2 = _in_level(at)
	for npc: Npc in npcs:
		if npc.is_at(point):
			return false
	return true


func _on_map_pressed(at: Vector2, is_finger: bool) -> void:
	block_work.use_mouse(not is_finger)
	block_work.press(_in_level(at))


func _on_map_held(at: Vector2) -> void:
	block_work.aim(_in_level(at))


func _in_level(at: Vector2) -> Vector2:
	return player.get_canvas_transform().affine_inverse() * at


# The save


func _connect_save() -> void:
	if saved_level == null:
		return
	saved_level.trouble_changed.connect(_on_save_trouble_changed)
	saved_level.loaded.connect(_on_level_loaded)
	saved_level.watch(npcs)
	if saved_level.is_loading():
		_cover.show()
		_update_chat_field()
		_update_controls()


func _on_level_loaded() -> void:
	if _cover.visible:
		_cover.hide()
		_update_chat_field()
		_update_controls()


func _on_save_trouble_changed(trouble: GameSave.Trouble) -> void:
	_save_line = GameSave.text_of(trouble)
	_show_note()
	if trouble == GameSave.Trouble.OLDER or trouble == GameSave.Trouble.DAMAGED:
		get_tree().create_timer(NEWS_TIME).timeout.connect(_end_save_line.bind(_save_line))


## Unless the bar says something else about the save by now.
func _end_save_line(line: String) -> void:
	if _save_line == line:
		_save_line = ""
		_show_note()


# Talking with NPCs


func _connect_talk() -> void:
	_settings.changed.connect(_show_keys)
	_show_keys()
	for npc: Npc in npcs:
		npc.player_came.connect(_on_player_came)
		npc.tapped.connect(_on_npc_tapped)
	_talk_button.watch(player, npcs)
	_talk_button.chosen.connect(_on_talk_chosen)
	_chat_field.talk_message_posted.connect(_on_talk_message_posted)
	_chat_field.talk_ended.connect(_on_talk_ended)
	_talk.reply_changed.connect(_on_reply_changed)
	_talk.reply_finished.connect(_on_reply_finished)
	_talk.summary_written.connect(_on_summary_written)
	_talk.ai_changed.connect(_on_ai_changed)
	_on_ai_changed(_talk.uses_ai())
	_shared_talk.setup(npcs.size())
	_shared_talk.turn_given.connect(_on_turn_given)
	_shared_talk.turn_lost.connect(_on_turn_lost)
	_shared_talk.turn_changed.connect(_on_turn_changed)
	_shared_talk.heard.connect(_on_heard)


## The player's keys, on the Talk button and in what NPCs know. Phones have no keys.
func _show_keys() -> void:
	var names: Dictionary[String, String] = KeyNames.of(_settings)
	_talk.set_key_names(names)
	_talk_button.show_key("" if _menu.is_phone() else names["interact"])


func _on_player_came(npc: Npc) -> void:
	_talk.prepare(npc)
	# Whether this is a phone may be settled after this node is ready.
	_show_keys()


func _on_talk_chosen(npc: Npc) -> void:
	_shared_talk.want_turn(npcs.find(npc))


func _on_npc_tapped(npc: Npc) -> void:
	if _talk_button.can_reach(npc):
		_on_talk_chosen(npc)


## The answer takes a moment while playing together. By now the player may have walked away or
## opened the menu.
func _on_turn_given(index: int) -> void:
	var npc: Npc = npcs[index]
	if not _talk_button.can_reach(npc) or not _chat_field.open_talk(npc.sheet.npc_name):
		_shared_talk.end_talk()
		return
	_talking_to = npc
	_talk.begin(npc)


func _on_turn_lost(index: int) -> void:
	if _talking_to == null:
		return
	# Closes the field, which ends the talk.
	_chat_field.toggle()
	_tell_news("%s stopped waiting." % npcs[index].sheet.npc_name)


func _on_turn_changed(index: int) -> void:
	_talk_button.show_busy(npcs[index], _shared_talk.other_talker(index))


## What another player said, or an NPC said to them.
func _on_heard(line: TalkLine) -> void:
	var who: String = _shared_talk.name_of(line.sender)
	if line.kind == TalkLine.Kind.SAID:
		_show_other(line.sender, who, line.text)
		return
	var npc: Npc = npcs[line.npc]
	match line.kind:
		TalkLine.Kind.ASKED:
			_show_other(line.sender, who, line.text)
			_answered[npc] = line.sender
			npc.say(THINKING)
		TalkLine.Kind.GROWING, TalkLine.Kind.ANSWERED:
			_answered[npc] = line.sender
			npc.say(line.text)
			if line.is_by_ai and not _has_heard_ai:
				_has_heard_ai = true
				_on_ai_changed(_talk.uses_ai())
			if line.kind == TalkLine.Kind.ANSWERED:
				_chat_panel.add_message(npc.sheet.npc_name, line.text)
		TalkLine.Kind.ENDED:
			if npc.is_saying(THINKING):
				npc.stop_saying()
			else:
				npc.finish_saying()


func _show_other(id: int, player_name: String, text: String) -> void:
	if shared_map != null and shared_map.other_players != null:
		shared_map.other_players.say(id, text)
	_chat_panel.add_message(player_name, text)


## Takes away what a muted player still shows.
func _on_mute_chosen(id: int, is_muted: bool) -> void:
	_shared_talk.set_muted(id, is_muted)
	if is_muted:
		if shared_map != null and shared_map.other_players != null:
			shared_map.other_players.hush(id)
		for npc: Npc in npcs:
			if npc != _talking_to and _answered.get(npc, TalkLine.NOBODY) == id:
				npc.hush()
	_show_session()


func _on_talk_message_posted(text: String) -> void:
	_show_own(text)
	_shared_talk.ask(text)
	_talking_to.say(THINKING)
	_answered.erase(_talking_to)
	_chat_field.set_can_send(false)
	# May answer at once.
	_talk.send(text)


func _on_reply_changed(text: String) -> void:
	_talking_to.say(text)
	_shared_talk.answer(text, false, _talk.uses_ai())


func _on_reply_finished(text: String) -> void:
	_talking_to.say(text)
	_shared_talk.answer(text, true, _talk.uses_ai())
	_chat_panel.add_message(_talking_to.sheet.npc_name, text)
	_chat_field.set_can_send(true)


func _on_talk_ended() -> void:
	# A reply that is cut off is reported now, so who it came from is still needed.
	_talk.end()
	_shared_talk.end_talk()
	_talking_to.stop_saying()
	_talking_to = null


## Only in test builds, so a wrong summary is noticed.
func _on_summary_written(npc: Npc, text: String) -> void:
	if OS.is_debug_build():
		_chat_panel.add_message("%s remembers" % npc.sheet.npc_name, text)


func _on_ai_changed(on: bool) -> void:
	for npc: Npc in npcs:
		npc.show_ai(on or _has_heard_ai)


# Playing together


func _connect_session() -> void:
	var page: PlayTogetherPage = _menu.together_page()
	page.set_can_play(_session.can_play())
	page.set_player_name(_settings.player_name())
	page.host_chosen.connect(_on_host_chosen)
	page.join_chosen.connect(_on_join_chosen)
	page.cancel_chosen.connect(_session.leave)
	page.leave_chosen.connect(_session.leave)
	page.mute_chosen.connect(_on_mute_chosen)
	_session.state_changed.connect(_show_session)
	_session.players_changed.connect(_show_session)
	_session.failed.connect(_on_session_failed)
	_session.someone_failed.connect(_on_someone_failed)
	_session.entered.connect(_load_anew)
	_session.left.connect(_load_anew)
	_show_session()
	if _session.is_host():
		# The next thing a host does is giving the code to a friend.
		_menu.open_together()
	var notice: GameSession.Reason = _session.take_notice()
	if notice != GameSession.Reason.NONE:
		_show_failure(notice, false)


func _on_host_chosen(player_name: String) -> void:
	_was_joining = false
	_settings.set_player_name(player_name)
	_session.host(player_name)


func _on_join_chosen(player_name: String, code: String) -> void:
	_was_joining = true
	_settings.set_player_name(player_name)
	_session.join(player_name, code)


func _show_session() -> void:
	var page: PlayTogetherPage = _menu.together_page()
	_show_note()
	match _session.state():
		GameSession.State.ALONE:
			page.show_form()
		GameSession.State.OPENING:
			page.show_waiting("Opening the map…")
		GameSession.State.JOINING:
			page.show_waiting("Connecting…")
		_:
			var muted: Array[int] = []
			muted.assign(_session.players().keys().filter(_shared_talk.is_muted))
			page.show_together(
				_session.code(), _session.players(), _session.own_id(), muted, _session.is_host()
			)


## What is wrong with the save, or else the code and the number of players.
func _show_note() -> void:
	if _session.is_together() and _save_line.is_empty():
		_top_bar.set_note("%s, %d of %d" % [
			_session.code(), _session.players().size(), GameSession.TUNING.most_players,
		])
	else:
		_top_bar.set_note(_save_line)


func _on_session_failed(reason: GameSession.Reason) -> void:
	_show_failure(reason, _was_joining)


func _show_failure(reason: GameSession.Reason, can_try_again: bool) -> void:
	_menu.together_page().show_failure(
		GameSession.text_of(reason, _session.own_name()), can_try_again
	)
	# The player may have closed the menu and walked on meanwhile.
	_menu.open_together()


func _on_someone_failed(player_name: String) -> void:
	_tell_news("%s couldn't connect" % player_name)


func _tell_news(text: String) -> void:
	_top_bar.set_note(text)
	get_tree().create_timer(NEWS_TIME).timeout.connect(_show_session)


## Nothing of the map before may be left over.
func _load_anew() -> void:
	get_tree().reload_current_scene.call_deferred()
