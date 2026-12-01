class_name Rails
extends Node2D
## The rails of level 04 (D168): the segments of `RailTrack` as data, drawn as
## a rail on a riveted girder over the pit (D234), on trestles that never cross
## a lower track, with buffer stops on the girder at the dead ends and the
## hoist's I-beam under the walkway. Decoration and data only: nothing here is recorded and nothing
## collides. The cart (`Minecart`) reads `track()`.

const BUFFER_COLOR := Color("#b8352a")
const BUFFER_STRIPE := Color("#e8e0d0")
## The girder under the rail, the trestles and the buffers, in pixels.
const GIRDER_PX := 14.0
const POST_PX := 10.0
const POST_STEP := 192.0
const POST_GAP := 96.0
const RIVET_STEP := 24.0
## Visual overhang past the rail end where the cart's nose meets the buffer.
const BUFFER_PAST := 54.0

## The segments, in the format of `RailTrack.from_data`, in the parent's pixels.
@export var segments: Array = []
## The y of the hoist line the hooked cart hangs from (its wheels), and how far
## up from there its rail runs.
@export var hoist_y := 0.0
@export var hoist_rail_y := 0.0
## The x the hoist line runs between.
@export var hoist_from_x := 0.0
@export var hoist_to_x := 0.0
## Trestles reach down to this y.
@export var ground_y := 0.0

var _track: RailTrack
## Pictures of sheet P-04 in a painted room (level 04), or null: drawn by code.
var _kit := {}


func track() -> RailTrack:
	if _track == null:
		_track = RailTrack.from_data(segments)
	return _track


func _ready() -> void:
	z_index = -2
	for name: String in ["rail_girder", "trestle_post", "hoist_beam", "column", "pipe_wall", "switch_box"]:
		_kit[name] = ObjectLook.painted_picture(self, name)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	queue_redraw()


func _draw() -> void:
	var mech := ObjectLook.mech()
	var iron := Color(str(mech.get("iron", "#4c4c53")))
	var light := Color(str(mech.get("iron_light", "#6c6c72")))
	var shadow := Color(str(mech.get("iron_shadow", "#35353a")))
	var outline := Color(str(mech.get("outline", "#1c1c20")))
	var rails := track()
	# The hoist's I-beam under the walkway.
	if hoist_to_x > hoist_from_x:
		var beam := Rect2(Vector2(hoist_from_x, hoist_rail_y - 6.0), Vector2(hoist_to_x - hoist_from_x, 12.0))
		var picture: Texture2D = _kit.get("hoist_beam")
		if picture != null:
			KitTextures.draw_across(self, picture, beam.grow(2.0))
		else:
			draw_rect(beam.grow(2.0), outline)
			draw_rect(beam, shadow)
			draw_rect(Rect2(beam.position, Vector2(beam.size.x, 3.0)), light)
	# Trestles first, behind the girders: one post per place, never through a
	# track below it (the main line over the dead ends stands on fewer posts).
	for post: Vector2 in _posts(rails):
		var r := Rect2(Vector2(post.x - POST_PX / 2.0, post.y + GIRDER_PX), Vector2(POST_PX, ground_y - post.y - GIRDER_PX))
		var picture: Texture2D = _kit.get("trestle_post")
		if picture != null:
			KitTextures.draw_down(self, picture, r.grow_individual(1.0, 0.0, 1.0, 0.0))
			continue
		draw_rect(r.grow(2.0), outline)
		draw_rect(r, shadow)
		draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), iron)
		draw_rect(Rect2(Vector2(post.x - POST_PX, post.y + GIRDER_PX - 2.0), Vector2(POST_PX * 2.0, 6.0)), iron)
	for id: String in rails.ids():
		var pts := rails.points(id).duplicate()   # the track's own points stay as they are
		var end := rails.end_of(id)
		var stop := str(end.get("kind", "")) == RailTrack.END_STOP
		var buffer := Vector2.INF
		if stop:
			var last := pts[pts.size() - 1]
			var back := (pts[pts.size() - 2] - last).normalized()
			# The buffer stands a little past the end, where the cart's nose
			# stops; the girder runs on to it.
			buffer = last - back * BUFFER_PAST
			pts.append(buffer)
		# A riveted girder under the rail, the rail on its top.
		var picture: Texture2D = _kit.get("rail_girder")
		if picture != null:
			# The rail on its riveted girder of sheet P-04, along every piece of
			# the track, the rail's top on the track line.
			for k in range(1, pts.size()):
				var along := pts[k] - pts[k - 1]
				draw_set_transform(pts[k - 1], along.angle(), Vector2.ONE)
				KitTextures.draw_across(self, picture, Rect2(-1.0, -3.0, along.length() + 2.0, GIRDER_PX + 4.0))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if buffer != Vector2.INF:
				_buffer_iron(buffer, iron, light, shadow, outline)
			continue
		var girder := PackedVector2Array()
		for one in pts:
			girder.append(one + Vector2(0.0, GIRDER_PX / 2.0))
		draw_polyline(girder, outline, GIRDER_PX + 4.0)
		draw_polyline(girder, iron, GIRDER_PX)
		draw_polyline(pts, light, 4.0)
		var length := 0.0
		for k in range(1, pts.size()):
			length += pts[k - 1].distance_to(pts[k])
		var d := RIVET_STEP / 2.0
		while d < length:
			draw_circle(_along(pts, d) + Vector2(0.0, GIRDER_PX / 2.0 + 1.0), 1.6, shadow)
			d += RIVET_STEP
		if buffer != Vector2.INF:
			_buffer(buffer, iron, outline)


