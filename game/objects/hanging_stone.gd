class_name HangingStone
extends Node2D
## Stone K on rope R (level 10 «Partner» v3, card docs/levels/05_new.md,
## D244): it hangs over the standpipe's joint and plate D1 until its rope
## (`FireRope`) has burnt through, then it falls in `fall_seconds`. It lands
## in what lies under it then (group `stone_catcher`: `catch_rect()` in room
## px and `stone_point()` where it rests, a cart on D1) or on the joint, and
## the standpipe breaks (`Plant` reads `on_joint`). Where it lands is decided
## at the head the tick the fall begins, so the history holds it; under
## Shift the stone flies back up onto the rope.
##
## The stone is only a weight: it never hurts her and nothing stands on it.
##
## The node is the stone's middle while it hangs; `land_y` is its middle on
## the joint.
##
## State recorded: { "drop": int — 0 hanging, then ticks of the fall up to
## `fall_ticks`; "caught": String — the catcher's object_id, empty on the
## joint }.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const STONE := Color("#6f6a62")
const STONE_EDGE := Color("#3a3732")

@export var object_id := "K"
@export var rope_id := "R"
@export var size := Vector2(72, 60)
## The stone's middle when it lies on the joint, room px (y).
@export var land_y := 0.0

var drop := 0
var caught := ""
var fall_ticks := 24
var _rest := Vector2.ZERO


func _init() -> void:
	var data: Dictionary = Content.objects().get("stone", {})
	fall_ticks = maxi(int(round(float(data.get("fall_seconds", 0.5)) * Content.world_ticks_per_second(Content.time()))), 1)


func _ready() -> void:
	_rest = position
	add_to_group("temporal")


func capture_state() -> Dictionary:
	return {"drop": drop, "caught": caught}


func restore_state(state: Dictionary) -> void:
	drop = int(state["drop"])
	caught = str(state["caught"])
	_place()


func simulate_tick(_tick: int) -> void:
	if drop == 0:
		var rope := _find(rope_id)
		if rope != null and rope.has_method("is_broken") and bool(rope.call("is_broken")):
			var catcher := _catcher()
			caught = str(catcher.get("object_id")) if catcher != null else ""
			drop = 1
	elif drop < fall_ticks:
		drop += 1
	_place()


func on_time_direction_changed(_direction: int) -> void:
	pass


func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


func is_hanging() -> bool:
	return drop == 0


func has_landed() -> bool:
	return drop >= fall_ticks


## It lies on the standpipe's joint.
func on_joint() -> bool:
	return has_landed() and caught == ""


## It lies in the catcher `id` (a cart): that catcher is heavy.
func in_catcher(id: String) -> bool:
	return has_landed() and caught == id


## Its catcher moved (a cart on the hook or the pan): lie in it there.
func follow() -> void:
	if has_landed() and caught != "":
		_place()


## Where the stone's middle is now, room px.
func at() -> Vector2:
	return position


func _place() -> void:
	if _rest == Vector2.ZERO and not is_inside_tree():
		return
	var start := _rest if _rest != Vector2.ZERO else position
	var target := Vector2(start.x, land_y)
	if caught != "":
		var catcher := _find(caught)
		if catcher != null and catcher.has_method("stone_point"):
			target = catcher.call("stone_point")
	if drop == 0:
		position = start
	else:
		var f := float(drop) / float(fall_ticks)
		position = start.lerp(target, f * f)
	queue_redraw()


func _catcher() -> Node:
	var below := Rect2(position.x - size.x / 2.0, position.y, size.x, maxf(land_y - position.y, 0.0) + size.y)
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("stone_catcher"):
		if room.is_ancestor_of(node) and node.has_method("catch_rect") and below.intersects(node.call("catch_rect") as Rect2):
			return node
	return null


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
	return null


func _draw() -> void:
	var points := PackedVector2Array([
		Vector2(-0.5, -0.3) * size, Vector2(-0.2, -0.5) * size, Vector2(0.3, -0.45) * size,
		Vector2(0.5, -0.1) * size, Vector2(0.4, 0.45) * size, Vector2(-0.35, 0.5) * size])
	draw_colored_polygon(points, STONE)
	points.append(points[0])
	draw_polyline(points, STONE_EDGE, 3.0)
	if is_hanging():
		# The rope's knot round it.
		draw_line(Vector2(0, -size.y * 0.5), Vector2(0, -size.y * 0.5 - 6.0), Color("#d8c08f"), 4.0)
