class_name PartnerLook
extends RefCounted
## The shared look of level 10 v3 «Пуск» (card docs/levels/05.md; D279):
## one colour and one icon per purpose, so the board, a machine and the lever
## or plate that drives it read as one thing. For this level it replaces «all
## she uses is signal yellow» (D65): levers and plates take the colour of
## what they do. Roles and their colours live in `partner_look.roles` of
## `data/objects.json`:
## - crane — lever T, the crane, tank C's cells;
## - pump — pump M and plate D1 that opens its valve;
## - power — the current: switch S, the furnace and the light;
## - door — door E;
## - switch — rail switch H and the way it sends a cart;
## - stop — the stops and locks: lever U, plates D2 and D3.
## Static helpers only: the icons are drawn on any `CanvasItem`.

const ROLES: Array[String] = ["crane", "pump", "power", "door", "switch", "stop"]
## The icons, by what they show (board, badges on machines, levers, needs).
const ICONS: Array[String] = ["crane", "pump", "power", "door", "light", "switch", "stop", "plate", "lever", "wood", "fire", "water"]
const DARK := Color("#141518")
## Tank C's cells: full, empty, their rims.
const CELL_FULL := Color("#7fb3d9")
const CELL_EMPTY := Color("#2a3540")
const CELL_EDGE := Color("#4a4e55")


## The colour of a role, white when it is unknown.
static func colour(role: String) -> Color:
	if _colours.has(role):
		return _colours[role]
	var found := Color.WHITE
	var roles: Variant = data().get("roles")
	if roles is Dictionary and (roles as Dictionary).has(role):
		var html := str((roles as Dictionary)[role])
		if Color.html_is_valid(html):
			found = Color.html(html)
	_colours[role] = found
	return found


## The role whose colour an icon wears: a badge shows the machine's colour,
## whatever drives it.
static func icon_role(icon: String) -> String:
	match icon:
		"light", "power", "fire", "wood":
			return "power"
		"plate", "lever":
			return "stop"
	return icon if icon in ROLES else "switch"


## `partner_look` of objects.json, read once (`Content.objects()` parses the
## file on every call, and the look asks for colours every frame).
static var _data := {}
static var _colours := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Content.objects().get("partner_look", {}) as Dictionary
	return _data


static func number(key: String, fallback: float) -> float:
	return float(data().get(key, fallback))


## A running dash and dot line along `points`: dash, gap, dot, gap; it runs by
## `offset` px (grows with world time, so it runs back under Shift). Dark
## under-stroke first, so it reads on brick and on iron alike.
static func draw_link(item: CanvasItem, points: PackedVector2Array, colour: Color, offset: float, width: float) -> void:
	if points.size() < 2:
		return
	var dash := number("link_dash_px", 18.0)
	var dot := number("link_dot_px", 4.0)
	var gap := number("link_gap_px", 8.0)
	var period := dash + gap + dot + gap
	item.draw_polyline(points, Color(DARK, colour.a * 0.5), width + 3.0)
	# Every dash and dot of the line in one command (one draw call, not one a dash).
	var pieces := PackedVector2Array()
	var walked := 0.0
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		if length <= 0.0:
			continue
		# The first piece that starts on this leg, by its distance along the path.
		var s := walked + fposmod(offset - walked, period) - period
		while s < walked + length:
			_piece(pieces, a, b, walked, length, s, dash)
			_piece(pieces, a, b, walked, length, s + dash + gap, dot)
			s += period
		walked += length
	if not pieces.is_empty():
		item.draw_multiline(pieces, colour, width)


static func _piece(pieces: PackedVector2Array, a: Vector2, b: Vector2, walked: float, length: float, from: float, size: float) -> void:
	var lo := maxf(from - walked, 0.0)
	var hi := minf(from + size - walked, length)
	if hi <= lo:
		return
	pieces.append(a.lerp(b, lo / length))
	pieces.append(a.lerp(b, hi / length))


## Tank C's divisions as the board shows them (D280: the same cells on the
## board and in the crane's cab): `total` cells from `at` to the right, the
## first `full` lit.
static func draw_cells(item: CanvasItem, at: Vector2, full: int, total: int, cell: Vector2, alpha: float = 1.0) -> void:
	for i in total:
		var rect := Rect2(at + Vector2(float(i) * (cell.x + 6.0), 0.0), cell)
		item.draw_rect(rect, Color(CELL_FULL if i < full else CELL_EMPTY, alpha))
		item.draw_rect(rect, Color(CELL_EDGE, alpha), false, 2.0)


## A round badge with an icon in it: the dark disc, a ring of the colour.
static func draw_badge(item: CanvasItem, icon: String, at: Vector2, radius: float, colour: Color) -> void:
	item.draw_circle(at, radius + 1.5, Color(DARK, minf(colour.a + 0.25, 0.85)))
	item.draw_arc(at, radius, 0.0, TAU, 24, colour, 2.0)
	draw_icon(item, icon, at, radius * 1.15, colour)


