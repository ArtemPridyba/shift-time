class_name PartnerMarks
extends Node2D
## How her recorded work shows in level 10 v3 (card docs/levels/05_new.md,
## «Напарница видна»): a lever, a plate, the crane's lever T or a cart's brake
## that changes by itself while the room replays or rewinds (the cursor left
## of the head) flashes a spark of the time colour; a plate held down in the
## recorded past by her, not by a cart and not by her now, shows a glowing
## boot print. Only the look: it reads the parts by their ids
## (`watch`: {"id", "key", optional "unless"}: a change of `key` sparks unless
## the state has `unless` set, so the crane's own trip in the prologue does not)
## and the room's clock (`room_time_path`), and records nothing.

## The room's `RoomTime`, a sibling.
@export var room_time_path := NodePath("../RoomTime")
## The player, a sibling: a plate under her now shows no print.
@export var player_path := NodePath("../Player")
## What to watch: [{"id": "U", "key": "on"}, …] from the level's entry.
@export var watch: Array = []

var _last := {}
## Sparks now: [{"at": Vector2, "left": float}].
var _sparks: Array = []
## Plates with a print now: their top rects.
var _prints: Array = []
var _spark_seconds := 0.6
var _spark_px := 46.0
var _print_alpha := 0.8
var _colour := Color.WHITE
var _glow_alpha := 0.75
var _clock := 0.0


func _ready() -> void:
	var data := Content.objects().get("partner_look", {}) as Dictionary
	_spark_seconds = float(data.get("spark_seconds", 0.6))
	_spark_px = float(data.get("spark_px", 46.0))
	_print_alpha = float(data.get("print_alpha", 0.8))
	_glow_alpha = float(data.get("plate_glow_alpha", 0.75))
	_colour = Content.time_colour()
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	z_index = 20


## Whether the room shows its recorded past now (the cursor left of the head).
func in_past() -> bool:
	var room_time := get_node_or_null(room_time_path) as RoomTime
	return room_time != null and room_time.world != null and not room_time.world.timeline.at_head()


## The sparks burning now, for tests: their places.
func spark_places() -> Array:
	return _sparks.map(func(s: Dictionary) -> Vector2: return s["at"])


## The plates showing a print now, for tests: their ids.
func printed() -> Array:
	return _prints.map(func(p: Dictionary) -> String: return p["id"])


func _process(delta: float) -> void:
	_clock += delta
	var past := in_past()
	var player := get_node_or_null(player_path)
	var her := Rect2()
	if player != null and player.has_method("body_rect"):
		her = player.call("body_rect")
	_prints.clear()
	for entry: Dictionary in watch:
		var id := str(entry.get("id", ""))
		var node := _find(id)
		if node == null:
			continue
		var state: Dictionary = node.call("capture_state")
		var key := str(entry.get("key", ""))
		var value: Variant = state.get(key)
		if _last.has(id) and _last[id] != value and past:
			var unless := str(entry.get("unless", ""))
			var own := node is WeightPlate and (node as WeightPlate).pressed_by_weight()
			if not own and (unless.is_empty() or not bool(state.get(unless, false))):
				_sparks.append({"at": _spark_point(node), "left": _spark_seconds})
		_last[id] = value
		if past and node is WeightPlate:
			var plate := node as WeightPlate
			if plate.pressed and not plate.pressed_by_weight() and not plate.stands_on(her):
				_prints.append({"id": id, "rect": plate.top_rect()})
	for spark: Dictionary in _sparks:
		spark["left"] = float(spark["left"]) - delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["left"]) > 0.0)
	queue_redraw()


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group("temporal"):
		if room.is_ancestor_of(node) and str(node.get("object_id")) == id:
			return node
	return null


func _spark_point(node: Node) -> Vector2:
	var lever: Variant = node.get("lever_point")
	if lever is Vector2 and lever != Vector2.ZERO:
		return lever + Vector2(0.0, -24.0)
	if node is WeightPlate:
		return (node as WeightPlate).top_rect().get_center()
	return (node as Node2D).position + Vector2(0.0, -24.0)


func _draw() -> void:
	for spark: Dictionary in _sparks:
		var f := float(spark["left"]) / _spark_seconds
		var at: Vector2 = spark["at"]
		var reach := _spark_px * (1.2 - f) * 0.5
		var colour := Color(_colour, f)
		draw_circle(at, 5.0 + 6.0 * f, colour)
		for i in 6:
			var dir := Vector2.from_angle(float(i) * TAU / 6.0 + 0.4)
			draw_line(at + dir * reach * 0.4, at + dir * reach, colour, 2.0)
	for plate: Dictionary in _prints:
		var top: Rect2 = plate["rect"]
		# The plate glows all the while her recorded self stands on it (D281):
		# a halo round it, breathing slowly, and a beam up where she stands.
		var breath := 0.8 + 0.2 * sin(_clock * 4.0)
		var halo := top.grow_individual(8.0, 10.0, 8.0, 14.0)
		draw_rect(halo, Color(_colour, _glow_alpha * 0.3 * breath))
		draw_rect(halo, Color(_colour, _glow_alpha * breath), false, 3.0)
		var beam := Rect2(top.position.x, top.position.y - 60.0, top.size.x, 60.0)
		for k in 6:
			var band := Rect2(beam.position.x, beam.end.y - float(k + 1) * 10.0, beam.size.x, 10.0)
			draw_rect(band, Color(_colour, _glow_alpha * 0.12 * breath * (1.0 - float(k) / 6.0)))
		var colour := Color(_colour, _print_alpha)
		# The sole and the heel of a boot, toes towards the plate's middle.
		var at := top.get_center() + Vector2(-10.0, -2.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-12, 0), at + Vector2(14, -1), at + Vector2(18, 2), at + Vector2(14, 4), at + Vector2(-12, 4)]), colour)
		draw_rect(Rect2(at + Vector2(22, -1), Vector2(10, 5)), colour)
