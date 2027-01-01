extends Node
## Automatic checks of the rules without nodes: bag, hotbar, and tap, hold or drag. A wrong
## result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")

var _checks: int = 0
var _finished: bool = false
var _kinds: Array[ItemKind] = LIST.kinds
var _potion: ItemKind = LIST.find(&"potion")
var _sword: ItemKind = LIST.find(&"sword")


func _ready() -> void:
	_check_add()
	_check_take()
	_check_move()
	_check_signals()
	_check_hotbar()
	_check_locks()
	_check_oldest()
	_check_used_up()
	_check_selection()
	_check_tool()
	_check_press()
	_check_take_over()
	_check_asks()
	_check_nothing_lost()
	_finished = true
	print("inventory: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("inventory: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("inventory: " + what)


## The slots as text, such as `potion 60, -`.
func _slots(bag: Inventory) -> String:
	var parts: Array[String] = []
	for index: int in bag.size():
		var item: ItemKind = bag.item_at(index)
		_expect((item == null) == (bag.amount_at(index) == 0), "slot %d: item and amount" % index)
		parts.append("-" if item == null else "%s %d" % [item.id, bag.amount_at(index)])
	return ", ".join(parts)


func _expect_slots(bag: Inventory, slots: String, what: String) -> void:
	_expect(_slots(bag) == slots, "%s: %s" % [what, _slots(bag)])


func _bag(slots: int, amounts: Array[int]) -> Inventory:
	var bag: Inventory = Inventory.new(slots)
	for amount: int in amounts:
		bag.add(_potion, amount)
	return bag


## As a press on that place does.
func _toggle(bar: Hotbar, place: int) -> void:
	if bar.item_at(place) != null and bar.item_at(place) == bar.selected():
		bar.hold(bar.tool())
	elif bar.item_at(place) != null:
		bar.select(bar.item_at(place))


func _check_add() -> void:
	var bag: Inventory = _bag(3, [99, 1])
	_expect_slots(bag, "potion 100, -, -", "99 and 1")
	_expect(bag.add(_potion, 1) == 0, "101 don't fit")
	_expect_slots(bag, "potion 100, potion 1, -", "100 and 1")
	_expect_slots(_bag(3, [101]), "potion 100, potion 1, -", "101")
	_expect_slots(_bag(3, [250]), "potion 100, potion 100, potion 50", "250")
	bag = _bag(3, [160])
	bag.move(0, 2)
	bag.move(1, 0)
	_expect_slots(bag, "potion 60, -, potion 100", "after moving")
	bag.take(_potion, 10)
	_expect_slots(bag, "potion 60, -, potion 90", "10 taken")
	bag.add(_potion, 50)
	_expect_slots(bag, "potion 100, -, potion 100", "50 more")
	bag.add(_potion, 20)
	_expect_slots(bag, "potion 100, potion 20, potion 100", "20 more")
	bag = _bag(16, [1600])
	_expect(bag.add(_potion, 5) == 5 and bag.add(_sword, 5) == 5, "a full bag takes something")
	bag.take(_potion, 2)
	_expect(bag.add(_potion, 5) == 3, "a slot at 98 takes other than 2")
	_expect(bag.total(_potion) == 1600, "the total is %d" % bag.total(_potion))
	_expect(bag.add(_potion, 0) == 0 and bag.add(_potion, -5) == 0, "adding 0 or less")
	_expect(bag.total(_potion) == 1600, "adding 0 or less changed the total")


func _check_take() -> void:
	var bag: Inventory = _bag(3, [250])
	_expect(bag.take(_potion, 60) == 60, "60 can't be taken")
	_expect_slots(bag, "potion 100, potion 90, -", "60 of 250 taken")
	_expect(bag.take(_sword, 1) == 0, "a sword was taken from potions")
	_expect(bag.take(_potion, -1) == 0, "-1 was taken")
	_expect(bag.take(_potion, 999) == 190, "more than there is was taken")
	_expect_slots(bag, "-, -, -", "all taken")
	_expect(bag.total(_potion) == 0, "a total stays")


func _check_move() -> void:
	var bag: Inventory = _bag(4, [160])
	bag.take(_potion, 40)
	bag.add(_sword, 3)
	_expect_slots(bag, "potion 100, potion 20, sword 3, -", "before moving")
	bag.move(0, 1)
	_expect_slots(bag, "potion 20, potion 100, sword 3, -", "joined up to 100")
	bag.move(0, 1)
	_expect_slots(bag, "potion 20, potion 100, sword 3, -", "onto a full slot")
	bag.move(0, 2)
	_expect_slots(bag, "sword 3, potion 100, potion 20, -", "changed places")
	bag.move(0, 3)
	_expect_slots(bag, "-, potion 100, potion 20, sword 3", "to an empty slot")
	bag.move(0, 1)
	bag.move(1, 1)
	_expect_slots(bag, "-, potion 100, potion 20, sword 3", "an empty slot, or onto itself")
	_expect(bag.total(_potion) == 120, "moving changed the total")


func _check_signals() -> void:
	var bag: Inventory = Inventory.new(3)
	var slots: Array[int] = []
	var totals: Array[int] = []
	bag.slot_changed.connect(func(index: int) -> void: slots.append(index))
	var note_total: Callable = func(item: ItemKind) -> void: totals.append(bag.total(item))
	bag.total_changed.connect(note_total)
	bag.add(_potion, 150)
	_expect(slots == [0, 1] and totals == [150], "adding reports %s and %s" % [slots, totals])
	bag.move(1, 2)
	_expect(totals == [150], "moving reports a new total")
	slots.clear()
	bag.add(_sword, 0)
	bag.take(_sword, 1)
	_expect(slots.is_empty() and totals == [150], "nothing changed, but it was reported")
	# It holds the bag, and the bag holds it.
	bag.total_changed.disconnect(note_total)


# Hotbar


## A bag with 5 of each of the first `count` kinds.
func _stocked(count: int) -> Inventory:
	var bag: Inventory = Inventory.new(16)
	for index: int in count:
		bag.add(_kinds[index], 5)
	return bag


## The bar's kinds by their number in the list, `-` for a free place, `*` behind a locked one.
func _bar(bar: Hotbar) -> String:
	var parts: Array[String] = []
	for place: int in Hotbar.PLACES:
		var item: ItemKind = bar.item_at(place)
		var text: String = "-" if item == null else str(_kinds.find(item))
		parts.append(text + ("*" if bar.is_locked(place) else ""))
	return " ".join(parts)


func _expect_bar(bar: Hotbar, places: String, what: String) -> void:
	_expect(_bar(bar) == places, "%s: %s" % [what, _bar(bar)])


func _filled(bag: Inventory) -> Hotbar:
	var bar: Hotbar = Hotbar.new(bag)
	for index: int in Hotbar.PLACES:
		_expect(bar.choose(_kinds[index]), "item %d doesn't enter" % index)
	return bar


func _check_hotbar() -> void:
	var bag: Inventory = _stocked(10)
	var bar: Hotbar = _filled(bag)
	_expect_bar(bar, "0 1 2 3 4 5", "six items")
	bar.choose(_kinds[2])
	_expect_bar(bar, "0 1 2 3 4 5", "an item that is there")
	_expect(bar.selected() == _kinds[2], "it isn't selected")
	bar.choose(_kinds[6])
	_expect_bar(bar, "1 2 3 4 5 6", "a seventh item")
	_expect(bar.selected() == _kinds[6], "the seventh isn't selected")


func _check_locks() -> void:
	var bag: Inventory = _stocked(10)
	var bar: Hotbar = _filled(bag)
	bar.toggle_lock(0)
	bar.toggle_lock(3)
	bar.choose(_kinds[7])
	_expect_bar(bar, "0* 2 4 3* 5 7", "two locked")
	bar.toggle_lock(5)
	bar.choose(_kinds[8])
	_expect_bar(bar, "0* 4 5 3* 8 7*", "the last one locked too")
	for place: int in [1, 2, 4]:
		bar.toggle_lock(place)
	_expect(not bar.choose(_kinds[9]), "an item enters six locks")
	_expect_bar(bar, "0* 4* 5* 3* 8* 7*", "six locked")
	_expect(bar.selected() == _kinds[9], "the refused item isn't selected")
	bar.forget_missing()
	_expect(bar.selected() == null, "an item outside the bar stays selected")
	_expect(bar.choose(_kinds[5]), "a locked item is refused")
	bar.forget_missing()
	_expect(bar.selected() == _kinds[5], "an item in the bar is forgotten")
	var empty: Hotbar = Hotbar.new(bag)
	_expect(not empty.toggle_lock(0) and not empty.is_locked(0), "a free place can be locked")


func _check_oldest() -> void:
	var bag: Inventory = _stocked(10)
	var bar: Hotbar = _filled(bag)
	bag.take(_kinds[1], 5)
	_expect_bar(bar, "0 - 2 3 4 5", "the second used up")
	bar.choose(_kinds[7])
	_expect_bar(bar, "0 7 2 3 4 5", "a free place refilled")
	bar.choose(_kinds[8])
	_expect_bar(bar, "7 2 3 4 5 8", "the first left")
	bar.choose(_kinds[9])
	_expect_bar(bar, "7 3 4 5 8 9", "the oldest left, not the first in the row")


func _check_used_up() -> void:
	var bag: Inventory = _stocked(3)
	var bar: Hotbar = Hotbar.new(bag)
	var changes: Array[int] = []
	for index: int in 3:
		bar.choose(_kinds[index])
	bar.changed.connect(func() -> void: changes.append(1))
	bar.toggle_lock(1)
	_toggle(bar, 1)
	bag.take(_kinds[1], 5)
	_expect_bar(bar, "0 1* 2 - - -", "a locked item used up")
	_expect(bar.selected() == _kinds[1], "a locked item used up is unselected")
	bag.add(_kinds[1], 2)
	_expect_bar(bar, "0 1* 2 - - -", "it is picked up again")
	bag.take(_kinds[1], 2)
	bar.toggle_lock(1)
	_expect_bar(bar, "0 - 2 - - -", "unlocked with none left")
	_expect(bar.selected() == null, "it is still selected")
	_toggle(bar, 2)
	bag.take(_kinds[2], 5)
	_expect_bar(bar, "0 - - - - -", "an unlocked item used up")
	_expect(bar.selected() == null, "an item that is gone is selected")
	_expect(changes.size() == 6, "%d changes reported" % changes.size())


func _check_selection() -> void:
	var bag: Inventory = _stocked(2)
	var bar: Hotbar = Hotbar.new(bag)
	bar.choose(_kinds[0])
	bar.choose(_kinds[1])
	_toggle(bar, 0)
	_expect(bar.selected() == _kinds[0], "the first isn't selected")
	_toggle(bar, 0)
	_expect(bar.selected() == null, "selected twice, it stays")
	_toggle(bar, 5)
	_expect(bar.selected() == null, "a free place selects something")
	_toggle(bar, 1)
	_toggle(bar, 5)
	_expect(bar.selected() == _kinds[1], "a free place unselects")


func _check_tool() -> void:
	var bag: Inventory = _stocked(2)
	var bar: Hotbar = Hotbar.new(bag)
	var changes: Array[int] = []
	bar.selected_changed.connect(func() -> void: changes.append(1))
	_expect(bar.has_tool(Hotbar.Tool.PUNCH), "a new bar doesn't punch")
	bar.hold(bar.next_tool())
	_expect(bar.has_tool(Hotbar.Tool.WRENCH) and not bar.has_tool(Hotbar.Tool.PUNCH), "tapped, it isn't the wrench")
	bar.hold(bar.next_tool())
	_expect(bar.has_tool(Hotbar.Tool.PUNCH), "tapped twice, it isn't the punch")
	bar.hold(bar.next_tool())
	bar.choose(_kinds[0])
	_expect(not bar.has_tool(Hotbar.Tool.WRENCH) and bar.tool() == Hotbar.Tool.WRENCH, "an item doesn't take the place of the tool")
	bar.hold(bar.next_tool())
	_expect(bar.has_tool(Hotbar.Tool.WRENCH) and bar.selected() == null, "from an item, a tap changes the tool")
	bar.choose(_kinds[0])
	_toggle(bar, 0)
	_expect(bar.has_tool(Hotbar.Tool.WRENCH), "an item unselected doesn't give the tool")
	bar.choose(_kinds[1])
	bag.take(_kinds[1], 5)
	_expect(bar.has_tool(Hotbar.Tool.WRENCH), "an item used up doesn't give the tool")
	_expect(changes.size() == 9, "%d changes of the selection" % changes.size())


func _check_press() -> void:
	var press: Press = Press.new(0.5, 12.0)
	press.press(Vector2.ZERO, true)
	_expect(not press.advance(0.49), "a hold after 0.49 s")
	_expect(press.release(), "0.49 s is no tap")
	press.press(Vector2.ZERO, true)
	_expect(not press.advance(0.25) and press.advance(0.25), "no hold after 0.5 s")
	_expect(not press.advance(1.0), "a second hold")
	_expect(not press.move(Vector2(50.0, 0.0)), "a hold becomes a drag")
	_expect(not press.release(), "a hold ends as a tap")
	press.press(Vector2.ZERO, false)
	_expect(not press.advance(5.0) and press.release(), "without holding, a long press is no tap")
	press.press(Vector2(5.0, 5.0), true)
	_expect(not press.move(Vector2(16.9, 5.0)) and press.release(), "11.9 pixels is no tap")
	press.press(Vector2(5.0, 5.0), true)
	_expect(press.move(Vector2(17.0, 5.0)), "12 pixels is no drag")
	_expect(press.move(Vector2(5.0, 5.0)), "back at the start the drag ends")
	_expect(not press.advance(5.0) and not press.release(), "a drag ends as a hold or tap")
	press.press(Vector2.ZERO, true)
	press.cancel()
	_expect(not press.advance(5.0) and not press.release(), "a canceled press does something")


## Bag and what lies outside it always hold the same together.
func _check_take_over() -> void:
	var crate: ItemKind = LIST.find(&"crate")
	var one: Carrier = Carrier.new(1, 4)
	var two: Carrier = Carrier.new(2, 4)
	one.inventory.add(_potion, 150)
	one.inventory.add(_sword, 3)
	two.inventory.add(crate, 7)
	two.inventory.add(_sword, 2)
	two.inventory.move(1, 2)
	for kind: ItemKind in [crate, _sword]:
		two.hotbar.choose(kind)
	two.hotbar.toggle_lock(1)
	two.hotbar.hold(Hotbar.Tool.WRENCH)
	var told: Array[String] = []
	one.inventory.slot_changed.connect(func(index: int) -> void: told.append("slot %d" % index))
	one.inventory.total_changed.connect(func(item: ItemKind) -> void: told.append(String(item.id)))
	one.take_over(two)
	_expect(_slots(one.inventory) == _slots(two.inventory), "taken over: %s" % _slots(one.inventory))
	for kind: ItemKind in _kinds:
		_expect(one.inventory.total(kind) == two.inventory.total(kind), "total of %s" % kind.id)
	told.sort()
	var wanted: Array[String] = ["slot 0", "slot 1", "slot 2", "potion", "sword", String(crate.id)]
	wanted.sort()
	_expect(told == wanted, "told %s, not %s" % [told, wanted])
	_expect(one.hotbar.is_locked(1) and one.hotbar.has_tool(Hotbar.Tool.WRENCH), "the hotbar isn't taken over")
	for place: int in Hotbar.PLACES:
		_expect(one.hotbar.item_at(place) == two.hotbar.item_at(place), "place %d" % place)
	told.clear()
	one.hotbar.changed.connect(func() -> void: told.append("bar"))
	one.hotbar.selected_changed.connect(func() -> void: told.append("selected"))
	one.take_over(two)
	_expect(told.is_empty(), "the same bag again tells %s" % [told])
	two.inventory.add(_potion, 1)
	_expect(one.inventory.total(_potion) == 0, "they share their slots")


## What is asked of a bag may come late, or be nonsense.
func _check_asks() -> void:
	var who: Carrier = Carrier.new(1, 3)
	who.inventory.add(_potion, 5)
	who.do(PlayerAsk.move(_sword, 0, 2))
	who.do(PlayerAsk.move(null, 1, 2))
	for slot: int in [-1, 3, 1_000_000]:
		who.do(PlayerAsk.move(_potion, slot, 1))
		who.do(PlayerAsk.move(_potion, 0, slot))
		who.do(PlayerAsk.lock(_potion, slot + 10, true))
		who.do(PlayerAsk.lock(_potion, -1, true))
	_expect_slots(who.inventory, "potion 5, -, -", "moved what isn't there")
	who.do(PlayerAsk.choose(_sword))
	who.do(PlayerAsk.select(_sword))
	who.do(PlayerAsk.select(null))
	_expect(who.hotbar.selected() == null and who.hotbar.item_at(1) == null, "selected without having it")
	who.do(PlayerAsk.move(_potion, 0, 2))
	_expect_slots(who.inventory, "-, -, potion 5", "a good move")
	who.do(PlayerAsk.choose(_potion))
	for i: int in 2:
		who.do(PlayerAsk.lock(_potion, 0, true))
		_expect(who.hotbar.is_locked(0), "locked twice is open")
	who.do(PlayerAsk.hold(Hotbar.Tool.WRENCH))
	who.do(PlayerAsk.hold(Hotbar.Tool.WRENCH))
	_expect(who.hotbar.has_tool(Hotbar.Tool.WRENCH), "the wrench twice is the punch")


func _check_nothing_lost() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 12
	var bag: Inventory = Inventory.new(16)
	var bar: Hotbar = Hotbar.new(bag)
	var outside: Dictionary[ItemKind, int] = {}
	for kind: ItemKind in _kinds:
		outside[kind] = 250
	var wrong: int = 0
	for step: int in 2000:
		var kind: ItemKind = _kinds[random.randi() % _kinds.size()]
		match random.randi() % 5:
			0, 1:
				var amount: int = random.randi_range(0, outside[kind])
				outside[kind] -= amount - bag.add(kind, amount)
			2:
				outside[kind] += bag.take(kind, random.randi_range(0, 150))
			3:
				bag.move(random.randi() % 16, random.randi() % 16)
			4:
				if bag.total(kind) > 0:
					bar.choose(kind)
				bar.toggle_lock(random.randi() % Hotbar.PLACES)
		var counted: Dictionary[ItemKind, int] = {}
		for index: int in bag.size():
			var item: ItemKind = bag.item_at(index)
			if item != null:
				counted[item] = counted.get(item, 0) + bag.amount_at(index)
				if bag.amount_at(index) > item.stack_limit:
					wrong += 1
		for each: ItemKind in _kinds:
			if counted.get(each, 0) != bag.total(each) or bag.total(each) + outside[each] != 250:
				wrong += 1
		for place: int in Hotbar.PLACES:
			var shown: ItemKind = bar.item_at(place)
			if shown != null and not bar.is_locked(place) and bag.total(shown) == 0:
				wrong += 1
	_expect(wrong == 0, "%d wrong counts in 2000 steps" % wrong)
