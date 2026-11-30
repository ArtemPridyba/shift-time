class_name StockPile
extends Node2D
## Decoration (level 03 «Нить» v4, D236): wooden crates on a pallet, the stock
## the fire detector and its sprinklers guard, so the fire system stands
## where it makes sense; wood burns, it does not blow up. Never recorded, no
## effect on anything.
##
## The node is the pallet's left end on the floor; `width_px` its width. With
## `warning_sign` a «no open flame» sign hangs on the wall over it.

const WOOD := Color("#7a5a3a")
const WOOD_DARK := Color("#4a3624")
const PALLET := Color("#3e2e20")
const SIGN_RING := Color("#b3261e")
const SIGN_FIELD := Color("#efe6d8")
const SIGN_MARK := Color("#2a2420")
const PALLET_PX := 7.0
## A crate's size on the bottom row and the smaller one stacked on top.
const CRATE := Vector2(38.0, 34.0)
const TOP_CRATE := Vector2(30.0, 26.0)

@export var width_px := 96.0
@export var warning_sign := false


## True when the level's picture has the crates and the sign (D131): nothing is drawn.
var painted := false


func _ready() -> void:
	queue_redraw()


## The level's picture has the crates and the sign (`world.backdrop`, D131).
func use_backdrop(_config: Dictionary) -> void:
	painted = true
	queue_redraw()


func _draw() -> void:
	if painted:
		return
	draw_rect(Rect2(Vector2(0.0, -PALLET_PX), Vector2(width_px, PALLET_PX)), PALLET)
	for x in [4.0, width_px / 2.0 - 3.0, width_px - 10.0]:
		draw_rect(Rect2(Vector2(x, -PALLET_PX), Vector2(6.0, PALLET_PX)), PALLET.darkened(0.3))
	var count := maxi(int(width_px / (CRATE.x + 2.0)), 1)
	var left := (width_px - float(count) * (CRATE.x + 2.0) + 2.0) / 2.0
	var base := -PALLET_PX
	for i in count:
		_crate(Rect2(Vector2(left + float(i) * (CRATE.x + 2.0), base - CRATE.y), CRATE), i)
	_crate(Rect2(Vector2(left + 6.0, base - CRATE.y - TOP_CRATE.y), TOP_CRATE), count)
	if warning_sign:
		_draw_sign(Vector2(width_px / 2.0, base - CRATE.y - TOP_CRATE.y - 60.0))


## One crate: planks, a darker frame and a cross brace.
func _crate(box: Rect2, shade: int) -> void:
	var wood := WOOD.darkened(0.07 * float(shade % 2))
	draw_rect(box, wood)
	for k in range(1, 3):
		var y := box.position.y + box.size.y * float(k) / 3.0
		draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), WOOD_DARK, 1.0)
	draw_rect(box, WOOD_DARK, false, 2.0)
	draw_line(box.position + Vector2(3.0, 3.0), box.end - Vector2(3.0, 3.0), WOOD_DARK, 2.0)


## «No open flame»: a flame under a red ring with a bar across.
func _draw_sign(at: Vector2) -> void:
	var r := 18.0
	draw_circle(at, r, SIGN_FIELD)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-6.0, 9.0), at + Vector2(-5.0, -1.0), at + Vector2(-1.0, -10.0),
		at + Vector2(1.0, -2.0), at + Vector2(4.0, -6.0), at + Vector2(6.0, 9.0)]), SIGN_MARK)
	draw_arc(at, r - 2.0, 0.0, TAU, 24, SIGN_RING, 4.0)
	var bar := Vector2.from_angle(deg_to_rad(-45.0)) * (r - 3.0)
	draw_line(at - bar, at + bar, SIGN_RING, 4.0)
