class_name PumpGear
extends CharacterBody2D
## The loose gear of the lift pump of level 11 «Gear» (card
## docs/levels/later/09_gear.md, D252): a signal-yellow gear that sits in the
## socket of its pump (`WaterPump.gear_id`). Loose, the pressure knocks it out
## once the pump's receiver holds `knock_level`: it flies along a recorded arc
## (`path`, `flight_seconds`) into the niche at the bottom of tank R, and the
## pump, without it, lets the water run back. Under Shift it flies back into
## the socket like everything recorded.
##
## Lying, E picks it up; in the hands time never takes it (what the player
## holds stays with the player), so she can carry it from the bottom of the
## drained tank into the past. E by the socket puts it in firmly: a player's
## change of the gear (an interference left of the head), and the pressure no
## longer knocks it out. E elsewhere puts it down. Seated or flying it is no
## interaction point: a running pump's gear is not taken by hand.
##
## Picking it up or putting it down is no interference: its own frames, past
## and future, are rewritten (`rewrite_all`), as for the handwheel of level
## 02 (`PipePlug`). In the hands and firmly in the socket it ignores the
## frames.
##
## State recorded: { "position", "vel", "held", "seated", "firm", "flight" }.
## Numbers: `pipe_plug` of `data/objects.json` (pick-up and fall), and
## `knock_level`, `flight_seconds` from the level's `objects` entry.
## Temporal object contract: docs/architecture.md, section 4.1.

const YELLOW := Color("#d9a520")
const YELLOW_DARK := Color("#8a6612")
const IRON := Color("#3a3a40")
const RADIUS := 18.0
const TEETH := 10
## Where the gear sits in the hands, from the heroine's feet (facing right).
const HAND := Vector2(22, -42)

@export var object_id := "gear"
## The pump whose socket it fits, by `object_id`.
@export var pump_id := ""
## The socket in the room's coordinates (the gear's foot when seated).
@export var socket := Vector2.ZERO
## The arc of the knock-out in room px, from the socket to where it lies.
@export var path := PackedVector2Array()

## In the heroine's hands. Live while held: the frames never take it away.
var held := false
## In the socket of the pump.
var seated := true
## Put in by the heroine: the pressure no longer knocks it out.
var firm := false
## Ticks of the flight after the knock-out; -1 when it does not fly.
var flight := -1
## Pixels per second while it falls (dropped by the heroine).
var vel := Vector2.ZERO

var knock_level := 4000
var _flight_ticks := 60
var _radius := 80.0
var _insert := 130.0
var _gravity := 2200.0
var _max_fall := 1200.0
var _friction := 1600.0
var _follow := 24.0
var _per_second := 60.0
## False until the room's first physics tick: the prelude runs before the
## tiles have their collision, so a lying gear would fall through the floor.
var _physics_ready := false


func _init() -> void:
	# After the player (0): the gear follows the hands where the player moved.
	process_physics_priority = 10
	var data: Dictionary = Content.objects().get("pipe_plug", {})
	_radius = float(data.get("interact_radius_px", _radius))
	_insert = float(data.get("insert_radius_px", _insert))
	_gravity = float(data.get("gravity", _gravity))
	_max_fall = float(data.get("max_fall_speed", _max_fall))
	_friction = float(data.get("friction_px", _friction))
	_follow = float(data.get("follow_px", _follow))
	_per_second = float(Content.time().get("physics_ticks_per_second", 60))
	_flight_ticks = maxi(int(round(1.0 * Content.world_ticks_per_second(Content.time()))), 2)


## Settings from the level's entry in `data/levels.json`: `knock_level` (the
## receiver's level, 0..10000, at which the pressure knocks a loose gear out)
## and `flight_seconds` (world seconds of the arc into the tank).
func apply_settings(settings: Dictionary) -> void:
	if settings.has("knock_level"):
		knock_level = int(settings["knock_level"])
	if settings.has("flight_seconds"):
		_flight_ticks = maxi(int(round(float(settings["flight_seconds"]) * Content.world_ticks_per_second(Content.time()))), 2)


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("carried")
	if seated:
		position = socket


func capture_state() -> Dictionary:
	return {"position": position, "vel": vel, "held": held, "seated": seated, "firm": firm, "flight": flight}


