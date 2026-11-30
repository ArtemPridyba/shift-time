class_name WaterPump
extends Node2D
## A pump between two tanks (level 09 «Dive», D225): every tick at the head
## while it is powered it takes water out of its source tank and gives the
## same units to its receiver, until the source is empty or the receiver full.
## The water is one: what leaves one tank arrives in the other, nothing is made
## or lost (the linked tanks hold the same volume, so a level unit of one is a
## unit of the other). A route lever (`route_id`) may send it into the drain
## instead: off is the drain, on is the receiver; the pump reads the lever at
## the head, like a water gate reads its tank.
##
## State recorded: {"powered": bool, "run": int, "drained": int}. `run` counts
## the ticks it moved water (the impeller and the marks on the pipes follow it,
## so they turn back under Shift); `drained` is how much went down the drain,
## so «R + M + T + drained» stays the same in every frame. A pump with nothing
## to move changes nothing, and the history stands still (`Timeline.hold`).
##
## It must stand after its tanks in the room: a tank's own tick starts its
## flow at 0, then the pump pours (`Water.pour`).
##
## The pipes, the pump body and the arrow of its route are drawn by code over
## the ground: they are the only signs in the level (D225), no words.
##
## A pump with a gear (`gear_id`, level 11, D252) drives only while its
## gear (`PumpGear`) sits in the socket; without it the water runs back from
## the receiver into the source through the idle pump.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const PIPE_COLOR := Color("#4d535b")
const PIPE_EDGE := Color("#2a2e33")
const FLOW_MARK := Color(0.74, 0.82, 0.86, 0.55)
const BODY_COLOR := Color("#3b4046")
const BLADE_COLOR := Color("#8a9096")
const ARROW_COLOR := Color("#d9d4c7")
const PIPE_WIDTH := 12.0
const BODY_RADIUS := 24.0
const MARK_SPACING := 28.0
const MARK_PX_PER_TICK := 3.0
const BLADE_TURN_PER_TICK := 0.35
const ARROW_LENGTH := 30.0

@export var object_id := "pump"
## The tank it drains and the tank it fills (`object_id`s in the room); an
## empty `target_id` is the drain.
@export var source_id := ""
@export var target_id := ""
## A lever that routes the water: on to `target_id`, off down the drain.
## Empty: always to `target_id`.
@export var route_id := ""
## A tank that takes what goes down the drain (level 05 В4, D268): the route
## lever off sends the water into it instead of losing it, so the water stays
## one. Empty: the drain loses it.
@export var drain_id := ""
@export var powered := false
## Pipes in the pump's own coordinates, for the look only: from the source to
## the pump, from the pump to the target, from the pump down the drain.
@export var intake := PackedVector2Array()
@export var outlet := PackedVector2Array()
@export var drain := PackedVector2Array()
## Where the arrow of the route stands, in the pump's coordinates.
@export var arrow_at := Vector2(0.0, -48.0)
## The arrow towards the target (when routed there), as a direction.
@export var target_arrow := Vector2.RIGHT
## The gear the pump needs (`PumpGear` by `object_id`); empty: none.
@export var gear_id := ""

var run := 0
var drained := 0
var time_direction := 1
var _step := 1


func _init() -> void:
	var water: Dictionary = Content.objects().get("water", {})
	configure(float(water.get("full_seconds", 12)), Content.time())


## `full_seconds`: how long it takes to move a whole tank, in world seconds.
func configure(full_seconds: float, time_data: Dictionary) -> void:
	var ticks := Content.world_ticks_per_second(time_data)
	_step = maxi(int(round(float(Water.LEVEL_MAX) / (maxf(full_seconds, 0.01) * ticks))), 1)


## Settings from the level's entry in `data/levels.json`: `full_seconds`.
func apply_settings(settings: Dictionary) -> void:
	if settings.has("full_seconds"):
		configure(float(settings["full_seconds"]), Content.time())


func _ready() -> void:
	add_to_group("temporal")


func capture_state() -> Dictionary:
	return {"powered": powered, "run": run, "drained": drained}


func restore_state(state: Dictionary) -> void:
	powered = bool(state["powered"])
	run = int(state.get("run", 0))
	drained = int(state.get("drained", 0))
	queue_redraw()


