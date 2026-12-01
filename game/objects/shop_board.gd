class_name ShopBoard
extends Node2D
## The shop's board of level 10 v3 «Пуск» (card docs/levels/05_new.md): one
## on each floor, on the wall. Four rows (D280, after Artem's play; replaces
## «ни слова» of D244): PUMP, CRANE, LIGHT, DOOR, each with the icon and the
## colour its machine and the lever or plate that drives it wear
## (`PartnerLook`), a lamp lit green while it works, and while it does not,
## the icon of what it lacks in the colour of the element she has to use: the
## bolt of current, switch S, plate D1, wood, a torch's flame, water in the
## furnace. The crane's row shows tank C's divisions as cells (the same cells
## as in the cab). Once the door is open the board lights green with a tick:
## all is ready.
##
## When she touches the past and erases work of her recorded self
## (`RoomTime.acted` left of the head), the rows that worked in the erased
## future and do not work now blink red for `board_blink_seconds`.
##
## An emergency battery keeps the board lit in the dark (unshaded). Only the
## look: it reads the plant (`plant_path`) and records nothing. The pump's
## wheel turns by world time, so under Shift it turns back.

const FRAME := Color("#1b1d21")
const EDGE := Color("#4a4e55")
const ON := Color("#8fd16a")
const OFF := Color("#3a2a26")
const WANT := Color("#d9463b")
const TEXT_DIM := Color("#8a877e")
## The rows, top down: the word's key in `board_words` and the icon and role.
const ROWS: Array[String] = ["pump", "crane", "light", "door"]
const ROW_ICON := {"pump": "pump", "crane": "crane", "light": "light", "door": "door"}
const ROW_ROLE := {"pump": "pump", "crane": "crane", "light": "power", "door": "door"}

## The plant it reads, a sibling.
@export var plant_path := NodePath("../Plant")
## The room's clock: its actions in the past make lost rows blink.
@export var room_time_path := NodePath("../RoomTime")
## The board, in its own pixels from its top left corner.
@export var size := Vector2(416, 256)

var _alpha := 0.9
var _seen: Array = []
var _turn := 0.0
var _words := {}
var _blink_seconds := 2.5
## Per row: the last world tick it was seen working, and seconds of blink left.
var _last_on := {}
var _blink := {}
var _watched: RoomTime = null
var _rows_key: Array = []
var _rows_cache := {}
var _valve_plate: Node = null
var _wheel: Node2D


func _ready() -> void:
	add_to_group("world_clock")
	_alpha = PartnerLook.number("board_alpha", 0.9)
	_blink_seconds = PartnerLook.number("board_blink_seconds", 2.5)
	_words = PartnerLook.data().get("board_words", {}) as Dictionary
	for row in ROWS:
		_last_on[row] = -1
		_blink[row] = 0.0
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	# The pump's wheel turns every tick: its own small canvas item, so the
	# board itself redraws only when what it shows changes.
	_wheel = Node2D.new()
	_wheel.name = "Wheel"
	_wheel.use_parent_material = true
	_wheel.draw.connect(_draw_wheel)
	add_child(_wheel)


## What the board shows now: [pump runs, divisions of C, light, door powered,
## current at all]. Empty without a plant.
func shown() -> Array:
	var plant := _plant()
	if plant == null:
		return []
	return [bool(plant.call("pump_runs")), int(plant.call("divisions")), bool(plant.call("has_power")),
		bool(plant.call("door_powered")), bool(plant.call("has_power"))]


## Whether a row's system works now: the pump pushes water up to C (or would,
## C being full), the crane has pressure, the light is on, current goes to the
## door.
func works(row: String) -> bool:
	return bool(_rows().get(row, [false, []])[0])


## What a row lacks, the first thing she must see to, as [icon, role] (the
## element's own icon and colour); empty while it works.
func needs(row: String) -> Array:
	return _rows().get(row, [false, []])[1] as Array


## Per row [works, needs], worked out again only when the plant's state or
## the valve changed.
func _rows() -> Dictionary:
	var plant := _plant()
	if plant == null:
		return {}
	var key: Array = [plant.call("capture_state"), _valve(plant), bool(plant.call("is_flooded"))]
	if key == _rows_key:
		return _rows_cache
	_rows_key = key
	_rows_cache = {}
	for row in ROWS:
		var on := _works(plant, row)
		var list: Array = [] if on else _needs_of(plant, row)
		_rows_cache[row] = [on, list[0] if not list.is_empty() else []]
	return _rows_cache


