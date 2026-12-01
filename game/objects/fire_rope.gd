class_name FireRope
extends Node2D
## A recorded rope that holds something (level 03 «Нить», D177): the brake of
## a winch or the stop of a cage. A burning torch carried past its `light`
## end sets it burning, in normal time or under Shift (left of the head that
## is interference: the room branches). The fire runs along the rope from that
## end, `burn_seconds` (real seconds, like all fire) to the far end, and then
## the rope breaks: what it held lets go. Rain over the fire puts it out; the
## rope stays whole and can be lit again. Fire only goes on at the head, so
## under Shift the frames bring the fire back along the rope and a broken rope
## grows whole again.
##
## `points` is the rope in the parent's pixels (the node stays at the room's
## origin), from the end the torch lights to the far end.
##
## With `post_bottom_y` the lit end is a cleat on a post (level 03 v4, D236):
## a steel post down to that height, a signal-yellow cleat (D65: what the
## player uses is yellow) with the rope wound on it and a frayed fuse end
## sticking up, ringed by a faint pulse while it can be lit. Decoration only.
##
##
## A level can light it from an explosion instead of a torch (level 05, D238):
## `ignite_seconds` (world seconds, level settings) lights a whole rope on that
## world frame at the head, in every branch the same, and `ember_from` (an
## export, parent px) is where a burning scrap flies from to its lit end in
## the last `ember_seconds` before (decoration from world time, so under
## Shift it flies back). Rain puts the fire out and the rope stays whole, but
## the charred part stays black (`char`), so a rope put out halfway reads.
##
## Or from the crane's explosion (level 05 В1): `blast_path` names the
## `Collapse`, and a scrap flies from `ember_from` for `ember_seconds` after
## the explosion flares up and lights the rope at the head. Such a rope is out
## of the torch's reach (it holds the exit's gate: only the explosion opens it).
##
## State recorded: { "burn": int, "char": int } — burn: -1 whole, 0..burn
## ticks burning, at `burn_ticks` broken; char: how far it is black, ticks.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const ROPE_COLOR := Color("#d8c08f")
const CHAR_COLOR := Color("#2a2420")
const EMBER_COLOR := Color("#ff8a3d")
const FLAME_COLOR := Color("#ffc46b")
const CLEAT_COLOR := Color("#3a3c40")
## The rope's thickness and the height of its flame, pixels.
const ROPE_PX := 5.0
const FLAME_PX := 24.0
## The step of its twist marks, pixels.
const TWIST_PX := 7.0
## Signal yellow, as the lift's floor: the player lights this end.
const CLEAT_YELLOW := Color("#d9b400")
## Sheet P-03 (D258): the top of the cleat's horns, px below the knot.
const CLEAT_TOP_FROM_KNOT := 1.0

@export var object_id := "rope"
## The rope from the end the torch lights to the far end, in the parent's pixels.
@export var points := PackedVector2Array()
## Where the scrap that lights it flies from (with `ignite_seconds`); parent px.
@export var ember_from := Vector2.ZERO
## The post's foot under the lit end, parent's pixels; 0: a plain small cleat.
@export var post_bottom_y := 0.0
## The `Collapse` whose explosion lights it; empty: none.
@export var blast_path := NodePath()

var burn := -1
var char_ticks := 0
var burn_ticks := 180
## The world frame an explosion lights it on; -1 never.
var ignite_tick := -1
var ember_ticks := 30
var _reach := 24.0
var _per_second := 60.0
var _clock := 0
var _post: Node2D
var _post_material: ShaderMaterial
## The fire's own light while the rope burns (FlameDraw, D258).
var _flame_light: PointLight2D


func _init() -> void:
	var data: Dictionary = Content.objects().get("rope", {})
	_per_second = float(Content.time().get("physics_ticks_per_second", 60))
	burn_ticks = maxi(int(round(float(data.get("burn_seconds", 3)) * _per_second)), 1)
	_reach = float(data.get("reach_px", 24))


