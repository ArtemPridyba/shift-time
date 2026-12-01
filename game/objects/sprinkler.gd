class_name Sprinkler
extends Node2D
## A recorded sprinkler pipe (level 03, D104): a lever opens it and water
## rains from its nozzles onto what lies below. It wets wood (group `water`,
## `water_global_rect`), so a burning bridge under it is put out; it is not a
## tank, so the player never wades or drowns in it (the player reads only
## `Water`).
##
## The node is the middle of the pipe; `size.x` is the pipe's length and
## `size.y` how far the rain falls. `flow` runs from 0 (shut) to FLOW_MAX
## (full rain) in `spin_up_seconds` while `powered`, and back while not; the
## rain wets only at full flow.
##
## A level can make it automatic (level 03, part two: the hall's fire system):
## `start_seconds` in the level's `objects` entry (`apply_settings`) holds the
## rain back until that world frame, so a sprinkler powered from the start
## opens on its own a moment into the room's history, in every branch the
## same. A lever that unpowers it before then keeps it shut.
##
## A level can also stop it (level 03 «Нить», D177): `stop_seconds` shuts the
## rain from that frame on, in every branch the same, and `start_full` (an
## export) makes a powered sprinkler rain at full flow from the first frame.
##
## A level can give it a fire sensor (level 03, D155): `sensor_id` names a
## wood zone, and the first tick at the head that zone burns the sprinkler is
## powered on its own, as if the fire alarm went off. Only at the head, so a
## replay shows what was recorded and a branch decides anew.
##
## A level can give it a fire detector instead (level 03 «Нить», D178):
## `torch_sensor` (an export) watches the rain's own span, and a burning
## torch in the hands that comes into it powers the sprinkler through
## `apply_change` (group `torch_lightable`), like a rope — only while time
## runs forward (D236): under Shift the detector replays like the rest of the
## room and sees nothing. At the head it also sees any fire in its watch: a
## burning `FireRope` (a rope, a crate) whose fire is inside the span powers
## it. So a crate lit under Shift burns again in the replay, the detector sees
## it then, and the rain comes for a fire the player can see. `rain_seconds` (level settings, real seconds) shuts
## it again after that long, and the detector is armed once more.
## `spin_up_seconds` in the settings overrides the one in objects.json.
##
## A level can give it a rope sensor and a valve (level 05, D238):
## `rope_sensor_ids` names ropes (`FireRope`), and the first tick at the head
## one of them burns, the sprinkler is powered, as with `sensor_id`. Water
## comes to it through a two-way valve: `valve_id` names a `Lever`, and the
## rain runs only while that lever's `on` equals `valve_on`. So one valve
## sends the one water to one of two sprinklers; turned under Shift it is
## interference, and the rain falls where it now points from that frame on.
##
## A detector can be switched off (level 03 «Нить» v4, D236): a lever with
## `power_key` "armed" sets `armed`; off, the detector sees nothing and a rain
## that runs stops. The switch is recorded like everything, so under Shift
## past the frame it was thrown the detector is armed again.
##
## State recorded: { "powered": bool, "flow": int, "run": int }, with a
## detector also "armed": bool
##
## The look is decoration from world time: drops fall from the nozzles, and
## under Shift they fly back up into the pipe.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const FLOW_MAX := 1000
const PIPE_COLOR := Color("#5a6068")
## The same water as the tanks; not cyan, cyan belongs to the time device.
const DROP_COLOR := Color(0.78, 0.85, 0.9, 0.9)
const DETECTOR_BOX := Color("#7a221c")
const DETECTOR_LAMP := Color("#ff4a32")
const DETECTOR_WATCH := Color(1.0, 0.3, 0.2, 0.14)
## The detector's lamp while it is switched off.
const LAMP_OFF := Color("#2c3036")
## Sheet P-03 (D258), measured on the cut pictures: the pipe's middle line is
## PIPE_MID px from the node; in the pipe strip it lies PIPE_STRIP_MID of the
## strip's height down, a head at PIPE_HEAD_AT of a repeat; the detector's dome
## is DETECTOR_LENS of its picture down; the riser is RISER_PX thick; in the
## elbow the riser's pipe is ELBOW_RISER_SHARE of its width, its right edge at
## ELBOW_RISER_RIGHT, the pipe's middle ELBOW_PIPE_MID down.
const PIPE_MID := -4.0
const PIPE_STRIP_MID := 0.27
const PIPE_HEAD_AT := 0.53
const DETECTOR_LENS := 0.88
const RISER_PX := 12.0
const ELBOW_RISER_SHARE := 0.42
const ELBOW_RISER_RIGHT := 0.92
const ELBOW_PIPE_MID := 0.77

