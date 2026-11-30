class_name RopeSlab
extends Node2D
## A heavy steel gate across the way to the exit door, tied down by a rope
## (level 05, D238). A counterweight under the roof pulls it up; its rope
## (`rope_id`, a `FireRope`) holds it down on the floor. Once the rope has
## burnt through, the gate flies up into the roof by `rise_px` in
## `fall_seconds` (world seconds, objects.json `rope_slab` or the level's
## settings) and the way to the exit door is free. Under Shift the frames
## bring it down again and the rope grows whole. It is solid while it stands
## in the way, so she bumps into it; the world waits rather than bring it down
## onto her (`blocks_player_at`).
##
## A gate may stand flat on the back wall over the exit door instead (level 05
## В1, `solid` off): then it has no body and the door follows it
## (`ExitDoor.follow_path`, `door_fraction`): the door opens as it flies up.
##
## The node is the room's origin; `gate_rect` is the gate standing on the
## floor, in the parent's pixels.
##
## State recorded: { "fall": int } — -1 while the rope holds, else the ticks
## since it broke, up to the rise's length.
##
## Temporal object contract: docs/architecture.md, section 4.1.

signal opened

const STEEL := Color("#3d4046")
const EDGE := Color("#777a80")
const RIVET := Color("#24262a")
## Hazard stripes on its foot: signal yellow and black (D65).
const STRIPE_A := Color("#d9a400")
const STRIPE_B := Color("#1b1b1d")
const WEIGHT := Color("#2b2d31")

@export var object_id := "slab"
@export var rope_id := "rope"
## The gate standing on the floor, parent px.
@export var gate_rect := Rect2()
## False: a shutter on the back wall over the exit door, no body (level 05 В1).
@export var solid := true
## How far it flies up once free, px.
@export var rise_px := 192.0

var fall := -1
var _fall_ticks := 30
var _was_open := false
var _rope: FireRope
var _body: StaticBody2D
var _shape: CollisionShape2D


func _init() -> void:
	var data: Dictionary = Content.objects().get("rope_slab", {})
	_fall_ticks = maxi(int(round(float(data.get("fall_seconds", 0.6)) * Content.world_ticks_per_second(Content.time()))), 1)


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("world_clock")
	_was_open = is_open()
	if not solid:
		_changed()
		return
	_body = StaticBody2D.new()
	_shape = CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = gate_rect.size
	_shape.shape = box
	_body.add_child(_shape)
	add_child(_body)
	_was_open = is_open()
	_changed()


func apply_settings(settings: Dictionary) -> void:
	if settings.has("fall_seconds"):
		_fall_ticks = maxi(int(round(float(settings["fall_seconds"]) * Content.world_ticks_per_second(Content.time()))), 1)


func capture_state() -> Dictionary:
	return {"fall": fall}


func restore_state(state: Dictionary) -> void:
	fall = int(state["fall"])
	_changed()


func simulate_tick(_tick: int) -> void:
	if fall < 0:
		var rope := _held_by()
		if rope != null and rope.is_broken():
			fall = 0
	else:
		fall = mini(fall + 1, _fall_ticks)
	_changed()


func on_time_direction_changed(_direction: int) -> void:
	pass


func on_world_tick(_tick: int, _recorded: bool) -> void:
	queue_redraw()


## The gate coming down onto her would crush her: the world waits.
func blocks_player_at(state: Dictionary, player_rect: Rect2) -> bool:
	if not solid or not player_rect.has_area():
		return false
	return rect_at(int(state["fall"])).grow(-2.0).intersects(player_rect)


## 0 on the floor, 1 up under the roof.
func risen_at(at: int) -> float:
	if at < 0:
		return 0.0
	var f := clampf(float(at) / float(_fall_ticks), 0.0, 1.0)
	return 1.0 - (1.0 - f) * (1.0 - f)


func risen() -> float:
	return risen_at(fall)


## The gate's rect at `at` ticks after the rope broke, parent px.
func rect_at(at: int) -> Rect2:
	return Rect2(gate_rect.position - Vector2(0.0, rise_px * risen_at(at)), gate_rect.size)


func is_open() -> bool:
	return fall >= _fall_ticks


## How far the exit door behind the shutter has opened, 0 … 1: it follows the
## shutter up (`ExitDoor.follow_path`).
func door_fraction() -> float:
	return risen()


func _changed() -> void:
	var open := is_open()
	if open and not _was_open:
		opened.emit()
	_was_open = open
	if _body != null:
		_body.position = rect_at(fall).get_center()
	queue_redraw()


func _held_by() -> FireRope:
	if _rope != null and is_instance_valid(_rope):
		return _rope
	if not is_inside_tree():
		return null
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("torch_lightable"):
		if node is FireRope and room.is_ancestor_of(node) and (node as FireRope).object_id == rope_id:
			_rope = node
			break
	return _rope


func _draw() -> void:
	if not gate_rect.has_area():
		return
	var r := rect_at(fall)
	# The guides it runs in, from the floor up to the roof.
	var top := gate_rect.position.y - rise_px - 24.0
	for x: float in [gate_rect.position.x - 5.0, gate_rect.end.x + 1.0]:
		draw_rect(Rect2(Vector2(x, top), Vector2(4.0, gate_rect.end.y - top)), RIVET)
	# The counterweight's cable from the gate's top over the roof pulley.
	var pulley := Vector2(gate_rect.get_center().x, top)
	draw_line(Vector2(r.get_center().x, r.position.y), pulley, WEIGHT, 3.0)
	draw_circle(pulley, 9.0, WEIGHT)
	draw_rect(r, STEEL)
	draw_rect(r, EDGE, false, 2.0)
	var y := r.position.y + 14.0
	while y < r.end.y - 22.0:
		draw_line(Vector2(r.position.x + 4.0, y), Vector2(r.end.x - 4.0, y), RIVET, 2.0)
		y += 28.0
	# Hazard stripes on its foot.
	var foot := Rect2(Vector2(r.position.x, r.end.y - 16.0), Vector2(r.size.x, 16.0))
	draw_rect(foot, STRIPE_B)
	var x0 := foot.position.x
	var k := 0
	while x0 < foot.end.x:
		var w := minf(10.0, foot.end.x - x0)
		if k % 2 == 0:
			draw_rect(Rect2(Vector2(x0, foot.position.y), Vector2(w, foot.size.y)), STRIPE_A)
		x0 += 10.0
		k += 1