func _ready() -> void:
	# Over the ground's top faces and the decks it lies on, so it is never
	# hidden where it crosses a floor or an edge (D236).
	z_index = 1
	if post_bottom_y > 0.0:
		# The post stands behind the bridge and her: a child back at z 0.
		_post = Node2D.new()
		_post.name = "Post"
		_post.z_index = -1
		if _post_material != null:
			_post.material = _post_material
		_post.draw.connect(_draw_post)
		add_child(_post)
	add_to_group("temporal")
	add_to_group("world_clock")
	add_to_group("torch_lightable")
	_flame_light = FlameDraw.new_light(self)
	# The scrap flies from the explosion itself.
	var source := get_node_or_null(blast_path) if not blast_path.is_empty() else null
	if source != null and source.get("plan") is CollapsePlan:
		ember_from = (source.get("plan") as CollapsePlan).blast_at * WorldData.CELL


## Per-level settings: `burn_seconds` overrides objects.json for this rope.
func apply_settings(settings: Dictionary) -> void:
	if settings.has("burn_seconds"):
		burn_ticks = maxi(int(round(float(settings["burn_seconds"]) * _per_second)), 1)
	var world := Content.world_ticks_per_second(Content.time())
	if settings.has("ignite_seconds"):
		ignite_tick = maxi(int(round(float(settings["ignite_seconds"]) * world)), 0)
	if settings.has("ember_seconds"):
		ember_ticks = maxi(int(round(float(settings["ember_seconds"]) * world)), 1)


func capture_state() -> Dictionary:
	return {"burn": burn, "char": char_ticks}


func restore_state(state: Dictionary) -> void:
	burn = int(state["burn"])
	char_ticks = int(state.get("char", maxi(burn, 0)))
	queue_redraw()
	_shine()


func simulate_tick(tick: int) -> void:
	if tick == ignite_tick and is_whole():
		burn = 0
	if not blast_path.is_empty() and is_whole() and _blast_ticks() == ember_ticks:
		burn = 0
	if not is_burning():
		return
	if is_wet():
		burn = -1
	else:
		burn = mini(burn + 1, burn_ticks)
		char_ticks = maxi(char_ticks, burn)
	queue_redraw()


func on_time_direction_changed(_direction: int) -> void:
	pass


func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


func on_world_tick(tick: int, _recorded: bool) -> void:
	if tick != _clock:
		_clock = tick
		if is_burning() or is_ember_flying() or (post_bottom_y > 0.0 and is_whole()):
			queue_redraw()
		_shine()


## The flame's light follows the fire along the rope and flickers by world time.
func _shine() -> void:
	if _flame_light != null:
		FlameDraw.shine(_flame_light, fire_point() + Vector2(0.0, -10.0) if is_burning() else Vector2.ZERO,
			float(_clock) / _per_second, is_burning())


func is_whole() -> bool:
	return burn < 0


func is_burning() -> bool:
	return burn >= 0 and burn < burn_ticks


func is_broken() -> bool:
	return burn >= burn_ticks


## True while the scrap that lights it is in the air (decoration).
func is_ember_flying() -> bool:
	return _ember_fraction() >= 0.0


## How far the scrap has flown, 0 … 1; -1 while none flies.
func _ember_fraction() -> float:
	if not blast_path.is_empty():
		var age := _blast_ticks()
		return float(age) / float(ember_ticks) if age >= 0 and age < ember_ticks else -1.0
	if ignite_tick >= 0 and _clock >= ignite_tick - ember_ticks and _clock < ignite_tick:
		return float(_clock - (ignite_tick - ember_ticks)) / float(ember_ticks)
	return -1.0


## Ticks since the explosion of `blast_path`; -1 before it or without one.
func _blast_ticks() -> int:
	var source := get_node_or_null(blast_path) if is_inside_tree() else null
	return int(source.call("blast_ticks")) if source != null and source.has_method("blast_ticks") else -1


## 0 at the lit end, 1 at the far end: how far the rope is black.
func charred_fraction() -> float:
	return clampf(float(maxi(char_ticks, maxi(burn, 0))) / float(burn_ticks), 0.0, 1.0)