func _works(plant: Node, row: String) -> bool:
	match row:
		"pump":
			return bool(plant.call("pump_runs")) and _needs_of(plant, row).is_empty()
		"crane":
			return int(plant.call("divisions")) > 0
		"light":
			return bool(plant.call("has_power"))
		"door":
			return bool(plant.call("door_powered"))
	return false


## Whether the door is open: all is ready (the tick on the board).
func all_set() -> bool:
	var plant := _plant()
	return plant != null and plant.has_method("door_fraction") and float(plant.call("door_fraction")) >= 1.0


## The rows blinking now (tests).
func blinking() -> Array:
	return ROWS.filter(func(row: String) -> bool: return float(_blink[row]) > 0.0)


func _needs_of(plant: Node, row: String) -> Array:
	var state: Dictionary = plant.call("capture_state")
	var power := bool(plant.call("has_power"))
	var list: Array = []
	match row:
		"pump":
			if not power:
				list.append(["power", "power"])
			elif bool(state.get("s_door", false)):
				list.append(["lever", "power"])
			if not bool(state.get("pipe", true)) or bool(state.get("burst", false)):
				list.append(["water", "stop"])
			var valve := _valve(plant)
			if not valve:
				list.append(["plate", "pump"])
		"crane":
			if int(plant.call("divisions")) <= 0:
				list.append(["pump", "pump"])
		"light":
			if not power:
				if int(state.get("fuel", 0)) <= 0:
					list.append(["wood", "crane"])
				elif int(state.get("soak", 0)) > 0 or bool(plant.call("is_flooded")):
					list.append(["water", "stop"])
				else:
					list.append(["fire", "power"])
		"door":
			if not power:
				list.append(["power", "power"])
			elif not bool(state.get("s_door", false)):
				list.append(["lever", "power"])
	return list


func _valve(plant: Node) -> bool:
	if _valve_plate == null or not is_instance_valid(_valve_plate):
		var id := str(plant.get("plate_id"))
		var room := get_parent()
		if room == null:
			return false
		for child in room.get_children():
			if str(child.get("object_id")) == id:
				_valve_plate = child
	return _valve_plate != null and bool(_valve_plate.get("pressed"))


func _plant() -> Node:
	return get_node_or_null(plant_path)


func _process(delta: float) -> void:
	var room_time := get_node_or_null(room_time_path) as RoomTime
	if room_time != _watched and room_time != null:
		_watched = room_time
		room_time.acted.connect(_on_acted)
		room_time.was_reset.connect(_on_reset)
	var now := _state()
	var blinking := false
	for row in ROWS:
		if float(_blink[row]) > 0.0:
			_blink[row] = maxf(float(_blink[row]) - delta, 0.0)
			blinking = true
	if now != _seen or blinking:
		_seen = now
		queue_redraw()
		_wheel.queue_redraw()


## Everything the drawing depends on, to redraw only on a change.
func _state() -> Array:
	var plant := _plant()
	if plant == null:
		return []
	var out: Array = [all_set(), int(plant.call("divisions"))]
	var rows := _rows()
	for row in ROWS:
		out.append(rows.get(row))
	return out


func on_world_tick(tick: int, _recorded: bool) -> void:
	var rows := _rows()
	for row in ROWS:
		if bool(rows.get(row, [false])[0]):
			_last_on[row] = maxi(int(_last_on[row]), tick)
	var plant := _plant()
	if plant != null and bool(plant.call("pump_runs")):
		_turn = float(tick) * 0.08
		_wheel.queue_redraw()


## She (or a live source) changed the room at world tick `tick`: in the past
## that erased what came after it. What worked after it and not now blinks.
func _on_acted(tick: int) -> void:
	for row in ROWS:
		if int(_last_on[row]) > tick:
			if not works(row):
				_blink[row] = _blink_seconds
			_last_on[row] = tick if works(row) else -1


func _on_reset() -> void:
	for row in ROWS:
		_last_on[row] = -1
		_blink[row] = 0.0


