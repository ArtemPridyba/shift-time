class_name ShopBoard
extends Node2D
## The shop's board of level 10 v3 «Пуск» (card docs/levels/05_new.md): one
## on each floor, on the wall. Four tiles without a word (D244, «ни слова на
## экране»): the pump, the crane with the divisions of tank C, the light, the
## door. Each tile has its lamp, lit while that part works; next to a part
## that does not work it shows what it lacks: the bolt of current, or the
## empty divisions of C. An emergency battery keeps the board itself faintly
## lit in the dark (unshaded), so it reads from across the room.
##
## Only the look: it reads the plant (`plant_path`) every frame and records
## nothing. The pump's wheel turns by world time, so under Shift it turns back.

const FRAME := Color("#1b1d21")
const EDGE := Color("#4a4e55")
const ICON := Color("#b9b4a6")
const ON := Color("#8fd16a")
const OFF := Color("#3a2a26")
const WANT := Color("#d9463b")
const CELL_FULL := Color("#7fb3d9")
const CELL_EMPTY := Color("#2a3540")

## The plant it reads, a sibling.
@export var plant_path := NodePath("../Plant")
## The board, in its own pixels from its top left corner.
@export var size := Vector2(288, 128)

var _alpha := 0.9
var _seen: Array = []
var _turn := 0.0


func _ready() -> void:
	add_to_group("world_clock")
	_alpha = float((Content.objects().get("partner_look", {}) as Dictionary).get("board_alpha", 0.9))
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded


## What the board shows now: [pump runs, divisions of C, light, door powered,
## current at all]. Empty without a plant.
func shown() -> Array:
	var plant := get_node_or_null(plant_path)
	if plant == null:
		return []
	return [bool(plant.call("pump_runs")), int(plant.call("divisions")), bool(plant.call("has_power")),
		bool(plant.call("door_powered")), bool(plant.call("has_power"))]


func _process(_delta: float) -> void:
	var now := shown()
	if now != _seen:
		_seen = now
		queue_redraw()


func on_world_tick(tick: int, _recorded: bool) -> void:
	if not _seen.is_empty() and bool(_seen[0]):
		_turn = float(tick) * 0.08
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(FRAME, _alpha))
	draw_rect(Rect2(Vector2.ZERO, size), Color(EDGE, _alpha), false, 3.0)
	if _seen.is_empty():
		return
	var tile := Vector2(size.x / 2.0, size.y / 2.0)
	var pump_on := bool(_seen[0])
	var power := bool(_seen[4])
	_tile(Vector2.ZERO, tile, pump_on, not pump_on)
	_draw_pump(Vector2.ZERO, tile, pump_on)
	var c := int(_seen[1])
	_tile(Vector2(tile.x, 0.0), tile, c > 0, false)
	_draw_crane(Vector2(tile.x, 0.0), tile, c)
	_tile(Vector2(0.0, tile.y), tile, bool(_seen[2]), not power)
	_draw_bulb(Vector2(0.0, tile.y), tile, bool(_seen[2]))
	_tile(tile, tile, bool(_seen[3]), not bool(_seen[3]))
	_draw_door(tile, tile, bool(_seen[3]))


## A tile's lamp at its right, and the bolt of current it lacks.
func _tile(at: Vector2, tile: Vector2, works: bool, wants_current: bool) -> void:
	var lamp := at + Vector2(tile.x - 16.0, 16.0)
	draw_circle(lamp, 7.0, Color(ON if works else OFF, _alpha))
	if wants_current:
		var b := at + Vector2(tile.x - 22.0, tile.y - 36.0)
		var bolt := PackedVector2Array([b + Vector2(8, 0), b + Vector2(2, 13), b + Vector2(8, 13), b + Vector2(4, 26), b + Vector2(14, 10), b + Vector2(8, 10), b + Vector2(12, 0)])
		draw_colored_polygon(bolt, Color(WANT, _alpha))


func _draw_pump(at: Vector2, tile: Vector2, on: bool) -> void:
	var centre := at + Vector2(tile.x * 0.36, tile.y * 0.5)
	var colour := Color(ICON if on else ICON.darkened(0.55), _alpha)
	draw_arc(centre, 18.0, 0.0, TAU, 24, colour, 3.0)
	for i in 4:
		var a := _turn + float(i) * TAU / 4.0
		draw_line(centre, centre + Vector2.from_angle(a) * 15.0, colour, 3.0)


func _draw_crane(at: Vector2, tile: Vector2, divisions: int) -> void:
	var colour := Color(ICON, _alpha)
	var hook := at + Vector2(22.0, 10.0)
	draw_line(hook, hook + Vector2(0, 22), colour, 3.0)
	draw_arc(hook + Vector2(-5, 26), 6.0, 0.0, PI, 8, colour, 3.0)
	for i in 3:
		var cell := Rect2(at + Vector2(40.0 + float(i) * 22.0, tile.y - 30.0), Vector2(16, 18))
		draw_rect(cell, Color(CELL_FULL if i < divisions else CELL_EMPTY, _alpha))
		draw_rect(cell, Color(EDGE, _alpha), false, 2.0)


func _draw_bulb(at: Vector2, tile: Vector2, on: bool) -> void:
	var centre := at + Vector2(tile.x * 0.36, tile.y * 0.44)
	draw_circle(centre, 12.0, Color(Color("#ffd98a") if on else ICON.darkened(0.55), _alpha))
	draw_rect(Rect2(centre + Vector2(-6, 11), Vector2(12, 8)), Color(ICON.darkened(0.3), _alpha))


func _draw_door(at: Vector2, tile: Vector2, open: bool) -> void:
	var frame := Rect2(at + Vector2(tile.x * 0.36 - 14.0, 10.0), Vector2(28, tile.y - 18.0))
	draw_rect(frame, Color(ICON, _alpha), false, 3.0)
	var leaf := frame.grow(-4.0)
	if open:
		leaf.size.x *= 0.25
	draw_rect(leaf, Color(ICON.darkened(0.4), _alpha))
