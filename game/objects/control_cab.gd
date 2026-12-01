class_name ControlCab
extends Node2D
## The crane's cab in level 10 v3 (D277): a small booth hung from the roof by
## two rods next to the cradle UP, with the controls in it — lever T of the
## crane, switch H and plate D2 at its back wall. Its floor is one cell over
## the hall's: she steps up into it on purpose, carts roll under it into the
## dead end, and no way across the hall passes over plate D2.
##
## Only the floor is solid (one way, she jumps up through it); the rods, the
## roof, the posts and the window are the blockout look. Nothing is recorded.
##
## The node stays at the origin; `box` is the booth in room pixels, its floor
## on `box.end.y`.

const IRON := Color("#2e3034")
const IRON_EDGE := Color("#4a4e55")
const GLASS := Color(0.55, 0.65, 0.72, 0.12)
## The floor slab's thickness and the posts' width, px.
const FLOOR_PX := 12.0
const POST_PX := 8.0

## The booth: from its roof down to its floor, room px.
@export var box := Rect2()
## Where the rods it hangs on go up to (the roof truss), room px.
@export var hangers_to := 0.0


func _ready() -> void:
	var body := StaticBody2D.new()
	body.name = "CabFloor"
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(box.size.x, FLOOR_PX)
	shape.shape = rect
	shape.one_way_collision = true
	shape.position = Vector2(box.get_center().x, box.end.y + FLOOR_PX / 2.0)
	body.add_child(shape)
	add_child(body)
	queue_redraw()


## The cab's floor top, room px (where she stands, and its levers and plate).
func floor_y() -> float:
	return box.end.y


func _draw() -> void:
	if not box.has_area():
		return
	var left := box.position.x
	var right := box.end.x
	# The rods up to the roof truss.
	for x: float in [left + 14.0, right - 14.0]:
		draw_line(Vector2(x, hangers_to), Vector2(x, box.position.y), IRON_EDGE, 4.0)
	# The window along its back, the roof, the posts and the floor.
	draw_rect(Rect2(left, box.position.y, box.size.x, box.size.y), GLASS)
	draw_rect(Rect2(left, box.position.y, box.size.x, 10.0), IRON)
	draw_rect(Rect2(left, box.position.y, box.size.x, 10.0), IRON_EDGE, false, 2.0)
	draw_rect(Rect2(left, box.position.y, POST_PX, box.size.y), IRON)
	draw_rect(Rect2(right - POST_PX, box.position.y, POST_PX, box.size.y * 0.45), IRON)
	draw_rect(Rect2(left, box.end.y, box.size.x, FLOOR_PX), IRON)
	draw_rect(Rect2(left, box.end.y, box.size.x, FLOOR_PX), IRON_EDGE, false, 2.0)