func _draw() -> void:
	var done := not _seen.is_empty() and bool(_seen[0])
	var rim := ON if done else EDGE
	draw_rect(Rect2(Vector2.ZERO, size), Color(FRAME, _alpha))
	draw_rect(Rect2(Vector2.ZERO, size), Color(rim, _alpha), false, 4.0)
	if _seen.is_empty():
		return
	var pad := 12.0
	var row_h := (size.y - pad * 2.0) / float(ROWS.size())
	var font := ThemeDB.fallback_font
	var font_px := int(clampf(row_h * 0.48, 14.0, 30.0))
	for i in ROWS.size():
		var row := ROWS[i]
		var top := pad + float(i) * row_h
		var mid := top + row_h / 2.0
		var colour := PartnerLook.colour(str(ROW_ROLE[row]))
		var on := works(row)
		var blink := float(_blink[row])
		if blink > 0.0 and fmod(blink, 0.5) > 0.25:
			draw_rect(Rect2(Vector2(pad * 0.5, top + 2.0), Vector2(size.x - pad, row_h - 4.0)), Color(WANT, 0.55 * _alpha))
		if i > 0:
			draw_line(Vector2(pad, top), Vector2(size.x - pad, top), Color(EDGE, _alpha * 0.6), 1.0)
		# The icon in its colour, the word, the lamp.
		var shade := Color(colour, _alpha if on else _alpha * 0.55)
		if row != "pump":
			PartnerLook.draw_icon(self, str(ROW_ICON[row]), Vector2(pad + 20.0, mid), row_h * 0.62, shade)
		var word := str(_words.get(row, row.to_upper()))
		draw_string(font, Vector2(pad + 44.0, mid + float(font_px) * 0.36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color(colour if on else TEXT_DIM, _alpha))
		var lamp := Vector2(size.x * 0.52, mid)
		draw_circle(lamp, row_h * 0.17 + 2.0, Color(PartnerLook.DARK, _alpha))
		draw_circle(lamp, row_h * 0.17, Color(ON if on else OFF, _alpha))
		# The crane's cells, or what the row lacks.
		var right := Vector2(size.x * 0.6, mid)
		if row == "crane":
			var cell := Vector2(row_h * 0.36, row_h * 0.42)
			PartnerLook.draw_cells(self, right + Vector2(0.0, -cell.y / 2.0), int(_seen[1]), 3, cell, _alpha)
			var want := needs(row)
			if not want.is_empty():
				_draw_need(want, Vector2(size.x - pad - row_h * 0.4, mid), row_h)
		else:
			var want := needs(row)
			if not want.is_empty():
				_draw_need(want, right + Vector2(row_h * 0.9, 0.0), row_h)
	if done:
		var tick := Vector2(size.x - pad - 22.0, pad + 20.0)
		draw_polyline(PackedVector2Array([tick + Vector2(-12, 0), tick + Vector2(-3, 10), tick + Vector2(14, -10)]), Color(ON, _alpha), 6.0)


## The pump's icon in its row, its wheel turned by the world clock.
func _draw_wheel() -> void:
	if _seen.is_empty():
		return
	var pad := 12.0
	var row_h := (size.y - pad * 2.0) / float(ROWS.size())
	var on := works("pump")
	var shade := Color(PartnerLook.colour("pump"), _alpha if on else _alpha * 0.55)
	PartnerLook.draw_icon(_wheel, "pump", Vector2(pad + 20.0, pad + row_h / 2.0), row_h * 0.62, shade, _turn)


## What a row lacks: a red arrow pointing at the element's badge.
func _draw_need(want: Array, at: Vector2, row_h: float) -> void:
	var icon := str(want[0])
	var colour := PartnerLook.colour(str(want[1]))
	var r := row_h * 0.3
	draw_line(at + Vector2(-r - 30.0, 0.0), at + Vector2(-r - 8.0, 0.0), Color(WANT, _alpha), 3.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-r - 4.0, 0.0), at + Vector2(-r - 12.0, -6.0), at + Vector2(-r - 12.0, 6.0)]), Color(WANT, _alpha))
	PartnerLook.draw_badge(self, icon, at, r, Color(colour, _alpha))