func simulate_tick(_tick: int) -> void:
	if not powered:
		return
	var source := _tank(source_id)
	if source == null:
		return
	var target: Water = (_tank(drain_id) if drain_id != "" else null) if to_drain() else _tank(target_id)
	if not has_gear() and target != null:
		# No gear: the receiver runs back into the source.
		var back := source
		source = target
		target = back
	var units := mini(_step, source.level)
	if target != null:
		units = mini(units, Water.LEVEL_MAX - target.level)
	if units <= 0:
		return
	var moved := -source.pour(-units)
	if target != null:
		target.pour(moved)
	else:
		drained += moved
	run += 1
	queue_redraw()


func on_time_direction_changed(direction: int) -> void:
	time_direction = direction


## A pump is not solid.
func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## Level units moved per tick.
func step() -> int:
	return _step


## True when the pump has no gear or its gear sits in the socket.
func has_gear() -> bool:
	if gear_id == "":
		return true
	var gear := _find(gear_id)
	return gear != null and bool(gear.call("drives"))


## True when the water goes down the drain: no target, or the route lever off.
func to_drain() -> bool:
	if target_id == "":
		return true
	if route_id == "":
		return false
	var lever := _find(route_id) as Lever
	return lever == null or not lever.on


func _tank(id: String) -> Water:
	return _find(id) as Water


## An object of the room by its `object_id`; null when it is not there.
func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
	return null


func _process(_delta: float) -> void:
	# The route arrow follows its lever, which may turn without the pump.
	queue_redraw()


func _draw() -> void:
	var routed_out := not to_drain()
	var kit := _kit_ready()
	for pipe in [intake, outlet, drain]:
		if kit:
			_draw_kit_pipe(pipe as PackedVector2Array)
		else:
			_draw_pipe(pipe as PackedVector2Array)
	# The marks run along the pipes the water takes, by the recorded count:
	# forward as it flows, back under Shift.
	var offset := fposmod(run * MARK_PX_PER_TICK, MARK_SPACING)
	if run > 0:
		var mark := FLOW_MARK if not kit else Color(FLOW_MARK, ObjectLook.number(ObjectLook.of("water_pump"), "mark_alpha", 0.25))
		_draw_marks(intake, offset, mark)
		_draw_marks(outlet if routed_out else drain, offset, mark)
	var turn := run * BLADE_TURN_PER_TICK
	var way := target_arrow.normalized() if routed_out else Vector2.DOWN
	if kit:
		_draw_wall_end(intake, true)
		_draw_wall_end(outlet, false)
		_draw_kit_body(turn)
		_draw_kit_arrow(arrow_at, way)
		return
	draw_circle(Vector2.ZERO, BODY_RADIUS + 3.0, PIPE_EDGE)
	draw_circle(Vector2.ZERO, BODY_RADIUS, BODY_COLOR)
	for i in 3:
		var blade := Vector2.from_angle(turn + i * TAU / 3.0) * (BODY_RADIUS - 5.0)
		draw_line(Vector2.ZERO, blade, BLADE_COLOR, 4.0, true)
	draw_circle(Vector2.ZERO, 5.0, BLADE_COLOR)
	_draw_arrow(arrow_at, way)


## True when the P-09 pictures are there (task C6); else the old drawing.
func _kit_ready() -> bool:
	for name: String in ["pump_casing", "pump_impeller", "pump_pipe", "pump_elbow", "flow_arrow"]:
		if ObjectLook.picture(name) == null:
			return false
	return true


