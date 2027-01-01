class_name Carrier
extends RefCounted
## One player as the rules see them: who, where they stand and what they carry. No input and
## nothing drawn, so a server can hold many.

## Something the player should read.
signal told(line: Line)

enum Line { BAG_FULL, NO_ROOM }

## The player's number in the session. 1 for the host, and alone.
var number: int
var stance: PlayerStance = PlayerStance.new()
var inventory: Inventory
var hotbar: Hotbar
## Numbers of the piles left alone until the player has stopped touching them.
var waiting: Array[int] = []


static func text_of(line: Line) -> String:
	return "Bag is full" if line == Line.BAG_FULL else "No room here"


func _init(as_number: int, slots: int) -> void:
	number = as_number
	inventory = Inventory.new(slots)
	hotbar = Hotbar.new(inventory)


func tell(line: Line) -> void:
	told.emit(line)


## Does what was asked of the bag. Nothing if it isn't possible, or no longer.
func do(ask: PlayerAsk) -> void:
	match ask.kind:
		PlayerAsk.Kind.MOVE:
			var last: int = inventory.size() - 1
			if ask.from == clampi(ask.from, 0, last) and ask.to == clampi(ask.to, 0, last):
				if inventory.item_at(ask.from) == ask.item:
					inventory.move(ask.from, ask.to)
		PlayerAsk.Kind.CHOOSE:
			if inventory.total(ask.item) > 0:
				hotbar.choose(ask.item)
		PlayerAsk.Kind.SELECT:
			if hotbar.has(ask.item):
				hotbar.select(ask.item)
		PlayerAsk.Kind.TOOL:
			hotbar.hold(Hotbar.Tool.WRENCH if ask.number == Hotbar.Tool.WRENCH else Hotbar.Tool.PUNCH)
		PlayerAsk.Kind.LOCK:
			if ask.from >= 0 and ask.from < Hotbar.PLACES and hotbar.item_at(ask.from) == ask.item:
				if hotbar.is_locked(ask.from) != (ask.number == 1):
					hotbar.toggle_lock(ask.from)
		PlayerAsk.Kind.TIDY:
			hotbar.forget_missing()


func take_over(other: Carrier) -> void:
	inventory.take_over(other.inventory)
	hotbar.take_over(other.hotbar)
