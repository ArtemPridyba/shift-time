class_name WeightPlate
extends Node2D
## A plate that holds something while a weight lies on it (level 10 «Partner»
## v3, card docs/levels/05_new.md: D1 keeps the standpipe's valve open, D2
## and D3 come later): the heroine herself or a heavy body (group
## `plate_weight`, `presses_plate(rect)`, a cart with the stone in it).
##
## `pressed` is recorded: her work on the plate stays in the history and
## replays without her (the partner, D244). At the head the plate is pressed
## while she or a heavy body stands on it. Left of the head, stepping on a
## plate the history shows empty is a touch of the past: it goes through
## `apply_change` and the room branches (the card: «стоять на плите под Shift
## нельзя: это касание прошлого»). Stepping off in the past changes nothing:
## the recorded partner still stands there.
##
## The node is the plate's bottom middle on the floor; `width` is its length.
##
## State recorded: { "pressed": bool }.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const BODY_COLOR := Color("#d9b400")
const EDGE_COLOR := Color("#5a4a10")
## The plate's height over the floor and how far it sinks under a weight, px.
const THICK_PX := 10.0
const SINK_PX := 6.0

@export var object_id := "plate"
@export var width := 160.0

var pressed := false
## She stood on the plate at the last sense; live, never recorded.
var _her := false
var _tolerance := 6.0


func _init() -> void:
	_tolerance = float(Content.objects().get("time_plate", {}).get("contact_px", 6))


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("plate")


func capture_state() -> Dictionary:
	return {"pressed": pressed}


func restore_state(state: Dictionary) -> void:
	pressed = bool(state["pressed"])
	queue_redraw()


func simulate_tick(_tick: int) -> void:
	var now := _her or _weight_on()
	if now != pressed:
		pressed = now
		queue_redraw()


func on_time_direction_changed(_direction: int) -> void:
	pass


func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## Called by RoomTime after every tick (group `plate`) with her rect.
func sense(room: Object, _direction: int, player_rect: Rect2) -> void:
	_her = stands_on(player_rect)
	if _her and not pressed:
		room.call("apply_change", object_id, {"pressed": true})


## Whether a body with this rect (room px) stands on the plate.
func stands_on(rect: Rect2) -> bool:
	if not rect.has_area():
		return false
	var feet := rect.end.y
	var top := position.y - THICK_PX
	if feet < top - _tolerance or feet > position.y + _tolerance:
		return false
	return rect.position.x < position.x + width / 2.0 and rect.end.x > position.x - width / 2.0


## The plate's top, room px.
func top_rect() -> Rect2:
	return Rect2(position.x - width / 2.0, position.y - THICK_PX, width, THICK_PX)


## Back to the room as loaded: nobody on it.
func forget_step() -> void:
	_her = false


## Whether a heavy body (not her) presses the plate now: a cart on it.
func pressed_by_weight() -> bool:
	return _weight_on()


func _weight_on() -> bool:
	if not is_inside_tree():
		return false
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("plate_weight"):
		if room.is_ancestor_of(node) and node.has_method("presses_plate") and bool(node.call("presses_plate", top_rect())):
			return true
	return false


func _draw() -> void:
	var sink := SINK_PX if pressed else 0.0
	var body := Rect2(-width / 2.0, -THICK_PX + sink, width, THICK_PX - sink)
	draw_rect(Rect2(-width / 2.0 - 4.0, -4.0, width + 8.0, 4.0), EDGE_COLOR)
	draw_rect(body, BODY_COLOR)
	draw_rect(body, EDGE_COLOR, false, 2.0)
