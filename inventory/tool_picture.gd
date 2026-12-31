class_name ToolPicture
extends RefCounted
## The icons of the hotbar's tools. Drawn in code until there is art.

const COLORS: Dictionary[String, Color] = {
	"#": Color(0.18, 0.13, 0.18),
	"o": Color(1.0, 0.86, 0.7),
	"+": Color(0.9, 0.64, 0.47),
	"w": Color(0.93, 0.95, 0.98),
	"g": Color(0.68, 0.74, 0.8),
	"s": Color(0.47, 0.53, 0.61),
}
const PUNCH: Array[String] = [
	"................",
	"...####.####....",
	"..#ooo##ooo###..",
	".#oooo#oooo#oo#.",
	".#oooo#oooo#ooo#",
	".#oooo#oooo#ooo#",
	".#o+oo#o+oo#o+o#",
	".#++++#++++#+++#",
	".##############.",
	".#ooooooooo#ooo#",
	".#oooooooooo#oo#",
	".#++++++++++#o+#",
	"..###########++#",
	"...#ooooooo+++#.",
	"...#oooooo+++#..",
	"...##########...",
]
const WRENCH: Array[String] = [
	".........####...",
	"........#ww#....",
	".......#wg#.....",
	".......#wg#..##.",
	".......#wgg##g#.",
	".......#wggggg#.",
	"......#wgggss#..",
	".....#wggs###...",
	"....#wggs#......",
	"...#wggs#.......",
	"..#wggs#........",
	".#wggs#.........",
	".#ggs#..........",
	".#ss#...........",
	"..##............",
	"................",
]

static var _icons: Dictionary[Hotbar.Tool, ImageTexture] = {}


static func icon_of(tool: Hotbar.Tool) -> ImageTexture:
	if not _icons.has(tool):
		var rows: Array[String] = PUNCH if tool == Hotbar.Tool.PUNCH else WRENCH
		var drawn: Image = Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y: int in rows.size():
			for x: int in rows[y].length():
				if rows[y][x] != ".":
					drawn.set_pixel(x, y, COLORS[rows[y][x]])
		_icons[tool] = ImageTexture.create_from_image(drawn)
	return _icons[tool]