## 0 at the lit end, 1 at the far end: how far the fire has run.
func burnt_fraction() -> float:
	if burn < 0:
		return 0.0
	return clampf(float(burn) / float(burn_ticks), 0.0, 1.0)


## Where the fire is now, in the parent's pixels.
func fire_point() -> Vector2:
	return point_at(burnt_fraction())


## The point `fraction` of the way along the rope.
func point_at(fraction: float) -> Vector2:
	if points.size() < 2:
		return points[0] if points.size() == 1 else Vector2.ZERO
	var total := length()
	var want := clampf(fraction, 0.0, 1.0) * total
	for i in points.size() - 1:
		var part := points[i].distance_to(points[i + 1])
		if want <= part or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf(want / maxf(part, 0.001), 0.0, 1.0))
		want -= part
	return points[points.size() - 1]


func length() -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


## Where a torch's flame lights the rope: around its first end, global pixels.
func light_rect() -> Rect2:
	if points.is_empty():
		return Rect2()
	var at := to_global(points[0])
	return Rect2(at, Vector2.ZERO).grow(_reach)


## The state a burning torch writes; empty when the rope is not whole.
func torch_change() -> Dictionary:
	return {"burn": 0} if is_whole() and blast_path.is_empty() else {}


## True while rain covers the fire.
func is_wet() -> bool:
	if not is_inside_tree():
		return false
	var at := to_global(fire_point())
	for node in get_tree().get_nodes_in_group("water"):
		if node.has_method("water_global_rect"):
			var water: Rect2 = node.call("water_global_rect")
			if water.has_area() and water.has_point(at):
				return true
	return false


## Painted room (`world.backdrop`, D131): the cleat post takes the picture's
## light cones and haze while the live flame stays bright.
func use_backdrop(_config: Dictionary) -> void:
	queue_redraw()
	if _post != null:
		_post.queue_redraw()


func use_picture_light(light: ShaderMaterial) -> void:
	_post_material = light
	if _post != null:
		_post.material = light


func _draw() -> void:
	if points.size() < 2:
		return
	if post_bottom_y > points[0].y:
		_draw_cleat()
	else:
		draw_rect(Rect2(points[0] - Vector2(6.0, 4.0), Vector2(12.0, 8.0)), CLEAT_COLOR)
	if is_broken():
		# Two loose ends: a charred stub at the cleat, one lying/hanging at the far end.
		var stub := points[0].lerp(points[1], minf(20.0 / maxf(points[0].distance_to(points[1]), 1.0), 1.0))
		draw_line(points[0], stub, CHAR_COLOR, ROPE_PX)
		var last := points[points.size() - 1]
		var prev := points[points.size() - 2]
		var tail := last - prev
		var far_end := last + (Vector2(0.0, 14.0) if absf(tail.y) >= absf(tail.x) else Vector2(-signf(tail.x) * 16.0, 2.0))
		draw_line(last, far_end, CHAR_COLOR, ROPE_PX)
		return
	var burnt := charred_fraction() * length()
	var walked := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var part := a.distance_to(b)
		if burnt >= walked + part:
			draw_line(a, b, CHAR_COLOR, ROPE_PX)
		elif burnt > walked:
			var mid := a.lerp(b, (burnt - walked) / part)
			draw_line(a, mid, CHAR_COLOR, ROPE_PX)
			_draw_strand(mid, b)
		else:
			_draw_strand(a, b)
		walked += part
	if is_burning():
		# The flame flickers by world time: under Shift it runs back along the
		# rope with the recorded fire.
		var t := float(_clock) / _per_second
		var at := fire_point()
		draw_circle(at, 9.0, Color(EMBER_COLOR, 0.35))
		draw_circle(at, 5.0, EMBER_COLOR)
		FlameDraw.draw(self, at + Vector2(0.0, 2.0), FLAME_PX, 14.0, t)
	if is_ember_flying():
		# A burning scrap of the explosion on an arc to the lit end.
		var f := _ember_fraction()
		var from := ember_from
		var to := points[0]
		var arc := from.lerp(to, f) + Vector2(0.0, -4.0 * 90.0 * f * (1.0 - f))
		# A short trail behind it on the same arc.
		for k in 5:
			var g := maxf(f - float(k + 1) * 0.04, 0.0)
			var trail := from.lerp(to, g) + Vector2(0.0, -4.0 * 90.0 * g * (1.0 - g))
			draw_circle(trail, 6.0 - float(k), Color(EMBER_COLOR, 0.5 - float(k) * 0.08))
		draw_circle(arc, 12.0, Color(EMBER_COLOR, 0.3))
		draw_circle(arc, 8.0, EMBER_COLOR)
		draw_circle(arc, 4.0, FLAME_COLOR)