@export var object_id := "sprinkler"
## Pipe length and rain height, pixels.
@export var size := Vector2(640, 256)
@export var powered := false
## False when a WaterPipe draws the pipe along the nozzles (level 03, D108).
@export var draw_pipe := true
## The object_id of the wood zone the fire sensor watches; empty: no sensor.
@export var sensor_id := ""
## Ropes the fire sensor watches (level 05); empty: none.
@export var rope_sensor_ids := PackedStringArray()
## The object_id of the two-way valve (a Lever) the water comes through;
## empty: no valve. The rain runs only while its `on` equals `valve_on`.
@export var valve_id := ""
@export var valve_on := true
## Raining at full flow on the first frame (powered and no start).
@export var start_full := false
## A fire detector over the rain (see above).
@export var torch_sensor := false
## The riser that feeds the pipe from the roof (sheet P-03, D258): its x from
## the pipe's middle and how far up it goes; 0: none.
@export var riser_x := 0.0
@export var riser_px := 0.0

var flow := 0
var _step := 28
var _nozzle_spacing := 64.0
var _drop_speed := 600.0
var _drops := 3
var _per_second := 60.0
var _world_tick := 0
## Ticks the rain has run since it was powered (only with `rain_seconds`).
var run := 0
## Ticks a powered rain runs before it shuts; 0 never.
var _rain_ticks := 0
## The first world frame the rain may run on; 0 for a plain sprinkler.
var _start_tick := 0
## The first world frame the rain is shut again; -1 never.
var _stop_tick := -1
## +1 while time runs forward, -1 under Shift (from TimeManager).
var _direction := 1
## False once its switch is thrown off: the detector sees nothing.
var armed := true


func _init() -> void:
	configure(Content.objects().get("sprinkler", {}), Content.time())


func configure(data: Dictionary, time_data: Dictionary) -> void:
	_per_second = float(time_data.get("physics_ticks_per_second", 60))
	var spin_up := float(data.get("spin_up_seconds", 0.6))
	_step = maxi(int(ceil(float(FLOW_MAX) / (spin_up * _per_second))), 1)
	_nozzle_spacing = float(data.get("nozzle_spacing_px", 64))
	_drop_speed = float(data.get("drop_speed_px", 600))
	_drops = int(data.get("drops_per_nozzle", 3))


func apply_settings(settings: Dictionary) -> void:
	if settings.has("start_seconds"):
		_start_tick = maxi(int(round(float(settings["start_seconds"]) * _per_second)), 0)
	if settings.has("stop_seconds"):
		_stop_tick = maxi(int(round(float(settings["stop_seconds"]) * _per_second)), 0)
	if settings.has("rain_seconds"):
		_rain_ticks = maxi(int(round(float(settings["rain_seconds"]) * _per_second)), 0)
	if settings.has("spin_up_seconds"):
		var spin_up := maxf(float(settings["spin_up_seconds"]), 1.0 / _per_second)
		_step = maxi(int(ceil(float(FLOW_MAX) / (spin_up * _per_second))), 1)


## The first world frame the rain may run on.
func start_tick() -> int:
	return _start_tick


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("water")
	add_to_group("world_clock")
	if torch_sensor:
		add_to_group("torch_lightable")
	if start_full and powered and _start_tick == 0:
		flow = FLOW_MAX
	queue_redraw()


func capture_state() -> Dictionary:
	var state := {"powered": powered, "flow": flow, "run": run}
	if torch_sensor:
		state["armed"] = armed
	return state


func restore_state(state: Dictionary) -> void:
	powered = bool(state["powered"])
	flow = int(state["flow"])
	run = int(state.get("run", 0))
	armed = bool(state.get("armed", true))
	queue_redraw()


func simulate_tick(tick: int) -> void:
	if torch_sensor and not armed and powered:
		powered = false
		run = 0
	if not powered and sensor_fires():
		powered = true
	if torch_sensor and not powered and is_armed() and fire_in_watch():
		powered = true
		run = 0
	if powered and _rain_ticks > 0:
		run += 1
		if run > _rain_ticks:
			powered = false
			run = 0
	if powered and tick >= _start_tick and (_stop_tick < 0 or tick < _stop_tick) and has_water():
		flow = mini(flow + _step, FLOW_MAX)
	else:
		flow = maxi(flow - _step, 0)
	queue_redraw()


## True while the valve sends the water here (always without a valve).
func has_water() -> bool:
	if valve_id == "" or not is_inside_tree():
		return true
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("temporal"):
		if node is Lever and room.is_ancestor_of(node) and (node as Lever).object_id == valve_id:
			return (node as Lever).on == valve_on
	return true


