class_name BallastCrane
extends Node2D
## The counterweight crane of level 05 В3 «the counterweight» (D268): a cage
## on a cable over two pulleys under the roof, and a bucket on the other end
## of the cable. Water poured into the bucket (a `Water` tank, `tank_id`,
## hidden: the crane draws the bucket) makes it heavier than the cage: the
## bucket sinks and the cage rises, as far as the bucket is full. It keeps no
## history: the cage's height follows the recorded level of the bucket, so
## under Shift the bucket empties back and the cage comes down again.
## The cage is a moving platform (`sync_to_physics`): she rides it up.
##
## Paths are in the parent's pixels (the node stays at the room's origin).

## The bucket tank (`Water` object_id).
@export var tank_id := "bucket"
## The cage's floor standing at the bottom, parent px.
@export var cage_rect := Rect2()
## How far the cage rises with a full bucket, px.
@export var lift_px := 512.0
## The cage's frame over its floor, px.
@export var cage_height := 120.0
## The pulley over the cage and the pulley over the bucket, parent px.
@export var cage_pulley := Vector2.ZERO
@export var bucket_pulley := Vector2.ZERO
## The bucket hanging empty: its rect, parent px; it sinks by `bucket_drop_px`
## when full (a block and tackle: less than the cage rises).
@export var bucket_rect := Rect2()
@export var bucket_drop_px := 256.0

const IRON := Color("#2a2622")
const CABLE := Color("#8a8f96")
const YELLOW := Color("#d4a21e")
const WATER := Color("#2f5d7a")

var _cage: AnimatableBody2D
var _fill := -1.0


func _ready() -> void:
	_cage = AnimatableBody2D.new()
	_cage.name = "Cage"
	_cage.sync_to_physics = true
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = cage_rect.size
	shape.shape = rect
	_cage.add_child(shape)
	add_child(_cage)
	_cage.position = cage_rect.get_center()
	_follow()


func _physics_process(_delta: float) -> void:
	_follow()


## How full the bucket is: 0 … 1.
func fill() -> float:
	var tank := _tank()
	if tank == null:
		return 0.0
	return clampf(float(tank.level) / float(Water.LEVEL_MAX), 0.0, 1.0)


## The cage's floor now, parent px.
func cage_now() -> Rect2:
	return Rect2(cage_rect.position - Vector2(0.0, lift_px * fill()), cage_rect.size)


func _follow() -> void:
	var f := fill()
	if is_equal_approx(f, _fill):
		return
	_fill = f
	if _cage != null:
		_cage.position = cage_now().get_center()
	queue_redraw()


func _tank() -> Water:
	var room := get_parent()
	if room == null:
		return null
	for node in room.get_children():
		if node is Water and (node as Water).object_id == tank_id:
			return node
	return null


func _draw() -> void:
	var f := maxf(_fill, 0.0)
	var cage := cage_now()
	var top := cage.position.y - cage_height
	var hook := Vector2(cage.get_center().x, top)
	var bucket := Rect2(bucket_rect.position + Vector2(0.0, bucket_drop_px * f), bucket_rect.size)
	var bucket_hook := Vector2(bucket.get_center().x, bucket.position.y)
	# The cable: cage, its pulley, along under the roof, the bucket's pulley.
	draw_polyline(PackedVector2Array([hook, cage_pulley, bucket_pulley, bucket_hook]), CABLE, 3.0)
	for pulley in [cage_pulley, bucket_pulley]:
		draw_circle(pulley, 14.0, IRON)
		draw_circle(pulley, 5.0, CABLE)
	# The cage: a yellow floor (she stands on it, D65), iron bars, a roof.
	draw_rect(Rect2(cage.position.x, top, cage.size.x, 8.0), IRON)
	for x in [cage.position.x, cage.get_center().x, cage.end.x - 4.0]:
		draw_rect(Rect2(x, top, 4.0, cage_height), IRON)
	draw_line(hook, Vector2(cage.position.x, top), CABLE, 2.0)
	draw_line(hook, Vector2(cage.end.x, top), CABLE, 2.0)
	draw_rect(cage, YELLOW)
	# The bucket: iron, the water in it up to its fill.
	draw_rect(bucket, IRON)
	var inner := bucket.grow(-6.0)
	var water_h := inner.size.y * f
	draw_rect(Rect2(inner.position.x, inner.end.y - water_h, inner.size.x, water_h), WATER)
	draw_line(bucket_hook, bucket.position, CABLE, 2.0)
	draw_line(bucket_hook, Vector2(bucket.end.x, bucket.position.y), CABLE, 2.0)
