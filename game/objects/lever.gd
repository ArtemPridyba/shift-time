class_name Lever
extends Area2D
## A toggle interaction point. Each press flips `on`; the `powered` of every
## target (a door, a water source) follows the lever's `on` state.
##
## State recorded: { "on": bool }
##
## Looks like a lever or like a valve. A valve's wheel turns with the level of
## the water it controls (found by the group `water` on every frame), so it
## turns only while the water flows, and backward under Shift.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const BODY_COLOR := Color("#8b7355")
const ON_COLOR := Color("#d4a853")
const SIZE := Vector2(32.0, 64.0)
const METAL_COLOR := Color("#8a9096")
const WHEEL_RADIUS := 22.0

@export var object_id := "lever"
## The object_id of the object this lever controls (older scenes).
@export var target_id := ""
## Every object this lever controls, such as one valve for two tanks.
@export var target_ids := PackedStringArray()
## The lever's state when the room loads.
@export var on := false
@export_enum("Lever", "Valve") var look := 0
## A bare valve stem (level 11, D237): it turns only by the removable
## handwheel (`ValveWheel`), which turns it on when put on; the stem itself is
## no interaction point.
@export var needs_wheel := false
## The key of the targets' state this lever sets: `powered` for a door or a
## water source; the crane of level 10 has two levers, `hook` and `powered`.
@export var power_key := "powered"

## Interaction radius in pixels, read from objects.json.
var _radius := 80.0
var _wheel_angle := 0.0


func _init() -> void:
	_radius = float(Content.objects().get("lever", {}).get("interact_radius_px", 80))


func _process(_delta: float) -> void:
	if look != 1:
		return
	var angle := wheel_angle()
	if not is_equal_approx(angle, _wheel_angle):
		_wheel_angle = angle
		queue_redraw()


## The valve wheel's angle: from the level of the first water this valve
## controls; 0 when it controls none. Decoration, never recorded.
func wheel_angle() -> float:
	if not is_inside_tree():
		return 0.0
	var targets := InteractionSystem.target_list(target_id, target_ids)
	for node in get_tree().get_nodes_in_group("water"):
		var water := node as Water
		if water != null and targets.has(water.object_id):
			return water.look.valve_angle(float(water.level) / Water.LEVEL_MAX)
	# A valve that controls no water (a route of a pump, level 09) stands a
	# quarter turn round while on.
	return PI / 2.0 if on else 0.0


func _ready() -> void:
	add_to_group("temporal")


func capture_state() -> Dictionary:
	return {"on": on}


func restore_state(state: Dictionary) -> void:
	on = bool(state["on"])
	queue_redraw()


func simulate_tick(_tick: int) -> void:
	pass  # Levers do not change on their own.


func on_time_direction_changed(_direction: int) -> void:
	pass


## Levers are not solid.
func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## Returns the interaction candidate dict for InteractionSystem.
func interaction_candidate() -> Dictionary:
	if needs_wheel:
		return {"id": object_id, "position": global_position, "radius": -1.0}
	return {"id": object_id, "position": global_position, "radius": _radius}


## Called by player.gd when the player presses `interact` near this lever.
## Returns the list of state changes to apply via RoomTime.player_action.
func get_interaction_change(room_objects: Array) -> Array:
	var new_on := not on
	var targets := InteractionSystem.target_list(target_id, target_ids)
	return [{"id": object_id, "state": {"on": new_on}}] + InteractionSystem.power_changes(targets, room_objects, new_on, power_key)


func _draw() -> void:
	if needs_wheel:
		_draw_stem()
		return
	if look == 1:
		_draw_valve()
		return
	if _draw_kit():
		return
	# Draw the base.
	draw_rect(Rect2(Vector2(-SIZE.x / 2.0, -SIZE.y * 0.3), Vector2(SIZE.x, SIZE.y * 0.3)), BODY_COLOR)
	# Draw the handle angled left (off) or right (on).
	var angle := -0.5 if on else 0.5
	var handle_len := SIZE.y * 0.65
	var tip := Vector2(sin(angle) * handle_len, -cos(angle) * handle_len)
	draw_line(Vector2.ZERO, tip, ON_COLOR if on else BODY_COLOR, 6.0, true)
	draw_circle(tip, 7.0, ON_COLOR if on else BODY_COLOR)


## A pipe stub and a wheel with spokes on it; a lamp on the pipe shows `on`.
func _draw_valve() -> void:
	draw_rect(Rect2(Vector2(-6.0, -SIZE.y * 0.5), Vector2(12.0, SIZE.y * 0.5)), BODY_COLOR)
	var hub := Vector2(0.0, -SIZE.y * 0.5)
	draw_arc(hub, WHEEL_RADIUS, 0.0, TAU, 32, METAL_COLOR, 5.0, true)
	for i in 4:
		var spoke := Vector2.from_angle(_wheel_angle + i * TAU / 4.0) * WHEEL_RADIUS
		draw_line(hub, hub + spoke, METAL_COLOR, 3.0, true)
	draw_circle(hub + Vector2.from_angle(_wheel_angle) * WHEEL_RADIUS, 5.0, METAL_COLOR.lightened(0.2))
	draw_circle(hub, 5.0, ON_COLOR if on else BODY_COLOR)


## A pipe stub with a square spindle and no wheel; a lamp on the pipe shows
## `on`. The wheel, when it is on, draws itself over the spindle.
func _draw_stem() -> void:
	draw_rect(Rect2(Vector2(-6.0, -SIZE.y * 0.5), Vector2(12.0, SIZE.y * 0.5)), BODY_COLOR)
	draw_rect(Rect2(Vector2(-14.0, -SIZE.y * 0.5 + 6.0), Vector2(28.0, 6.0)), METAL_COLOR.darkened(0.3))
	draw_rect(Rect2(Vector2(-4.0, -SIZE.y * 0.5 - 8.0), Vector2(8.0, 10.0)), METAL_COLOR)
	draw_circle(Vector2(0.0, -10.0), 5.0, ON_COLOR if on else BODY_COLOR)


## The hub, where a removable wheel sits, in room px.
func hub_global() -> Vector2:
	return global_position + Vector2(0.0, -SIZE.y * 0.5)


## The signal-yellow lever of the kit (D65, task Д4): the base stands on the
## floor at the origin, the handle turns on a pivot near its top, left when
## off and right when on. False without the pictures (the old drawing then).
func _draw_kit() -> bool:
	var base := ObjectLook.picture("lever_base")
	var handle := ObjectLook.picture("lever_handle")
	if base == null or handle == null:
		return false
	var look := ObjectLook.of("lever")
	var base_h := ObjectLook.number(look, "base_px", 52.0)
	var base_size := Vector2(base_h * float(base.get_width()) / float(base.get_height()), base_h)
	var pivot := Vector2(0.0, -base_h + ObjectLook.number(look, "pivot_from_top", 6.0))
	var length := ObjectLook.number(look, "handle_px", 46.0)
	var handle_size := Vector2(length * float(handle.get_width()) / float(handle.get_height()), length)
	var angle := deg_to_rad(ObjectLook.number(look, "angle_degrees", 32.0)) * (1.0 if on else -1.0)
	# The handle behind the base's top: its ring end sits on the pivot.
	var centre := pivot + Vector2(0.0, -length / 2.0 + handle_size.x / 2.0).rotated(angle)
	ObjectLook.draw_turned(self, handle, centre, handle_size, angle)
	draw_texture_rect(base, Rect2(Vector2(-base_size.x / 2.0, -base_h), base_size), false)
	return true
