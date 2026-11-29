class_name RopeSlab
extends Node2D
## A heavy slab over a door, hung on a rope (level 05, D234). While its rope
## (`rope_id`, a `FireRope`) holds, the slab shuts the doorway; once the rope
## has burnt through, the slab drops down its slot into the floor in
## `fall_seconds` (world seconds, objects.json `rope_slab` or the level's
## settings) and the door is open. Under Shift the frames lift it again and
## the rope grows whole. It has no body: it locks the level's exit zone
## (`exit_path`) like a door, `is_open` and `opened`.
##
## State recorded: { "fall": int } — -1 while the rope holds, else the ticks
## since it broke, up to the fall's length.
##
## Temporal object contract: docs/architecture.md, section 4.1.

signal opened

const SLAB_COLOR := Color("#3b3d42")
const EDGE_COLOR := Color("#6a6c70")
const RIVET_COLOR := Color("#24262a")

@export var object_id := "slab"
@export var rope_id := "rope"
## The doorway, parent px: the slab covers it while it hangs.
@export var door_rect := Rect2()
## The exit zone the slab locks.
@export var exit_path := NodePath()

var fall := -1
var _fall_ticks := 30
var _was_open := false
var _rope: FireRope


func _init() -> void:
	var data: Dictionary = Content.objects().get("rope_slab", {})
	_fall_ticks = maxi(int(round(float(data.get("fall_seconds", 0.6)) * Content.world_ticks_per_second(Content.time()))), 1)


func _ready() -> void:
	add_to_group("temporal")
	var zone := get_node_or_null(exit_path) as ExitZone if not exit_path.is_empty() else null
	if zone != null:
		zone.lock_until(self)
	_was_open = is_open()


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


func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## 0 hanging, 1 down in its slot.
func dropped() -> float:
	if fall < 0:
		return 0.0
	var f := clampf(float(fall) / float(_fall_ticks), 0.0, 1.0)
	return f * f


func is_open() -> bool:
	return fall >= _fall_ticks


func _changed() -> void:
	var open := is_open()
	if open and not _was_open:
		opened.emit()
	_was_open = open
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
	if not door_rect.has_area():
		return
	# The slab slides down behind the floor: only the part above the sill shows.
	var top := door_rect.position.y + door_rect.size.y * dropped()
	var shown := door_rect.end.y - top
	if shown <= 0.5:
		return
	var slab := Rect2(Vector2(door_rect.position.x - 6.0, top), Vector2(door_rect.size.x + 12.0, shown))
	draw_rect(slab, SLAB_COLOR)
	draw_rect(slab, EDGE_COLOR, false, 2.0)
	for k in 3:
		var y := top + 10.0 + k * 40.0
		if y < door_rect.end.y - 6.0:
			draw_circle(Vector2(slab.position.x + 8.0, y), 2.5, RIVET_COLOR)
			draw_circle(Vector2(slab.end.x - 8.0, y), 2.5, RIVET_COLOR)