## A pipe of the P-09 pipe piece repeated along every leg, an elbow over
## every corner (the elbow opens left and down; it is turned to the corner).
func _draw_kit_pipe(points: PackedVector2Array) -> void:
	if points.size() < 2:
		return
	var look := ObjectLook.of("water_pump")
	var thick := ObjectLook.number(look, "pipe_px", 16.0)
	var pipe := ObjectLook.picture("pump_pipe")
	var region := Rect2(Vector2.ZERO, Vector2(pipe.get_size()))
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		if length < 0.5:
			continue
		draw_set_transform(a, (b - a).angle(), Vector2.ONE)
		ObjectLook.draw_region_across(self, pipe, region, Rect2(0.0, -thick / 2.0, length, thick))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The elbow is cut at the pipe's scale (cut_kit.py): its pipe is pipe_px thick.
	var elbow := ObjectLook.picture("pump_elbow")
	var at := Vector2(0.72, 0.19)
	var c: Variant = look.get("elbow_corner")
	if c is Array and (c as Array).size() == 2:
		at = Vector2(float(c[0]), float(c[1]))
	var esize := Vector2(elbow.get_size()) / ObjectLook.texel("pump_elbow")
	for i in range(1, points.size() - 1):
		var into := (points[i] - points[i - 1]).normalized()
		var out := (points[i + 1] - points[i]).normalized()
		draw_set_transform(points[i], _elbow_turn(into, out), Vector2.ONE)
		draw_texture_rect(elbow, Rect2(-esize * at, esize), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The turn of the elbow (which opens to the left and down) that makes it open
## back along `into` and on along `out`.
func _elbow_turn(into: Vector2, out: Vector2) -> float:
	var back := -into
	for k in 4:
		var angle := k * PI / 2.0
		var left := Vector2.LEFT.rotated(angle)
		var down := Vector2.DOWN.rotated(angle)
		if (left.dot(back) > 0.9 and down.dot(out) > 0.9) or (left.dot(out) > 0.9 and down.dot(back) > 0.9):
			return angle
	return 0.0


## The P-09 pipe end with its wall flange where `points` meets a tank: the
## first point (`first`) or the last, the flange facing away from the pipe.
func _draw_wall_end(points: PackedVector2Array, first: bool) -> void:
	var picture := ObjectLook.picture("pipe_wall")
	if picture == null or points.size() < 2:
		return
	var end := points[0] if first else points[points.size() - 1]
	var next := points[1] if first else points[points.size() - 2]
	var size := Vector2(picture.get_size()) / ObjectLook.texel("pipe_wall")
	var tint := Color.WHITE
	var t: Variant = ObjectLook.of("water_pump").get("flange_tint")
	if t is Array and (t as Array).size() == 3:
		tint = Color(float(t[0]), float(t[1]), float(t[2]))
	draw_set_transform(end, (end - next).angle(), Vector2.ONE)
	draw_texture_rect(picture, Rect2(Vector2(-size.x / 2.0, -size.y / 2.0), size), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The casing of P-09 centred on the pump, its impeller turning in its hole.
func _draw_kit_body(turn: float) -> void:
	var look := ObjectLook.of("water_pump")
	var casing := ObjectLook.picture("pump_casing")
	var size := ObjectLook.fit(casing, ObjectLook.number(look, "casing_px", 80.0))
	var hole := Vector2(0.594, 0.545)
	var h: Variant = look.get("hole")
	if h is Array and (h as Array).size() == 2:
		hole = Vector2(float(h[0]), float(h[1]))
	var origin := -size * hole
	draw_texture_rect(casing, Rect2(origin, size), false)
	var r := size.x * ObjectLook.number(look, "hole_radius", 0.126)
	ObjectLook.draw_turned(self, ObjectLook.picture("pump_impeller"), Vector2.ZERO, Vector2(r, r) * 2.0, turn)


## The P-09 arrow plate turned to the way the water goes.
func _draw_kit_arrow(at: Vector2, way: Vector2) -> void:
	var plate := ObjectLook.picture("flow_arrow")
	var size := ObjectLook.fit(plate, ObjectLook.number(ObjectLook.of("water_pump"), "arrow_px", 36.0))
	ObjectLook.draw_turned(self, plate, at, size, way.angle())


func _draw_pipe(points: PackedVector2Array) -> void:
	if points.size() < 2:
		return
	draw_polyline(points, PIPE_EDGE, PIPE_WIDTH + 4.0)
	draw_polyline(points, PIPE_COLOR, PIPE_WIDTH)


## Short light dashes every `MARK_SPACING` px along `points`, shifted by `offset`.
func _draw_marks(points: PackedVector2Array, offset: float, color := FLOW_MARK) -> void:
	var start := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		var dir := (b - a) / maxf(length, 0.001)
		var d := fposmod(offset - start, MARK_SPACING)
		while d < length:
			var at := a + dir * d
			draw_line(at - dir * minf(4.0, d), at + dir * minf(4.0, length - d), color, 4.0)
			d += MARK_SPACING
		start += length


## A painted arrow on a dark plate: the way the water goes.
func _draw_arrow(at: Vector2, way: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(22.0, 22.0), Vector2(44.0, 44.0)), PIPE_EDGE)
	var tip := at + way * ARROW_LENGTH / 2.0
	var tail := at - way * ARROW_LENGTH / 2.0
	var side := way.orthogonal() * 8.0
	draw_line(tail, tip - way * 8.0, ARROW_COLOR, 5.0)
	draw_colored_polygon(PackedVector2Array([tip, tip - way * 12.0 + side, tip - way * 12.0 - side]), ARROW_COLOR)
