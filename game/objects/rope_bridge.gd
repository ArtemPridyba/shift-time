class_name RopeBridge
extends CounterweightCage
## A steel bridge over a pit, hung on a rope (level 05, D238). While its rope
## (`rope_id`, a `FireRope`) holds, the deck spans the pit; once the rope has
## burnt through, the deck drops `travel_px` (negative: down) in
## `rise_seconds` and is gone. Under Shift the frames bring it back up and
## the rope grows whole. The rules are a counterweight cage's run the other
## way (`CounterweightCage`); only the look differs.
##
## State recorded: { "rise": int } — -1 while the rope holds, else the ticks
## since it broke.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const DECK_COLOR := Color("#4a4c50")
const TOP_COLOR := Color("#7a7c80")
const RAIL_COLOR := Color("#2e3034")


func _draw() -> void:
	var half := width / 2.0
	var deck := float(Content.objects().get("cage", {}).get("floor_px", 20))
	draw_rect(Rect2(Vector2(-half, 0.0), Vector2(width, deck)), DECK_COLOR)
	draw_line(Vector2(-half, 1.0), Vector2(half, 1.0), TOP_COLOR, 2.0)
	# A handrail on posts behind her.
	draw_line(Vector2(-half, -40.0), Vector2(half, -40.0), RAIL_COLOR, 3.0)
	var posts := maxi(int(width / 96.0), 1)
	for k in posts + 1:
		var x := -half + width * float(k) / float(posts)
		draw_line(Vector2(x, 0.0), Vector2(x, -40.0), RAIL_COLOR, 3.0)
