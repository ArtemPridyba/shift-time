class_name RailStop
extends Node2D
## A stop on the rails of the recorded carts (level 10 «Partner» v3, card
## docs/levels/05_new.md; С8 session 3). It keeps no history: it follows the
## recorded state of the part it hangs on, like a mechanism (D44), so it
## rewinds with it.
##
## - Stop U: a yellow block on the lower rails that holds a cart on plate D1;
##   lever U up in the hall drops it through its rod (`follows` "on").
## - The stop of the cradle UP: open while plate D2 is pressed (`follows`
##   "pressed").
## - Barrier B: the planks across the store's rails hold a cart until they
##   have burnt (`follows` "burnt"; the wood draws itself).
##
## A cart's middle may not pass `distance` along any of `segments` while the
## stop is closed (`holds`).
##
## The node is the stop's foot on the rails.

const STOP_COLOR := Color("#d9b400")
const STOP_EDGE := Color("#5a4a10")
const ROD_COLOR := Color("#a8861a")
const ROD_OUTLINE := Color("#1c1c20")
const HEIGHT := 30.0
const WIDTH := 14.0

const FOLLOW_ON := "on"
const FOLLOW_PRESSED := "pressed"
const FOLLOW_BURNT := "burnt"

@export var object_id := "stop"
@export var segments := PackedStringArray()
@export var distance := 0.0
## The object_id of the part it follows and how.
@export var follow_id := ""
@export_enum("on", "pressed", "burnt") var follows := "on"
## Draws a block (U), or nothing (UP's stop is the cradle's own, B is wood).
@export var drawn := true
## The rod from the lever down to the stop, in this node's px.
@export var rod := PackedVector2Array()

var _open := false
var _part: Node


func _ready() -> void:
	add_to_group("rail_stop")
	_open = is_open()


func _process(_delta: float) -> void:
	var now := is_open()
	if now != _open:
		_open = now
		queue_redraw()


## The part it follows lets carts through.
func is_open() -> bool:
	if _part == null or not is_instance_valid(_part):
		_part = _find(follow_id)
	var part := _part
	if part == null:
		return false
	match follows:
		FOLLOW_ON:
			return bool(part.get("on"))
		FOLLOW_PRESSED:
			return bool(part.get("pressed"))
		FOLLOW_BURNT:
			var burn: Variant = part.get("burn")
			return burn is WoodBurn and (burn as WoodBurn).phase == WoodBurn.Phase.BURNT
	return false


## It is closed on `segment`.
func holds(segment: String) -> bool:
	return segment in segments and not is_open()


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
	return null


func _draw() -> void:
	if not drawn:
		return
	# The rod slides down a little when the lever drops the stop.
	var drop := HEIGHT - 4.0 if _open else 0.0
	if rod.size() >= 2:
		var line := PackedVector2Array()
		for p in rod:
			line.append(p + Vector2(0.0, drop * 0.3))
		draw_polyline(line, ROD_OUTLINE, 7.0)
		draw_polyline(line, ROD_COLOR, 4.0)
	var block := Rect2(Vector2(-WIDTH / 2.0, -HEIGHT + drop), Vector2(WIDTH, HEIGHT - drop))
	if block.size.y > 0.0:
		draw_rect(block, STOP_COLOR)
		draw_rect(block, STOP_EDGE, false, 2.0)
	draw_rect(Rect2(Vector2(-WIDTH / 2.0 - 4.0, -2.0), Vector2(WIDTH + 8.0, 4.0)), STOP_EDGE)