## True while the wood zone under the fire sensor burns, or one of its ropes.
func sensor_fires() -> bool:
	if not is_inside_tree():
		return false
	var room := get_parent()
	if not rope_sensor_ids.is_empty():
		for node in get_tree().get_nodes_in_group("torch_lightable"):
			if node is FireRope and room.is_ancestor_of(node) and rope_sensor_ids.has((node as FireRope).object_id) \
					and (node as FireRope).is_burning():
				return true
	if sensor_id == "":
		return false
	for node in get_tree().get_nodes_in_group("flammable"):
		if room.is_ancestor_of(node) and str(node.get("object_id")) == sensor_id:
			var burn: Variant = node.get("burn")
			return burn is WoodBurn and (burn as WoodBurn).is_burning()
	return false


func on_time_direction_changed(direction: int) -> void:
	_direction = direction


## True while a burning rope or crate has its fire inside the detector's watch.
func fire_in_watch() -> bool:
	if not is_inside_tree():
		return false
	var watch := light_rect()
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("torch_lightable"):
		if node is FireRope and room.is_ancestor_of(node):
			var rope := node as FireRope
			if rope.is_burning() and watch.has_point(rope.to_global(rope.fire_point())):
				return true
	return false


## The detector's watch in global pixels: the rain's span from the pipe down.
func light_rect() -> Rect2:
	return Rect2(global_position - Vector2(size.x / 2.0, 0.0), size)


## What a burning torch in the detector's watch changes: it powers an armed
## sprinkler, once per contact.
func torch_change() -> Dictionary:
	if not torch_sensor or powered or not is_armed() or _direction < 0:
		return {}
	return {"powered": true, "run": 0}


## The detector answers fire only while its switch is on.
func is_armed() -> bool:
	return armed


## Seconds a powered rain runs before it shuts; 0 never.
func rain_seconds() -> float:
	return float(_rain_ticks) / _per_second


## Rain is not solid.
func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


func on_world_tick(tick: int, _recorded: bool) -> void:
	if tick != _world_tick:
		_world_tick = tick
		queue_redraw()


## The rain in global pixels while it runs at full flow; empty otherwise.
func water_global_rect() -> Rect2:
	if flow < FLOW_MAX:
		return Rect2()
	return Rect2(global_position - Vector2(size.x / 2.0, 0.0), size)


func is_raining() -> bool:
	return flow >= FLOW_MAX


## Painted room (`world.backdrop`, D131): the pipe, riser and detector take the
## picture's light cones and haze via `use_picture_light`.
func use_backdrop(_config: Dictionary) -> void:
	queue_redraw()


func use_picture_light(light: ShaderMaterial) -> void:
	material = light


func _draw() -> void:
	var nozzles := maxi(int(size.x / _nozzle_spacing), 1)
	var gap := size.x / float(nozzles)
	var kit := draw_pipe and _draw_kit_pipe(gap)
	if draw_pipe and not kit:
		draw_rect(Rect2(Vector2(-size.x / 2.0, -10.0), Vector2(size.x, 12.0)), PIPE_COLOR)
	var reach := size.y * float(flow) / float(FLOW_MAX)
	var seconds := float(_world_tick) / _per_second
	var hide_center := kit and torch_sensor and nozzles % 2 == 1
	for n in nozzles:
		if hide_center and n == nozzles / 2:
			continue
		var x := -size.x / 2.0 + gap * (n + 0.5)
		if not kit:
			draw_rect(Rect2(Vector2(x - 5.0, 2.0), Vector2(10.0, 8.0)), PIPE_COLOR.darkened(0.3))
		if reach <= 0.0:
			continue
		for d in _drops * 3:
			# Each drop's height is a function of world time only, so the rain
			# runs backwards under Shift and stands still at frame 0.
			var phase := float(d) / float(_drops * 3) + float(n % 3) * 0.13
			var y := fposmod(seconds * _drop_speed / size.y + phase, 1.0) * size.y
			if y > reach:
				continue
			var dx := (float(d % 3) - 1.0) * 6.0
			draw_line(Vector2(x + dx, 10.0 + y), Vector2(x + dx, 10.0 + y + 14.0), DROP_COLOR, 2.0)
	if torch_sensor:
		_draw_detector(seconds)


