class_name PlayerAsk
extends RefCounted
## One thing a player wants done to the map or to their bag. Whoever decides may say no.

enum Kind { HIT, PLACE, DROP, MOVE, CHOOSE, SELECT, TOOL, LOCK, TIDY }

var kind: Kind
## The kind of item it is about. Null for a hit, the tool and tidying up.
var item: ItemKind
## For a hit and for placing.
var square: Vector2i = Vector2i.ZERO
## The slot or the place of the hotbar it is about.
var from: int = 0
## The slot to move to.
var to: int = 0
## How many to drop, which tool, or 1 to lock and 0 to open a place.
var number: int = 0


static func hit(at: Vector2i) -> PlayerAsk:
	var ask: PlayerAsk = PlayerAsk.new(Kind.HIT, null)
	ask.square = at
	return ask


static func place(block: BlockKind, at: Vector2i) -> PlayerAsk:
	var ask: PlayerAsk = PlayerAsk.new(Kind.PLACE, block)
	ask.square = at
	return ask


static func drop(what: ItemKind, amount: int) -> PlayerAsk:
	var ask: PlayerAsk = PlayerAsk.new(Kind.DROP, what)
	ask.number = amount
	return ask


## `what` is in slot `slot` now.
static func move(what: ItemKind, slot: int, to_slot: int) -> PlayerAsk:
	var ask: PlayerAsk = PlayerAsk.new(Kind.MOVE, what)
	ask.from = slot
	ask.to = to_slot
	return ask


## Selects it, and puts it in the hotbar.
static func choose(what: ItemKind) -> PlayerAsk:
	return PlayerAsk.new(Kind.CHOOSE, what)


## Selects it where it is.
static func select(what: ItemKind) -> PlayerAsk:
	return PlayerAsk.new(Kind.SELECT, what)


static func hold(which: Hotbar.Tool) -> PlayerAsk:
	var ask: PlayerAsk = PlayerAsk.new(Kind.TOOL, null)
	ask.number = which
	return ask


## `what` is in `hotbar_place` now.
static func lock(what: ItemKind, hotbar_place: int, locked: bool) -> PlayerAsk:
	var ask: PlayerAsk = PlayerAsk.new(Kind.LOCK, what)
	ask.from = hotbar_place
	ask.number = 1 if locked else 0
	return ask


## Selects the tool if the selected item isn't in the hotbar.
static func tidy() -> PlayerAsk:
	return PlayerAsk.new(Kind.TIDY, null)


func _init(as_kind: Kind, about: ItemKind) -> void:
	kind = as_kind
	item = about


## Whether it changes nothing but the bag and the hotbar.
func is_for_bag() -> bool:
	return kind >= Kind.MOVE
