class_name BurningCrate
extends FireRope
## A crate of wood shavings that a torch sets burning (level 03 «Нить» v4,
## D235): a `FireRope` with the look of a crate. A burning torch carried past
## its top lights it, in normal time or under Shift (left of the head that is
## interference, so the replay sets it burning again by itself); it burns
## `burn_seconds` (the level's `crate` entry) and is then charred; rain over
## it puts it out and it can be lit again. Its fire is what the fire detector
## sees in the replay: the rain comes for a fire the player can see.
##
## The node stays at the room's origin like a rope; `foot` is the crate's
## bottom middle on the floor, `size` the crate. `points` are set from them:
## the lit end at the shavings on top, the fire sinking into the crate.

const WOOD := Color("#7a5a3a")
const WOOD_DARK := Color("#4a3624")
const SHAVINGS := Color("#d8c08a")

@export var foot := Vector2.ZERO
@export var size := Vector2(40.0, 36.0)


func _ready() -> void:
	points = PackedVector2Array([foot + Vector2(0.0, -size.y - 4.0), foot + Vector2(0.0, -size.y * 0.4)])
	super()
	# A crate stands among the others and behind her, unlike a rope.
	z_index = 0


func _draw() -> void:
	var box := Rect2(foot + Vector2(-size.x / 2.0, -size.y), size)
	var charred := is_broken()
	var wood := CHAR_COLOR if charred else WOOD
	draw_rect(box, wood)
	for k in range(1, 3):
		var y := box.position.y + box.size.y * float(k) / 3.0
		draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), WOOD_DARK, 1.0)
	draw_rect(box, WOOD_DARK, false, 2.0)
	if not charred:
		# Shavings over the rim: what catches.
		var top := box.position.y
		for i in 7:
			var x := box.position.x + 4.0 + float(i) * (box.size.x - 8.0) / 6.0
			var h := 5.0 + float((i * 5) % 4)
			draw_line(Vector2(x, top + 2.0), Vector2(x + float(i % 3) - 1.0, top - h), SHAVINGS, 2.0)
	if is_burning():
		var t := float(_clock) / _per_second
		for i in 3:
			var x := box.position.x + box.size.x * (0.25 + 0.25 * float(i))
			var h := 22.0 + sin(t * (11.0 + float(i) * 3.0)) * 6.0
			var base := box.position.y + 6.0
			draw_colored_polygon(PackedVector2Array([Vector2(x - 8.0, base), Vector2(x + sin(t * 9.0 + float(i)) * 3.0, base - h), Vector2(x + 8.0, base)]), FLAME_COLOR)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 4.0, base), Vector2(x, base - h * 0.55), Vector2(x + 4.0, base)]), EMBER_COLOR)
