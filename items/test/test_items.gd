extends Node
## Automatic checks of the item list: every file in `items/` is in it, ids are given and
## differ, and pictures and tiles exist. A wrong result prints an error.

const LIST: ItemCatalog = preload("res://items/item_catalog.tres")
const TILES: TileSet = preload("res://world/some_tiles.tres")

var _checks: int = 0
var _finished: bool = false


## What is wrong with `list`, whose items should be the files `paths`.
static func faults(list: ItemCatalog, paths: Array[String]) -> Array[String]:
	var found: Array[String] = []
	var ids: Array[StringName] = []
	var listed: Array[String] = []
	var tiles: Array[Vector2i] = []
	var source: TileSetAtlasSource = TILES.get_source(0) as TileSetAtlasSource
	for kind: ItemKind in list.kinds:
		listed.append(kind.resource_path)
		if kind.id.is_empty() or kind.name.is_empty():
			found.append("no id or name: %s" % kind.resource_path)
		if kind.id in ids:
			found.append("id used twice: %s" % kind.id)
		ids.append(kind.id)
		if kind.icon == null or kind.icon.get_size().x <= 0.0:
			found.append("no icon: %s" % kind.id)
		if kind.stack_limit < 1:
			found.append("no room in a stack: %s" % kind.id)
		var block: BlockKind = kind as BlockKind
		if block == null:
			continue
		if block.hardness < 1:
			found.append("no hardness: %s" % kind.id)
		for tile: Vector2i in [block.tile] + block.also_tiles:
			if not source.has_tile(tile):
				found.append("no tile: %s" % kind.id)
			if tile in tiles:
				found.append("a tile of two blocks: %s" % kind.id)
			tiles.append(tile)
	for path: String in paths:
		if not path in listed:
			found.append("not in the list: %s" % path)
	return found


func _ready() -> void:
	var paths: Array[String] = []
	_collect("res://items/loose/", paths)
	_collect("res://items/blocks/", paths)
	_expect(paths.size() == 15, "%d item files" % paths.size())
	_expect(LIST.kinds.size() == 15, "%d items in the list" % LIST.kinds.size())
	_expect(faults(LIST, paths).is_empty(), "the list: %s" % [faults(LIST, paths)])
	for path: String in paths:
		var id: String = path.get_file().get_basename()
		var kind: ItemKind = LIST.find(id)
		_expect(kind != null and kind.resource_path == path, "%s isn't found by its id" % path)
		_expect((kind is BlockKind) == path.begins_with("res://items/blocks/"), "%s: block or not" % path)
	_expect(LIST.find(&"nothing") == null, "an unknown id finds something")
	_expect(LIST.block_of(Vector2i(5, 3)) == LIST.find(&"chest"), "the open chest isn't a chest")
	_expect(LIST.block_of(Vector2i(6, 2)) == null, "the potion's tile is a block")
	_expect(LIST.block_of(Vector2i(-1, -1)) == null, "no tile is a block")
	_check_faults(paths)
	_finished = true
	print("items: %d checks done" % _checks)


func _exit_tree() -> void:
	if not _finished:
		push_error("items: the checks did not finish")


func _expect(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		push_error("items: " + what)


func _collect(folder: String, paths: Array[String]) -> void:
	for entry: String in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"):
			_collect(folder + entry, paths)
		elif entry.ends_with(".tres"):
			paths.append(folder + entry)


## Each fault is found when it is there.
func _check_faults(paths: Array[String]) -> void:
	var short: ItemCatalog = ItemCatalog.new()
	short.kinds = LIST.kinds.slice(1)
	_expect(faults(short, paths).size() == 1, "a missing file isn't found")
	var twice: ItemCatalog = ItemCatalog.new()
	twice.kinds = LIST.kinds.duplicate()
	twice.kinds.append(LIST.kinds[0])
	_expect(faults(twice, paths).size() == 1, "an id used twice isn't found")
	var bad: BlockKind = BlockKind.new()
	bad.id = &"bad"
	bad.name = "bad"
	bad.tile = Vector2i(500, 500)
	var broken: ItemCatalog = ItemCatalog.new()
	broken.kinds = LIST.kinds.duplicate()
	broken.kinds.append(bad)
	_expect(faults(broken, paths).size() == 2, "a missing icon and tile: %s" % [faults(broken, paths)])
	bad.icon = LIST.kinds[0].icon
	bad.tile = Vector2i(5, 3)
	bad.hardness = 0
	_expect(faults(broken, paths).size() == 2, "no hardness and the chest's tile: %s" % [faults(broken, paths)])