## The fire detector in the middle of the pipe: a red box with a lamp, and
## its watch drawn as two faint lines down to the floor's corners, so the
## player sees where fire is noticed. While powered the lamp blinks by world
## time and the watch glows.
func _draw_detector(seconds: float) -> void:
	var picture := ObjectLook.picture("fire_detector")
	var at := Vector2(0.0, -26.0)
	var det_top := PIPE_MID + 5.0
	if picture != null:
		# Sheet P-03 (D258): bolted under the pipe on its flange, the lamp is
		# its dark glass dome.
		var dsize := Vector2(picture.get_size()) / ObjectLook.texel("fire_detector")
		at = Vector2(0.0, det_top + dsize.y * DETECTOR_LENS)
	var half := size.x / 2.0
	var watch := DETECTOR_WATCH
	if powered:
		watch = Color(DETECTOR_LAMP, 0.35)
	draw_line(at, Vector2(-half, size.y), watch, 2.0)
	draw_line(at, Vector2(half, size.y), watch, 2.0)
	draw_line(Vector2(-half, size.y - 2.0), Vector2(half, size.y - 2.0), watch, 2.0)
	var lamp := DETECTOR_LAMP.darkened(0.6)
	if powered and fposmod(seconds * 4.0, 1.0) < 0.6:
		lamp = DETECTOR_LAMP
	elif not powered and not is_armed():
		lamp = LAMP_OFF
	if picture != null:
		var dsize := Vector2(picture.get_size()) / ObjectLook.texel("fire_detector")
		draw_texture_rect(picture, Rect2(Vector2(-dsize.x / 2.0, det_top), dsize), false)
		# The dome glows red while armed, blinks while it rains, is dark glass when off.
		if lamp != LAMP_OFF:
			draw_circle(at, 7.0, Color(lamp, 0.35 if lamp != DETECTOR_LAMP else 0.85))
			draw_circle(at + Vector2(-2.0, -1.0), 2.5, Color(lamp.lightened(0.4), 0.8))
		return
	draw_rect(Rect2(at - Vector2(16.0, 10.0), Vector2(32.0, 20.0)), DETECTOR_BOX)
	draw_rect(Rect2(Vector2(-3.0, -16.0), Vector2(6.0, 8.0)), PIPE_COLOR)
	draw_circle(at, 6.0, lamp)


## The pipe of sheet P-03 (D258), one sprinkler head every `gap` px, and the
## riser from its right end up into the roof (`riser_x`, `riser_px`). False
## without the pictures: the old drawing then.
func _draw_kit_pipe(gap: float) -> bool:
	var pipe := ObjectLook.picture("sprinkler_pipe")
	var riser := ObjectLook.picture("sprinkler_riser")
	var elbow := ObjectLook.picture("sprinkler_elbow")
	if pipe == null or riser == null or elbow == null:
		return false
	var region := Rect2(Vector2.ZERO, Vector2(pipe.get_size()))
	var h := gap * region.size.y / region.size.x
	var top := PIPE_MID - h * PIPE_STRIP_MID
	var left := -size.x / 2.0
	var right := size.x / 2.0
	if riser_px > 0.0:
		right = riser_x - RISER_PX / 2.0
	var nozzles := maxi(int(size.x / _nozzle_spacing), 1)
	var offset := gap * (PIPE_HEAD_AT - 0.5)
	if torch_sensor and nozzles % 2 == 1:
		# Leave a plain straight pipe section in the middle where the fire
		# detector bolts on so no hidden nozzle pokes out behind it.
		var clear_half := 24.0
		ObjectLook.draw_region_across(self, pipe, region, Rect2(left, top, (-clear_half) - left, h), Color.WHITE, offset)
		ObjectLook.draw_region_across(self, pipe, region, Rect2(clear_half, top, right - clear_half, h), Color.WHITE,
			offset + (clear_half - left))
		var plain := Rect2(0.0, 0.0, 52.0, region.size.y)
		draw_texture_rect_region(pipe, Rect2(-clear_half, top, clear_half * 2.0, h), plain)
	else:
		ObjectLook.draw_region_across(self, pipe, region, Rect2(left, top, right - left, h), Color.WHITE, offset)
	# Cap the open left end of the horizontal pipe with a kit flange.
	var cap := ObjectLook.picture("pipe_wall")
	if cap != null:
		var cap_h := 22.0
		var cap_w := cap_h * float(cap.get_width()) / maxf(float(cap.get_height()), 1.0)
		draw_texture_rect(cap, Rect2(left - cap_w * 0.55, PIPE_MID - cap_h / 2.0, cap_w, cap_h), false,
			Color(0.85, 0.88, 0.92))
	if riser_px > 0.0:
		var esize := Vector2(elbow.get_size()) / ObjectLook.texel("sprinkler_elbow")
		esize *= RISER_PX / (esize.x * ELBOW_RISER_SHARE)
		var corner := Vector2(riser_x + RISER_PX / 2.0 - esize.x * ELBOW_RISER_RIGHT, PIPE_MID - esize.y * ELBOW_PIPE_MID)
		var riser_top := -riser_px
		var riser_bottom := corner.y + esize.y * 0.1
		ObjectLook.draw_region_down(self, riser, Rect2(Vector2.ZERO, Vector2(riser.get_size())),
			Rect2(riser_x - RISER_PX / 2.0, riser_top, RISER_PX, riser_bottom - riser_top))
		draw_texture_rect(elbow, Rect2(corner, esize), false)
	return true
