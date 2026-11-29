class_name GasStore
extends Node2D
## Decoration (level 03 «Нить» v4, D235): a rack of gas cylinders chained to
## the wall, what the fire detector and its sprinklers guard, so the fire
## system stands where it makes sense. Never recorded, no effect on anything.
##
## The node is the rack's left foot on the floor; `width_px` its width. With
## `warning_sign` a red diamond with a flame hangs on the wall over it: flammable.

const CYLINDER_COLOR := Color("#7a2a22")
const BAND_COLOR := Color("#c9c2b4")
const CAP_COLOR := Color("#3a3c40")
const RACK_COLOR := Color("#2c3036")
const SIGN_COLOR := Color("#b3261e")
const SIGN_MARK := Color("#efe6d8")
## A cylinder's width, height and the gap between two.
const CYLINDER := Vector2(18.0, 58.0)
const GAP := 6.0

@export var width_px := 96.0
@export var warning_sign := false


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(0.0, -4.0), Vector2(width_px, 4.0)), RACK_COLOR)
	var count := maxi(int((width_px + GAP) / (CYLINDER.x + GAP)), 1)
	var left := (width_px - (float(count) * (CYLINDER.x + GAP) - GAP)) / 2.0
	for i in count:
		var x := left + float(i) * (CYLINDER.x + GAP)
		var body := Rect2(Vector2(x, -4.0 - CYLINDER.y), CYLINDER)
		draw_rect(body, CYLINDER_COLOR.darkened(0.08 * float(i % 2)))
		draw_circle(Vector2(body.get_center().x, body.position.y), CYLINDER.x / 2.0, CYLINDER_COLOR.darkened(0.08 * float(i % 2)))
		draw_rect(Rect2(body.position + Vector2(0.0, 12.0), Vector2(CYLINDER.x, 4.0)), BAND_COLOR)
		draw_rect(Rect2(Vector2(body.get_center().x - 3.0, body.position.y - CYLINDER.x / 2.0 - 6.0), Vector2(6.0, 7.0)), CAP_COLOR)
	# The chain across them, and the rack's two uprights.
	var chain_y := -4.0 - CYLINDER.y * 0.55
	draw_line(Vector2(0.0, chain_y), Vector2(width_px, chain_y), RACK_COLOR.lightened(0.25), 2.0)
	draw_rect(Rect2(Vector2(-3.0, -4.0 - CYLINDER.y * 0.8), Vector2(3.0, CYLINDER.y * 0.8)), RACK_COLOR)
	draw_rect(Rect2(Vector2(width_px, -4.0 - CYLINDER.y * 0.8), Vector2(3.0, CYLINDER.y * 0.8)), RACK_COLOR)
	if warning_sign:
		_draw_sign(Vector2(width_px / 2.0, -CYLINDER.y - 70.0))


## A warning diamond with a flame: flammable.
func _draw_sign(at: Vector2) -> void:
	var r := 20.0
	draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -r), at + Vector2(r, 0.0), at + Vector2(0.0, r), at + Vector2(-r, 0.0)]), SIGN_COLOR)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-7.0, 9.0), at + Vector2(-6.0, -1.0), at + Vector2(-1.0, -10.0),
		at + Vector2(1.0, -2.0), at + Vector2(5.0, -6.0), at + Vector2(7.0, 9.0)]), SIGN_MARK)
