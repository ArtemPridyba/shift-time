class_name CartRails
extends Node2D
## The rails of the recorded carts of level 10 «Partner» v3 (card
## docs/levels/05_new.md; С8 session 3): a `RailTrack` whose segments are laid
## downhill from their start (`CartRoll`), each a line of the cart's middle
## over the rails, ending at a buffer. Not recorded: it only holds the track
## and draws it.
##
## `fork`: the cradle UP, where two segments start at one point. Switch H (a
## `Lever`, `switch`) tilts it: off — `main` (to the pan), on — `side` (into
## the dead end of the store).
##
## Data: `segments` as in `RailTrack.from_data`, in room px.

const RAIL_COLOR := Color("#8a8f96")
const SLEEPER_COLOR := Color("#4a3a2c")
const BUFFER_COLOR := Color("#d9b400")
const SLEEPER_STEP := 24.0

@export var object_id := "rails"
@export var segments: Array = []
## { "main": id, "side": id, "switch": lever object_id } or empty.
@export var fork: Dictionary = {}
## How far below a segment's line the rails lie (the cart's wheels), px.
@export var rail_drop := 0.0

var track: RailTrack


func _ready() -> void:
	track = RailTrack.from_data(segments)
	if not track.problems().is_empty():
		push_error("CartRails %s: %s" % [object_id, ", ".join(track.problems())])


## Switch H is thrown: the cradle tips the cart into the dead end.
func fork_thrown() -> bool:
	if fork.is_empty():
		return false
	var lever := _find(str(fork.get("switch", "")))
	return lever != null and bool(lever.get("on"))


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
	return null


func _draw() -> void:
	if track == null:
		return
	for id: String in track.ids():
		var pts := track.points(id)
		var length := track.length(id)
		var d := 0.0
		while d <= length:
			var at := track.point_at(id, d) + Vector2(0.0, rail_drop)
			draw_line(at + Vector2(-5.0, 2.0), at + Vector2(5.0, 6.0), SLEEPER_COLOR, 6.0)
			d += SLEEPER_STEP
		var line := PackedVector2Array()
		for p in pts:
			line.append(p + Vector2(0.0, rail_drop))
		draw_polyline(line, RAIL_COLOR, 4.0)
		var end: Dictionary = track.end_of(id)
		if str(end.get("kind", "")) == RailTrack.END_STOP and str(end.get("stop", "")) == RailTrack.STOP_DEAD_END:
			var last := pts[pts.size() - 1] + Vector2(0.0, rail_drop)
			var dir := track.direction_at(id, length)
			draw_rect(Rect2(last + dir * 64.0 + Vector2(-6.0, -28.0), Vector2(12.0, 28.0)), BUFFER_COLOR)