## In the hands or firmly in the socket the frames are ignored, unless this is
## the heroine's own act (`act` in the state, from `get_interaction_change`).
func restore_state(state: Dictionary) -> void:
	if (held or firm) and not bool(state.get("act", false)):
		return
	held = bool(state["held"])
	seated = bool(state["seated"])
	firm = bool(state["firm"])
	flight = int(state.get("flight", -1))
	position = state["position"]
	vel = state["vel"]
	queue_redraw()


func simulate_tick(_tick: int) -> void:
	if held:
		return
	if seated:
		if not firm and _receiver_level() >= knock_level:
			seated = false
			flight = 0
			position = point_at(0.0)
		return
	if flight >= 0:
		flight += 1
		position = point_at(float(flight) / float(_flight_ticks))
		if flight >= _flight_ticks:
			flight = -1
		return
	# Lying loose where she put it: it falls at the head.
	if not _physics_ready or not is_inside_tree() or not Engine.is_in_physics_frame():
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


## The point of the knock-out arc at `t` (0..1), along its polyline.
func point_at(t: float) -> Vector2:
	if path.size() == 0:
		return socket
	if path.size() == 1 or t <= 0.0:
		return path[0]
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var left := clampf(t, 0.0, 1.0) * total
	for i in path.size() - 1:
		var piece := path[i].distance_to(path[i + 1])
		if left <= piece and piece > 0.0:
			return path[i].lerp(path[i + 1], left / piece)
		left -= piece
	return path[path.size() - 1]


## True when the gear turns its pump: in the socket.
func drives() -> bool:
	return seated and not held


func on_time_direction_changed(_direction: int) -> void:
	pass


## Not solid for the heroine: it never crushes.
func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## Lying: a pick-up point. In the hands: by the socket, putting it in;
## elsewhere, the drop, which counts only when nothing else is in reach.
## Seated or flying: none.
func interaction_candidate() -> Dictionary:
	if held:
		if near_socket():
			return {"id": object_id, "position": socket, "radius": _insert}
		return {"id": object_id, "position": global_position, "radius": 1.0e9, "fallback": true}
	if seated or flight >= 0:
		return {"id": object_id, "position": global_position, "radius": -1.0}
	return {"id": object_id, "position": global_position, "radius": _radius}


func get_interaction_change(_objects: Array) -> Array:
	if not held:
		return [{"id": object_id, "rewrite_all": true,
			"state": {"held": true, "seated": false, "firm": true, "flight": -1, "vel": Vector2.ZERO, "act": true}}]
	if near_socket():
		# Put in firmly: a change of the room's history (interference).
		return [{"id": object_id, "state": {"held": false, "seated": true, "firm": true, "flight": -1,
			"position": socket, "vel": Vector2.ZERO, "act": true}}]
	# Put down at her feet, so it does not fall: its rewritten frames are where it lies.
	var player := _player()
	var at := Vector2(position.x, player.position.y) if player != null else position
	return [{"id": object_id, "rewrite_all": true,
		"state": {"held": false, "seated": false, "firm": false, "flight": -1, "position": at, "vel": Vector2.ZERO, "act": true}}]


## True when the heroine holding the gear stands close enough to the socket.
func near_socket() -> bool:
	var player := _player()
	return player != null and player.global_position.distance_to(socket) <= _insert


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
	elif seated:
		position = socket
	queue_redraw()


func _receiver_level() -> int:
	var pump := _find(pump_id)
	if pump == null:
		return 0
	var receiver := _find(str(pump.get("target_id"))) as Water
	return receiver.level if receiver != null else 0


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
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
	# A signal-yellow gear (D65) resting on its teeth; it turns as it flies.
	var c := Vector2(0.0, -RADIUS)
	var turn := float(maxi(flight, 0)) * 0.35
	var outer := PackedVector2Array()
	for k in TEETH * 2:
		var a := turn + TAU * float(k) / float(TEETH * 2)
		var r := RADIUS if k % 2 == 0 else RADIUS - 5.0
		outer.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(outer, YELLOW)
	draw_polyline(outer + PackedVector2Array([outer[0]]), YELLOW_DARK, 2.0, true)
	draw_circle(c, RADIUS - 9.0, YELLOW_DARK)
	draw_circle(c, 4.5, IRON)
