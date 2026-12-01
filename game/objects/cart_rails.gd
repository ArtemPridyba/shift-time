class_name CartRails
extends Node2D
## The rails of the recorded carts of level 10 «Partner» v3 (card
## docs/levels/05.md; С8 session 3): a `RailTrack` whose segments are laid
## downhill from their start (`CartRoll`), each a line of the cart's middle
## over the rails, ending at a buffer. Not recorded: it only holds the track
## and draws it.
##
## `fork`: the cradle UP, where two segments start at one point. Switch H (a
## `Lever`, `switch`) tilts it: off — `main` (to the pan), on — `side` (into
## the dead end of the store).
##
## Data: `segments` as in `RailTrack.from_data`, in room px.

const RAIL_COLOR := Color("#5a6068")
const RAIL_TOP := Color("#8a9199")
const SLEEPER_COLOR := Color("#2e2620")
const BUFFER_COLOR := Color("#d9b400")
const SLEEPER_STEP := 24.0

@export var object_id := "rails"
@export var segments: Array = []
## { "main": id, "side": id, "switch": lever object_id } or empty.
@export var fork: Dictionary = {}
## How far below a segment's line the rails lie (the cart's wheels), px.
@export var rail_drop := 0.0

var track: RailTrack
var _thrown := false
var _glow: SwitchGlow


func _ready() -> void:
	track = RailTrack.from_data(segments)
	if not track.problems().is_empty():
		push_error("CartRails %s: %s" % [object_id, ", ".join(track.problems())])
	if not fork.is_empty():
		# The way switch H sends a cart glows from the cradle (D281), unshaded:
		# it reads in the dark like the board.
		_glow = SwitchGlow.new()
		_glow.name = "SwitchGlow"
		_glow.rails = self
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_glow.material = unshaded
		add_child(_glow)


func _process(_delta: float) -> void:
	if _glow != null and fork_thrown() != _thrown:
		_thrown = fork_thrown()
		_glow.queue_redraw()


## The segment a cart leaves the cradle on now (`fork` main or side), "" without a fork.
func chosen_way() -> String:
	if fork.is_empty():
		return ""
	return str(fork.get("side" if fork_thrown() else "main", ""))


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
			draw_line(at + Vector2(-6.0, 2.0), at + Vector2(6.0, 2.0), SLEEPER_COLOR, 4.0)
			d += SLEEPER_STEP
		var line := PackedVector2Array()
		var top_line := PackedVector2Array()
		for p in pts:
			var at := p + Vector2(0.0, rail_drop)
			line.append(at)
			top_line.append(at + Vector2(0.0, -1.5))
		draw_polyline(line, RAIL_COLOR, 4.0)
		draw_polyline(top_line, RAIL_TOP, 1.5)
		var end: Dictionary = track.end_of(id)
		if str(end.get("kind", "")) == RailTrack.END_STOP and str(end.get("stop", "")) == RailTrack.STOP_DEAD_END:
			var last := pts[pts.size() - 1] + Vector2(0.0, rail_drop)
			var dir := track.direction_at(id, length)
			draw_rect(Rect2(last + dir * 64.0 + Vector2(-6.0, -28.0), Vector2(12.0, 28.0)), BUFFER_COLOR)


## The glow along the chosen way from the fork: a bright band over the rails
## for `switch_glow_px` and an arrow at its end, in the colour of the switch.
class SwitchGlow:
	extends Node2D

	var rails: CartRails

	func _draw() -> void:
		var way := rails.chosen_way()
		if way.is_empty() or rails.track == null or not way in rails.track.ids():
			return
		var colour := PartnerLook.colour("switch")
		var reach := minf(PartnerLook.number("switch_glow_px", 260.0), rails.track.length(way))
		var line := PackedVector2Array()
		var d := 0.0
		while d < reach:
			line.append(rails.track.point_at(way, d) + Vector2(0.0, rails.rail_drop))
			d += 16.0
		var end := rails.track.point_at(way, reach) + Vector2(0.0, rails.rail_drop)
		line.append(end)
		draw_polyline(line, Color(colour, 0.25), 14.0)
		draw_polyline(line, Color(colour, 0.85), 4.0)
		var dir := rails.track.direction_at(way, reach)
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([end + dir * 18.0, end + side * 10.0, end - side * 10.0]), Color(colour, 0.9))