## The post under the cleat, drawn by the child behind the bridge and her.
func _draw_post() -> void:
	var knot := points[0]
	var cleat := ObjectLook.picture("rope_cleat")
	if cleat != null:
		# Sheet P-03 (D258): the yellow cleat on its post, its horns round the
		# knot, the foot plate on the floor.
		var w := float(cleat.get_width()) / ObjectLook.texel("rope_cleat")
		var top := knot.y + CLEAT_TOP_FROM_KNOT
		_post.draw_texture_rect(cleat, Rect2(Vector2(knot.x - w / 2.0, top), Vector2(w, post_bottom_y - top)), false)
		return
	_post.draw_rect(Rect2(Vector2(knot.x - 4.0, knot.y + 10.0), Vector2(8.0, post_bottom_y - knot.y - 10.0)), CLEAT_COLOR)


## The cleat on its post at the lit end (see above).
func _draw_cleat() -> void:
	var knot := points[0]
	var t := float(_clock) / _per_second
	if is_whole():
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		draw_circle(knot, 22.0 + 4.0 * pulse, Color(CLEAT_YELLOW, 0.06 + 0.08 * pulse))
	# The cleat: a yellow block on the post with two horns (the picture's, P-03).
	if ObjectLook.picture("rope_cleat") == null:
		draw_rect(Rect2(knot + Vector2(-7.0, 2.0), Vector2(14.0, 12.0)), CLEAT_YELLOW.darkened(0.2))
		draw_rect(Rect2(knot + Vector2(-15.0, 2.0), Vector2(30.0, 5.0)), CLEAT_YELLOW)
	var wound := CHAR_COLOR if is_broken() else ROPE_COLOR
	for i in 3:
		var y := knot.y + 6.0 + float(i) * 3.0
		draw_line(Vector2(knot.x - 8.0, y + 2.0), Vector2(knot.x + 8.0, y - 1.0), wound, 2.0)
	# The fuse: the rope's frayed end up from the knot.
	var fuse := CHAR_COLOR if not is_whole() else ROPE_COLOR
	var tip := knot + Vector2(-5.0, -14.0)
	draw_line(knot + Vector2(0.0, 2.0), tip, fuse, 3.0)
	draw_line(tip, tip + Vector2(-4.0, -4.0), fuse, 1.5)
	draw_line(tip, tip + Vector2(1.0, -6.0), fuse, 1.5)
	draw_line(tip, tip + Vector2(4.0, -3.0), fuse, 1.5)


## A whole piece of rope from `a` to `b`: a dark edge, the hemp, and slanted
## twist marks, so it reads as rope against brick and concrete.
func _draw_strand(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, CHAR_COLOR, ROPE_PX + 2.0)
	draw_line(a, b, ROPE_COLOR, ROPE_PX)
	var part := a.distance_to(b)
	if part < TWIST_PX:
		return
	var along := (b - a) / part
	var across := Vector2(-along.y, along.x) * (ROPE_PX / 2.0)
	var mark := ROPE_COLOR.darkened(0.35)
	var d := TWIST_PX / 2.0
	while d < part:
		var at := a + along * d
		draw_line(at - across - along * 1.5, at + across + along * 1.5, mark, 1.0)
		d += TWIST_PX
