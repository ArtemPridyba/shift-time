class_name WaterFloat
extends AnimatableBody2D
## A platform that floats on its parent `Water`. It has no state of its own:
## the tank puts it on the surface from the level, so it rises and sinks with
## the water both ways and never drifts from it. Place it as a child of the
## water at the x it should keep; the y is set by the water.
## With `sync_to_physics` the player rides it like a moving platform.

const BODY_COLOR := Color("#6b717a")
const ACCENT_COLOR := Color("#7FE8FF")


## The float's width in px; 0 keeps the scene's shape (192 px). A level sets
## it for a float of another width (level 09: the bridge is four cells); the
## float then gets a shape of its own, the scene's shape stays shared.
@export var width := 0.0


func _init() -> void:
	sync_to_physics = true


func _ready() -> void:
	# Drawn before its tank: the water covers the hull under the surface, so
	# the float sits a little in the water, by the draft (C6, Boris 29.11).
	show_behind_parent = true
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if width > 0.0 and shape != null and shape.shape is RectangleShape2D:
		var own := RectangleShape2D.new()
		own.size = Vector2(width, (shape.shape as RectangleShape2D).size.y)
		shape.shape = own


func body_size() -> Vector2:
	var size := Vector2(192, 32)
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null and shape.shape is RectangleShape2D:
		size = (shape.shape as RectangleShape2D).size
	if width > 0.0:
		size.x = width
	return size


func _draw() -> void:
	var size := body_size()
	if _draw_kit(size):
		return
	draw_rect(Rect2(-size / 2.0, size), BODY_COLOR)
	draw_rect(Rect2(Vector2(-size.x / 2.0 + 8.0, -size.y / 2.0), Vector2(size.x - 16.0, 6.0)), ACCENT_COLOR)


## The yellow pontoon of the P-09 sheet (task C6): of the two, the one whose
## shape is nearest the body's; its deck on the body's top, its guide shoes
## `shoe_px` past either end. False without the pictures.
func _draw_kit(size: Vector2) -> bool:
	var best: Texture2D = null
	var best_d := INF
	for name: String in ["float_bridge", "float_lift"]:
		var picture := ObjectLook.picture(name)
		if picture == null:
			return false
		var d := absf(log(float(picture.get_width()) / float(picture.get_height())) - log(size.x / maxf(size.y, 1.0)))
		if d < best_d:
			best_d = d
			best = picture
	var shoe := ObjectLook.number(ObjectLook.of("float"), "shoe_px", 4.0)
	var w := size.x + 2.0 * shoe
	var h := w * float(best.get_height()) / float(best.get_width())
	draw_texture_rect(best, Rect2(Vector2(-w / 2.0, -size.y / 2.0), Vector2(w, h)), false)
	return true
