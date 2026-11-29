class_name ValveWheel
extends CharacterBody2D
## The one removable handwheel of level 11 «Wheel» (card docs/levels/09_rise.md,
## D237): a signal-yellow wheel that fits the bare stems of the valves
## (`Lever.needs_wheel`). E picks it up; E by a stem without the wheel puts it
## on, and putting it on turns that valve on (a player's change of the valve:
## an interference left of the head, ordinary recording at it); E elsewhere
## puts it down. Taking it off leaves the valve as it is.
##
## Time never takes it out of her hands (D13.11, «what the player holds stays
## with the player»): she can carry it from the future into the past. Taking
## it, putting it on or down is no interference for the wheel itself: its own
## frames, past and future, are rewritten to the new state (`rewrite_all`), so
## under Shift it never jumps. In the hands and on a stem it ignores the frames.
##
## Its body is recorded like everything but the player: lying, it falls at the
## head and follows its recorded past under Shift.
##
## State recorded: { "position", "vel", "held", "stem", "firm" }.
## Numbers: `pipe_plug` of `data/objects.json` (the same handwheel).
## Temporal object contract: docs/architecture.md, section 4.1.

const YELLOW := Color("#d9a520")
const YELLOW_DARK := Color("#8a6612")
const IRON := Color("#3a3a40")
const WHEEL_R := 20.0
## Where the wheel sits in the hands, from the heroine's feet (facing right).
const HAND := Vector2(22, -42)

@export var object_id := "wheel"
## The stems it fits, by `object_id` of their levers in the room.
@export var stem_ids := PackedStringArray()
## The stem it sits on from the start; empty: it lies where the level puts it.
@export var start_stem := ""

## In the heroine's hands. Live while held: the frames never take it away.
var held := false
## The stem it sits on; empty when it lies or is held.
var stem := ""
## Put on or held by the heroine: the frames no longer take it away.
var firm := false
## Pixels per second while it falls.
var vel := Vector2.ZERO

var _radius := 80.0
var _insert := 130.0
var _gravity := 2200.0
var _max_fall := 1200.0
var _friction := 1600.0
var _follow := 24.0
var _per_second := 60.0
## False until the room's first physics tick: the prelude runs before the
## tiles have their collision, so a lying wheel would fall through the floor.
var _physics_ready := false


func _init() -> void:
	# After the player (0): the wheel follows the hands where the player moved.
	process_physics_priority = 10
	var data: Dictionary = Content.objects().get("pipe_plug", {})
	_radius = float(data.get("interact_radius_px", _radius))
	_insert = float(data.get("insert_radius_px", _insert))
	_gravity = float(data.get("gravity", _gravity))
	_max_fall = float(data.get("max_fall_speed", _max_fall))
	_friction = float(data.get("friction_px", _friction))
	_follow = float(data.get("follow_px", _follow))
	_per_second = float(Content.time().get("physics_ticks_per_second", 60))


func _ready() -> void:
	stem = start_stem
	add_to_group("temporal")
	add_to_group("carried")
	if stem != "":
		position = seat_position(stem)


func capture_state() -> Dictionary:
	return {"position": position, "vel": vel, "held": held, "stem": stem, "firm": firm}


## In the hands or on a stem by her hand the frames are ignored, unless this
## is the heroine's own act (`act` in the state, from `get_interaction_change`).
func restore_state(state: Dictionary) -> void:
	if (held or firm) and not bool(state.get("act", false)):
		return
	held = bool(state["held"])
	stem = str(state["stem"])
	firm = bool(state["firm"])
	position = state["position"]
	vel = state["vel"]
	queue_redraw()


## Falls when loose; in the hands or on a stem nothing. The fall needs the
## physics space, so it waits for a real physics tick.
func simulate_tick(_tick: int) -> void:
	if held or stem != "" or not _physics_ready or not is_inside_tree() or not Engine.is_in_physics_frame():
		return
	vel.y = minf(vel.y + _gravity / _per_second, _max_fall)
	velocity = vel
	move_and_slide()
	if is_on_floor():
		vel.y = 0.0
		vel.x = move_toward(vel.x, 0.0, _friction / _per_second)
	if is_on_wall():
		vel.x = 0.0
	velocity = Vector2.ZERO


func on_time_direction_changed(_direction: int) -> void:
	pass


