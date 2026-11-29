class_name ValvePipes
extends Node2D
## The water mains of level 05 (D237), decoration only: the riser from the
## two-way valve, the junction with its flap, a branch to each sprinkler, and
## the fire sensor under the roof. Water runs along the branch the valve
## opens while its sprinkler gets water, as bright dashes moving by world
## time, so under Shift they run back into the valve; the flap at the junction
## shuts the other branch. The sensor's lamp blinks while any sprinkler is
## powered, and faint lines show what it watches. Keeps no history: it reads
## the recorded valve and sprinklers every frame.
##
## Paths are in the parent's pixels (the node stays at the room's origin).

const PIPE := Color("#4a5058")
const PIPE_EDGE := Color("#2a2e33")
const WATER := Color("#7fb6d8")
const FLAP := Color("#d9a400")
const SENSOR := Color("#8e1f1a")
const SENSOR_LAMP := Color("#ff4a36")

## The riser from the valve up to the junction.
@export var riser := PackedVector2Array()
## From the junction to the sprinkler the valve feeds when off / when on.
@export var branch_off := PackedVector2Array()
@export var branch_on := PackedVector2Array()
@export var valve_id := "valve"
@export var sprinkler_off_id := "sprinkler_a"
@export var sprinkler_on_id := "sprinkler_b"
## The fire sensor under the roof and the points it watches.
@export var sensor_at := Vector2.ZERO
@export var sensor_watch := PackedVector2Array()

var _tick := 0
var _per_second := 60.0


func _ready() -> void:
	add_to_group("world_clock")
	_per_second = float(Content.time().get("physics_ticks_per_second", 60))


func on_world_tick(tick: int, _recorded: bool) -> void:
	if tick != _tick:
		_tick = tick
		queue_redraw()


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null:
		return null
	for node in room.get_children():
		if str(node.get("object_id")) == id:
			return node
	return null


func _draw() -> void:
	var valve := _find(valve_id) as Lever
	var off := _find(sprinkler_off_id) as Sprinkler
	var on := _find(sprinkler_on_id) as Sprinkler
	var to_on := valve != null and valve.on
	_pipe(riser)
	_pipe(branch_off)
	_pipe(branch_on)
	var t := float(_tick) / _per_second
	var feeding: Sprinkler = on if to_on else off
	if feeding != null and feeding.flow > 0:
		_water(riser, t)
		_water(branch_on if to_on else branch_off, t)
	# The flap shuts the branch the valve does not feed.
	var shut := branch_off if to_on else branch_on
	if shut.size() >= 2:
		var a := shut[0]
		var dir := (shut[1] - a).normalized()
		var across := Vector2(-dir.y, dir.x)
		var at := a + dir * 14.0
		draw_line(at - across * 11.0, at + across * 11.0, FLAP, 6.0)
	if not riser.is_empty():
		draw_circle(riser[riser.size() - 1], 9.0, PIPE_EDGE)
		draw_circle(riser[riser.size() - 1], 6.0, PIPE)
	_draw_sensor(off, on, t)


func _pipe(points: PackedVector2Array) -> void:
	if points.size() < 2:
		return
	draw_polyline(points, PIPE_EDGE, 12.0)
	draw_polyline(points, PIPE, 8.0)


## Dashes of water running along `points` from its first end, by world time.
func _water(points: PackedVector2Array, t: float) -> void:
	if points.size() < 2:
		return
	var spacing := 28.0
	var shift := fposmod(t * 160.0, spacing)
	var walked := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var part := a.distance_to(b)
		var dir := (b - a) / maxf(part, 0.001)
		var d := fposmod(shift - walked, spacing)
		while d < part:
			var p := a + dir * d
			draw_line(p, p + dir * minf(12.0, part - d), WATER, 4.0)
			d += spacing
		walked += part


func _draw_sensor(off: Sprinkler, on: Sprinkler, t: float) -> void:
	if sensor_at == Vector2.ZERO:
		return
	var alarm := (off != null and off.powered) or (on != null and on.powered)
	for p in sensor_watch:
		var steps := 10
		for k in steps:
			if k % 2 == 0:
				var a := sensor_at.lerp(p, float(k) / steps)
				var b := sensor_at.lerp(p, float(k + 1) / steps)
				draw_line(a, b, Color(SENSOR_LAMP, 0.25), 2.0)
	draw_rect(Rect2(sensor_at - Vector2(16.0, 10.0), Vector2(32.0, 20.0)), SENSOR)
	draw_rect(Rect2(sensor_at - Vector2(16.0, 10.0), Vector2(32.0, 20.0)), PIPE_EDGE, false, 2.0)
	var lit := alarm and fmod(t * 4.0, 1.0) < 0.5
	draw_circle(sensor_at + Vector2(0.0, 12.0), 6.0, SENSOR_LAMP if lit else Color("#4a1210"))
	if lit:
		draw_circle(sensor_at + Vector2(0.0, 12.0), 14.0, Color(SENSOR_LAMP, 0.3))