## The buffer stop at the end of a dead end: an iron frame on the girder with
## a striped beam where the cart's nose hits.
func _buffer(at: Vector2, iron: Color, outline: Color) -> void:
	var frame := Rect2(at + Vector2(-8.0, -40.0), Vector2(16.0, 40.0))
	draw_rect(frame.grow(2.0), outline)
	draw_rect(frame, iron)
	var beam := Rect2(at + Vector2(-16.0, -34.0), Vector2(32.0, 14.0))
	draw_rect(beam.grow(2.0), outline)
	draw_rect(beam, BUFFER_COLOR)
	for k in 3:
		var x := beam.position.x + 4.0 + k * 10.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, beam.end.y), Vector2(x + 4.0, beam.end.y),
				Vector2(x + 8.0, beam.position.y), Vector2(x + 4.0, beam.position.y)]), BUFFER_STRIPE)


## The buffer stop in a painted room (level 04): assembled from rusted cast-iron
## kit pieces (column upright, switch box bumper block and pipe flange pad) so
## it blends with the painted hall without flat code rectangles or bright stripes.
func _buffer_iron(at: Vector2, iron: Color, light: Color, shadow: Color, outline: Color) -> void:
	var post: Texture2D = _kit.get("column")
	var block: Texture2D = _kit.get("switch_box")
	var pad: Texture2D = _kit.get("pipe_wall")
	var tint := Color(0.82, 0.78, 0.74)
	if post != null and block != null:
		KitTextures.draw_down(self, post, Rect2(at + Vector2(-7.0, -36.0), Vector2(14.0, 38.0)), tint)
		draw_texture_rect(block, Rect2(at + Vector2(-11.0, -34.0), Vector2(22.0, 22.0)), false, tint)
		if pad != null:
			draw_texture_rect(pad, Rect2(at + Vector2(9.0, -34.0), Vector2(9.0, 22.0)), false, tint)
		return
	var frame := Rect2(at + Vector2(-8.0, -40.0), Vector2(16.0, 40.0))
	draw_rect(frame.grow(2.0), outline)
	draw_rect(frame, shadow)
	draw_rect(Rect2(frame.position, Vector2(3.0, frame.size.y)), iron)
	var beam := Rect2(at + Vector2(-16.0, -34.0), Vector2(32.0, 14.0))
	draw_rect(beam.grow(2.0), outline)
	draw_rect(beam, iron)
	draw_rect(Rect2(beam.position, Vector2(beam.size.x, 3.0)), light)
	for x: float in [beam.position.x + 4.0, beam.end.x - 4.0]:
		draw_circle(Vector2(x, beam.get_center().y + 1.0), 1.5, outline)


## Where the trestles stand: every POST_STEP along each segment, the lowest
## track first; a post is left out near another one, over a lower track, or
## over the solid tunnel floor left of the pit (`hoist_from_x`).
func _posts(rails: RailTrack) -> Array[Vector2]:
	var candidates: Array[Vector2] = []
	for id: String in rails.ids():
		var pts := rails.points(id)
		var length := rails.length(id)
		var d := 0.0
		while d <= length:
			candidates.append(rails.point_at(id, d))
			d += POST_STEP
		candidates.append(pts[pts.size() - 1])
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	var posts: Array[Vector2] = []
	for c in candidates:
		if c.y >= ground_y:
			continue
		if hoist_from_x > 0.0 and c.x < hoist_from_x:
			continue
		var free := true
		for p in posts:
			if absf(p.x - c.x) < POST_GAP:
				free = false
				break
		if free and not _track_below(rails, c):
			posts.append(c)
	return posts


## True when another track runs under `at` (its post would cross it).
func _track_below(rails: RailTrack, at: Vector2) -> bool:
	for id: String in rails.ids():
		var pts := rails.points(id)
		for k in range(1, pts.size()):
			var a := pts[k - 1]
			var b := pts[k]
			if is_equal_approx(a.x, b.x) or at.x < minf(a.x, b.x) or at.x > maxf(a.x, b.x):
				continue
			var y := lerpf(a.y, b.y, (at.x - a.x) / (b.x - a.x))
			if y > at.y + GIRDER_PX * 2.0:
				return true
	return false


func _along(pts: PackedVector2Array, d: float) -> Vector2:
	for k in range(1, pts.size()):
		var step := pts[k - 1].distance_to(pts[k])
		if d <= step:
			return pts[k - 1].lerp(pts[k], d / maxf(step, 0.001))
		d -= step
	return pts[pts.size() - 1]
