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
## A receiver may hold more than one source tank (level 11, D237):
## `source_per_target` source units make one unit of the receiver, and the
## remainder waits in `carry` (recorded), so «R + M + 2·T + drained + carry»
## stays the same there.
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
## How many units of the source make one unit of the receiver: 2 when the
## receiver holds two source tanks (level 11: T takes M and R).
@export var source_per_target := 1

var run := 0
var drained := 0
## Source units moved but not yet a whole unit of the receiver.
var carry := 0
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
	return {"powered": powered, "run": run, "drained": drained, "carry": carry}


func restore_state(state: Dictionary) -> void:
	powered = bool(state["powered"])
	run = int(state.get("run", 0))
	drained = int(state.get("drained", 0))
	carry = int(state.get("carry", 0))
	queue_redraw()


func simulate_tick(_tick: int) -> void:
	if not powered:
		return
	var source := _tank(source_id)
	if source == null:
		return
	var target: Water = null if to_drain() else _tank(target_id)
	var units := mini(_step, source.level)
	var per := maxi(source_per_target, 1)
	if target != null:
		units = mini(units, (Water.LEVEL_MAX - target.level) * per - carry)
	if units <= 0:
		return
	var moved := -source.pour(-units)
	if target != null:
		var given := carry + moved
		target.pour(given / per)
		carry = given % per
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
	for pipe in [intake, outlet, drain]:
		_draw_pipe(pipe as PackedVector2Array)
	# The marks run along the pipes the water takes, by the recorded count:
	# forward as it flows, back under Shift.
	var offset := fposmod(run * MARK_PX_PER_TICK, MARK_SPACING)
	if run > 0:
		_draw_marks(intake, offset)
		_draw_marks(outlet if routed_out else drain, offset)
	draw_circle(Vector2.ZERO, BODY_RADIUS + 3.0, PIPE_EDGE)
	draw_circle(Vector2.ZERO, BODY_RADIUS, BODY_COLOR)
	var turn := run * BLADE_TURN_PER_TICK
	for i in 3:
		var blade := Vector2.from_angle(turn + i * TAU / 3.0) * (BODY_RADIUS - 5.0)
		draw_line(Vector2.ZERO, blade, BLADE_COLOR, 4.0, true)
	draw_circle(Vector2.ZERO, 5.0, BLADE_COLOR)
	var way := target_arrow.normalized() if routed_out else Vector2.DOWN
	_draw_arrow(arrow_at, way)


func _draw_pipe(points: PackedVector2Array) -> void:
	if points.size() < 2:
		return
	draw_polyline(points, PIPE_EDGE, PIPE_WIDTH + 4.0)
	draw_polyline(points, PIPE_COLOR, PIPE_WIDTH)


## Short light dashes every `MARK_SPACING` px along `points`, shifted by `offset`.
func _draw_marks(points: PackedVector2Array, offset: float) -> void:
	var start := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		var dir := (b - a) / maxf(length, 0.001)
		var d := fposmod(offset - start, MARK_SPACING)
		while d < length:
			var at := a + dir * d
			draw_line(at - dir * minf(4.0, d), at + dir * minf(4.0, length - d), FLOW_MARK, 4.0)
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