## An icon `size` px across centred on `at`, in one colour. `turn`: the
## pump's wheel (radians), by the world clock.
static func draw_icon(item: CanvasItem, icon: String, at: Vector2, size: float, colour: Color, turn: float = 0.0) -> void:
	var u := size / 24.0
	var w := maxf(2.0 * u, 1.5)
	match icon:
		"crane":
			# A jib with a hook on its cable.
			item.draw_line(at + Vector2(-9, 10) * u, at + Vector2(-9, -9) * u, colour, w * 1.3)
			item.draw_line(at + Vector2(-11, -9) * u, at + Vector2(10, -9) * u, colour, w * 1.3)
			item.draw_line(at + Vector2(6, -9) * u, at + Vector2(6, 1) * u, colour, w)
			item.draw_arc(at + Vector2(4, 3) * u, 3.0 * u, 0.0, PI, 8, colour, w)
			item.draw_line(at + Vector2(-13, 10) * u, at + Vector2(-5, 10) * u, colour, w * 1.3)
		"pump":
			# A wheel turning in its casing.
			item.draw_arc(at, 9.0 * u, 0.0, TAU, 20, colour, w)
			for i in 4:
				item.draw_line(at, at + Vector2.from_angle(turn + float(i) * TAU / 4.0) * 8.0 * u, colour, w)
			item.draw_line(at + Vector2(9, -4) * u, at + Vector2(13, -4) * u, colour, w * 1.3)
		"power":
			var bolt := PackedVector2Array([Vector2(2, -12), Vector2(-7, 2), Vector2(-1, 2), Vector2(-3, 12), Vector2(7, -3), Vector2(1, -3), Vector2(4, -12)])
			for i in bolt.size():
				bolt[i] = at + bolt[i] * u
			item.draw_colored_polygon(bolt, colour)
		"light":
			item.draw_circle(at + Vector2(0, -3) * u, 7.0 * u, colour)
			item.draw_rect(Rect2(at + Vector2(-4, 4) * u, Vector2(8, 6) * u), colour)
			for i in 5:
				var a := PI + float(i) * PI / 4.0
				item.draw_line(at + Vector2(0, -3) * u + Vector2.from_angle(a) * 9.5 * u, at + Vector2(0, -3) * u + Vector2.from_angle(a) * 12.0 * u, colour, w * 0.8)
		"door":
			item.draw_rect(Rect2(at + Vector2(-7, -11) * u, Vector2(14, 22) * u), colour, false, w)
			item.draw_rect(Rect2(at + Vector2(-7, -11) * u, Vector2(6, 22) * u), colour)
			item.draw_line(at + Vector2(3, 0) * u, at + Vector2(11, 0) * u, colour, w)
			item.draw_line(at + Vector2(8, -3) * u, at + Vector2(11, 0) * u, colour, w)
			item.draw_line(at + Vector2(8, 3) * u, at + Vector2(11, 0) * u, colour, w)
		"switch":
			# Two rails parting at a point.
			item.draw_line(at + Vector2(-11, 8) * u, at + Vector2(-2, 2) * u, colour, w * 1.3)
			item.draw_line(at + Vector2(-2, 2) * u, at + Vector2(11, 2) * u, colour, w * 1.3)
			item.draw_line(at + Vector2(-2, 2) * u, at + Vector2(9, -9) * u, colour, w * 1.3)
			item.draw_circle(at + Vector2(-2, 2) * u, 2.5 * u, colour)
		"stop":
			# A block on the rail across the way.
			item.draw_line(at + Vector2(-12, 8) * u, at + Vector2(12, 8) * u, colour, w * 1.3)
			item.draw_rect(Rect2(at + Vector2(-4, -10) * u, Vector2(8, 18) * u), colour)
			item.draw_line(at + Vector2(-9, -2) * u, at + Vector2(9, -2) * u, DARK, w)
		"plate":
			# A plate on its spring, pressed by a boot.
			item.draw_rect(Rect2(at + Vector2(-11, 2) * u, Vector2(22, 4) * u), colour)
			for i in 3:
				var x := -6.0 + float(i) * 6.0
				item.draw_line(at + Vector2(x - 2, 7) * u, at + Vector2(x + 2, 9) * u, colour, w * 0.8)
				item.draw_line(at + Vector2(x + 2, 9) * u, at + Vector2(x - 2, 11) * u, colour, w * 0.8)
			item.draw_line(at + Vector2(0, -12) * u, at + Vector2(0, -2) * u, colour, w)
			item.draw_line(at + Vector2(-4, -6) * u, at + Vector2(0, -2) * u, colour, w)
			item.draw_line(at + Vector2(4, -6) * u, at + Vector2(0, -2) * u, colour, w)
		"lever":
			item.draw_rect(Rect2(at + Vector2(-8, 6) * u, Vector2(16, 6) * u), colour)
			item.draw_line(at + Vector2(0, 6) * u, at + Vector2(7, -9) * u, colour, w * 1.3)
			item.draw_circle(at + Vector2(7, -9) * u, 3.5 * u, colour)
		"wood":
			for i in 2:
				var y := float(i) * 8.0 - 3.0
				item.draw_rect(Rect2(at + Vector2(-11, y - 3) * u, Vector2(20, 6) * u), colour)
				item.draw_circle(at + Vector2(10, y) * u, 3.0 * u, colour.darkened(0.3))
		"fire":
			var flame := PackedVector2Array([Vector2(0, -12), Vector2(7, -1), Vector2(6, 7), Vector2(0, 11), Vector2(-6, 7), Vector2(-7, -2), Vector2(-3, 1)])
			for i in flame.size():
				flame[i] = at + flame[i] * u
			item.draw_colored_polygon(flame, colour)
		"water":
			var drop := PackedVector2Array([Vector2(0, -12), Vector2(6, 0), Vector2(6, 4), Vector2(3, 9), Vector2(-3, 9), Vector2(-6, 4), Vector2(-6, 0)])
			for i in drop.size():
				drop[i] = at + drop[i] * u
			item.draw_colored_polygon(drop, colour)
		_:
			item.draw_circle(at, 4.0 * u, colour)