## Not solid for the heroine: it never crushes.
func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## Lying or on a stem: a pick-up point. In the hands: by a free stem, putting
## it on; elsewhere, the drop, which counts only when nothing else is in reach.
func interaction_candidate() -> Dictionary:
	if not held:
		return {"id": object_id, "position": global_position, "radius": _radius}
	var near := nearest_stem()
	if near != null:
		return {"id": object_id, "position": near.global_position, "radius": _insert}
	return {"id": object_id, "position": global_position, "radius": 1.0e9, "fallback": true}


func get_interaction_change(objects: Array) -> Array:
	if not held:
		return [{"id": object_id, "rewrite_all": true,
			"state": {"held": true, "stem": "", "firm": true, "vel": Vector2.ZERO, "act": true}}]
	var near := nearest_stem()
	if near != null:
		var changes: Array = [{"id": object_id, "rewrite_all": true, "state": {"held": false, "stem": near.object_id,
			"firm": true, "position": seat_position(near.object_id), "vel": Vector2.ZERO, "act": true}}]
		if not near.on:
			var targets := InteractionSystem.target_list(near.target_id, near.target_ids)
			changes.append({"id": near.object_id, "state": {"on": true}})
			changes.append_array(InteractionSystem.power_changes(targets, objects, true, near.power_key))
		return changes
	# Put down at her feet, so it does not fall: its rewritten frames are where it lies.
	var player := _player()
	var at := Vector2(position.x, player.position.y) if player != null else position
	return [{"id": object_id, "rewrite_all": true,
		"state": {"held": false, "stem": "", "firm": false, "position": at, "vel": Vector2.ZERO, "act": true}}]


## The stem in reach of the heroine that has no wheel on it; null when none.
func nearest_stem() -> Lever:
	var player := _player()
	if player == null:
		return null
	var best: Lever = null
	var best_dist := _insert
	for id in stem_ids:
		var lever := _lever(id)
		if lever == null:
			continue
		var dist := player.global_position.distance_to(lever.global_position)
		if dist <= best_dist:
			best = lever
			best_dist = dist
	return best


## Where the wheel sits on a stem, in the parent's coordinates: its rim's
## foot, so the wheel's centre is on the stem's hub.
func seat_position(id: String) -> Vector2:
	var lever := _lever(id)
	var parent := get_parent() as Node2D
	if lever == null or parent == null:
		return position
	return parent.to_local(lever.hub_global() + Vector2(0.0, WHEEL_R))


## The room's reset: out of the hands, so the first frame can put it back.
func forget_hands() -> void:
	held = false
	firm = false


func _physics_process(_delta: float) -> void:
	_physics_ready = true
	if held:
		var player := _player()
		if player != null:
			var facing := -1.0 if float(player.call("facing")) < 0.0 else 1.0
			var target: Vector2 = player.position + Vector2(HAND.x * facing, HAND.y)
			position = position.move_toward(target, _follow)
	elif stem != "":
		position = seat_position(stem)
	queue_redraw()


func _lever(id: String) -> Lever:
	var room := get_parent()
	if room == null:
		return null
	for child in room.get_children():
		if child is Lever and (child as Lever).object_id == id:
			return child as Lever
	return null


func _player() -> Node2D:
	var parent := get_parent()
	if parent == null:
		return null
	for node in get_tree().get_nodes_in_group("player"):
		if node.get_parent() == parent:
			return node as Node2D
	return null


func _draw() -> void:
	# A signal-yellow handwheel with four spokes (D65), resting on its rim.
	var c := Vector2(0.0, -WHEEL_R)
	draw_arc(c, WHEEL_R - 2.0, 0.0, TAU, 28, YELLOW_DARK, 6.0, true)
	draw_arc(c, WHEEL_R - 2.5, PI * 1.1, PI * 1.9, 12, YELLOW.lightened(0.25), 2.0, true)
	draw_arc(c, WHEEL_R - 2.0, PI * 0.1, PI * 0.9, 12, YELLOW, 4.0, true)
	var turn := 0.0
	if stem != "":
		var lever := _lever(stem)
		turn = PI * 0.25 if lever != null and lever.on else 0.0
	for k in 4:
		var a := turn + PI * 0.5 * k
		draw_line(c, c + Vector2(cos(a), sin(a)) * (WHEEL_R - 3.0), YELLOW, 3.0, true)
	draw_circle(c, 5.0, IRON)
	for a in [0.4, 2.3, 4.1]:
		draw_circle(c + Vector2(cos(a), sin(a)) * (WHEEL_R - 2.0), 1.6, YELLOW_DARK)
