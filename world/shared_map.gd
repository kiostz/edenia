class_name SharedMap
extends Node
## The one way to change a level's map and bags. Everything a player wants goes through
## `ask()`: alone and on the host the rules decide at once, on a visitor's device the host is
## asked. Stand it in the level below its `BlockWork` and above its `SavedLevel`.

## Something that is saved changed.
signal changed
## This device's player should read it.
signal told(line: Carrier.Line)
## On the host: someone left, and their bag should be saved now.
signal guest_left
## On a visitor's device: the host's map is here. Put it back, then call `go_on()`.
signal map_came(data: SaveData)

@export var player: Player
@export var piles: Piles
@export var block_work: BlockWork
@export var catalog: ItemCatalog
## Without it the map can't be shared.
@export var other_players: OtherPlayers

## This device's player.
var own: Carrier
var block_rules: BlockRules
var pile_rules: PileRules
## Bags of visitors, by their name in small letters. They wait here until their owner is back.
var bags: Dictionary[String, SavedBag] = {}

var _is_on: bool = true
## Only while this device hosts.
var _host: HostShare
## Only while it visits.
var _visitor: VisitorShare

@onready var _session: GameSession = get_node(^"/root/Session")


func _ready() -> void:
	own = Carrier.new(_session.own_id(), piles.tuning.bag_slots)
	own.stance.follow(player)
	own.told.connect(told.emit)
	block_rules = BlockRules.new(
		block_work.tuning, catalog, block_work.ground, block_work.objects, piles, [player.get_rid()]
	)
	block_rules.carriers.append(own)
	pile_rules = PileRules.new(piles, block_rules.squares, [player.get_rid()])
	var is_shared: bool = _session.is_together() and other_players != null
	block_work.setup(block_rules, own, is_shared and not _session.is_host())
	block_work.asked.connect(ask)
	block_rules.square_changed.connect(changed.emit.unbind(1))
	piles.changed.connect(changed.emit.unbind(1))
	own.inventory.slot_changed.connect(changed.emit.unbind(1))
	own.hotbar.changed.connect(changed.emit)
	own.hotbar.selected_changed.connect(changed.emit)
	if is_shared and _session.is_host():
		_host = HostShare.new(self, _session, other_players)
		_host.changed.connect(changed.emit)
		_host.guest_left.connect(guest_left.emit)
	elif is_shared:
		_is_on = false
		_visitor = VisitorShare.new(self, _session, other_players)
		_visitor.map_came.connect(map_came.emit)


func _exit_tree() -> void:
	if _host != null:
		_host.end()
	if _visitor != null:
		_visitor.end()


func _physics_process(delta: float) -> void:
	if not _is_on or _visitor != null:
		return
	# After the connection ended there is nobody to share with.
	var is_shared: bool = _host != null and _session.is_host()
	if is_shared:
		_host.take_in()
	pile_rules.pick_up(own)
	block_rules.advance(delta)
	if is_shared:
		_host.send_out()


## Whether the map comes from a host.
func is_visitor() -> bool:
	return _visitor != null


## Off, nobody changes anything: the map is being put back.
func set_on(on: bool) -> void:
	_is_on = on


## Visitors don't start on one of `squares`.
func set_taken(squares: Array[Vector2i]) -> void:
	if _host != null:
		_host.set_taken(squares)


func ask(wanted: PlayerAsk) -> void:
	if not _is_on:
		return
	if _visitor != null:
		_visitor.ask(wanted)
	else:
		do_for(own, wanted)


## On a visitor's device: the host's map is put back.
func go_on() -> void:
	_is_on = true
	_visitor.go_on()


## The bags of all visitors as they are now.
func bags_now() -> Dictionary[String, SavedBag]:
	if _host != null:
		_host.keep_bags()
	return bags


## Does what `who` wants if the rules allow it.
func do_for(who: Carrier, wanted: PlayerAsk) -> void:
	match wanted.kind:
		PlayerAsk.Kind.HIT:
			block_rules.hit(who.number, wanted.square)
		PlayerAsk.Kind.PLACE:
			if not block_rules.place(who, wanted.item as BlockKind, wanted.square):
				who.tell(Carrier.Line.NO_ROOM)
		PlayerAsk.Kind.DROP:
			if not pile_rules.drop(who, wanted.item, wanted.number):
				who.tell(Carrier.Line.NO_ROOM)
		_:
			who.do(wanted)
