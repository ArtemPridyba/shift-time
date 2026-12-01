class_name WinchRamp
extends AnimatableBody2D
## A recorded board on a hinge, raised and lowered by a winch (level 03
## «Нить», D177). The winch plays a schedule once: `keys` from the level's
## entry (`objects.<id>.keys`), pairs [world seconds, pose], the board turning
## smoothly between them. Poses: "flat" lies across the pit as a bridge,
## "slope" leads up to the mezzanine (its tip on the mezzanine's edge),
## "up" stands upright and closes the way.
##
## The winch's brake hangs on a rope (`brake_id`, a `FireRope`). Once the rope
## has burnt through, the brake's pawl drops into the drum: the board stays at
## the angle it has now, in every frame after. Under Shift the frames bring the
## board back as it was recorded; a rope lit in the past locks the board in the
## new branch (rule «A»: before the lock the board replays what was recorded).
##
## The node sits on the hinge; the board runs along its local +x for
## `length_px`, its top face on the local x axis and the wood below it. With
## `sync_to_physics` it carries the player who stands on it, both ways.
##
## State recorded: { "clock": world ticks of the schedule played, "locked": bool }
##
## Temporal object contract: docs/architecture.md, section 4.1.

const BOARD_COLOR := Color("#9a7550")
const RAIL_COLOR := Color("#3b3632")
const RUNG_COLOR := Color("#c39a68")
const CHAIN_COLOR := Color("#4a4e54")
const DRUM_COLOR := Color("#2e3136")
const PAWL_COLOR := Color("#d9b400")
const POSES := ["flat", "slope", "up"]
## Sheet P-03 (D258), measured on the cut pictures in room px: the board's body
## is BOARD_BODY_PX long from BOARD_FROM (its top face at y 0, the hinge eye
## left of it), the whole picture BOARD_SIZE; the drum's hole is at WINCH_HOLE
## of the winch body; a pulley's axle at FORK_AXLE down its fork.
const BOARD_FROM := Vector2(-16.0, -1.0)
const BOARD_SIZE := Vector2(402.0, 29.0)
const BOARD_BODY_PX := 374.0
const WINCH_HOLE := Vector2(0.426, 0.461)
const DRUM_PX := 50.0
const PULLEY_PX := 26.0
const FORK_AXLE := 0.8

@export var object_id := "ramp"
@export var length_px := 373.0
## The rope that holds the winch's brake open.
@export var brake_id := "brake"
## The board's angle above the horizon (degrees) for each pose.
@export var slope_deg := 31.0
@export var up_deg := 90.0
## The pulley under the roof the chain runs over and the winch's drum, in the
## parent's pixels (decoration).
@export var pulley := Vector2.ZERO
@export var drum := Vector2.ZERO

var clock := 0
var locked := false
## The schedule in world ticks: [[tick, elevation degrees], ...], rising ticks.
var _keys: Array = [[0, 0.0]]
var _thickness := 14.0
var _carry_margin := 8.0
var _brake: Node = null


func _init() -> void:
	sync_to_physics = true
	_thickness = float(Content.objects().get("winch_ramp", {}).get("thickness_px", 14))
	_carry_margin = float(Content.objects().get("carry_margin_px", 8))


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("world_clock")
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape == null:
		shape = CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		add_child(shape)
	var board := ConvexPolygonShape2D.new()
	board.points = _board_points()
	shape.shape = board
	_apply()


## `keys`: [[world seconds, pose], ...] (see the class comment).
func apply_settings(settings: Dictionary) -> void:
	if settings.get("keys") is Array:
		set_keys(settings["keys"] as Array)


func set_keys(keys: Array) -> void:
	var per_second := Content.world_ticks_per_second(Content.time())
	_keys.clear()
	for key: Variant in keys:
		var pair := key as Array
		_keys.append([int(round(float(pair[0]) * per_second)), pose_deg(str(pair[1]))])
	if _keys.is_empty():
		_keys.append([0, 0.0])
	_apply()


func pose_deg(pose: String) -> float:
	match pose:
		"slope":
			return slope_deg
		"up":
			return up_deg
	return 0.0


func capture_state() -> Dictionary:
	return {"clock": clock, "locked": locked}


func restore_state(state: Dictionary) -> void:
	clock = int(state["clock"])
	locked = bool(state["locked"])
	_apply()


## At the head: the winch plays on until the brake's rope has burnt through.
## The clock stops at the last key, so the room may stand still (D56).
func simulate_tick(_tick: int) -> void:
	if not locked and brake_released():
		locked = true
	if not locked:
		clock = mini(clock + 1, end_tick())
	_apply()


func on_time_direction_changed(_direction: int) -> void:
	pass


func on_world_tick(_tick: int, _recorded: bool) -> void:
	queue_redraw()


func end_tick() -> int:
	return int((_keys[_keys.size() - 1] as Array)[0])


## The board's elevation (degrees above the horizon) at schedule tick `at`.
func elevation_at(at: int) -> float:
	var first := _keys[0] as Array
	if at <= int(first[0]):
		return float(first[1])
	for i in range(1, _keys.size()):
		var a := _keys[i - 1] as Array
		var b := _keys[i] as Array
		if at <= int(b[0]):
			var span := maxi(int(b[0]) - int(a[0]), 1)
			var f := float(at - int(a[0])) / float(span)
			return lerpf(float(a[1]), float(b[1]), f * f * (3.0 - 2.0 * f))
	return float((_keys[_keys.size() - 1] as Array)[1])


func elevation() -> float:
	return elevation_at(clock)


## The tip of the board's top face in the parent's pixels, from the clock (with
## `sync_to_physics` the node's rotation comes back from the server a tick late).
func tip() -> Vector2:
	return position + Vector2.from_angle(-deg_to_rad(elevation())) * length_px


func is_flat() -> bool:
	return absf(elevation()) < 1.0


func is_slope() -> bool:
	return absf(elevation() - slope_deg) < 1.0


func is_up() -> bool:
	return absf(elevation() - up_deg) < 1.0


## True once the brake's rope has burnt through.
func brake_released() -> bool:
	var rope := _brake_rope()
	return rope != null and bool(rope.call("is_broken"))


## True when the board in `state` would overlap the player's body above the
## feet: standing on it is riding, anything deeper would crush her, so the
## world waits (section 2.3).
func blocks_player_at(state: Dictionary, player_rect: Rect2) -> bool:
	if not player_rect.has_area():
		return false
	var angle := -deg_to_rad(elevation_at(int(state["clock"])))
	var body := Rect2(player_rect.position, Vector2(player_rect.size.x, maxf(player_rect.size.y - _carry_margin - 6.0, 1.0)))
	var board := PackedVector2Array()
	for p in _board_points():
		board.append(position + p.rotated(angle))
	var feet := PackedVector2Array([body.position, Vector2(body.end.x, body.position.y), body.end, Vector2(body.position.x, body.end.y)])
	return not Geometry2D.intersect_polygons(board, feet).is_empty()


func _board_points() -> PackedVector2Array:
	return PackedVector2Array([Vector2.ZERO, Vector2(length_px, 0.0), Vector2(length_px, _thickness), Vector2(0.0, _thickness)])


func _brake_rope() -> Node:
	if brake_id == "" or not is_inside_tree():
		return null
	if _brake != null and is_instance_valid(_brake):
		return _brake
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("torch_lightable"):
		if room.is_ancestor_of(node) and str(node.get("object_id")) == brake_id:
			_brake = node
			break
	return _brake


func _apply() -> void:
	rotation = -deg_to_rad(elevation())
	queue_redraw()


## Painted room (`world.backdrop`, D131): the winch, board and chain take the
## picture's light cones and haze via `use_picture_light`.
func use_backdrop(_config: Dictionary) -> void:
	queue_redraw()


func use_picture_light(light: ShaderMaterial) -> void:
	material = light


func _draw() -> void:
	var board := ObjectLook.picture("ramp_board")
	var tip_at := Vector2(length_px, 0.0)
	if board != null:
		# Sheet P-03 (D258): the riveted board, its yellow top face on the
		# local x axis, the hinge eye round the pivot, the chain ring at the tip.
		# Trim the bottom dangling chain link below the ring (rows 38..58) so it
		# never pokes into the right concrete bank or sticks sideways when upright.
		var scale := length_px / BOARD_BODY_PX
		var tex_w := float(board.get_width())
		var crop_h := minf(38.0, float(board.get_height()))
		var draw_h := BOARD_SIZE.y * (crop_h / maxf(float(board.get_height()), 1.0))
		draw_texture_rect_region(board, Rect2(BOARD_FROM, Vector2(BOARD_SIZE.x, draw_h) * scale),
			Rect2(0.0, 0.0, tex_w, crop_h))
		tip_at = Vector2(length_px + 6.0, 8.5)
	else:
		# The board: two rails and rungs, its top face on the local x axis.
		draw_rect(Rect2(0.0, 0.0, length_px, _thickness), BOARD_COLOR)
		draw_line(Vector2(0.0, 1.5), Vector2(length_px, 1.5), RAIL_COLOR, 3.0)
		draw_line(Vector2(0.0, _thickness - 1.5), Vector2(length_px, _thickness - 1.5), RAIL_COLOR, 3.0)
		for i in int(length_px / 32.0):
			var x := 16.0 + i * 32.0
			draw_line(Vector2(x, 2.0), Vector2(x, _thickness - 2.0), RUNG_COLOR, 4.0)
		draw_circle(Vector2.ZERO, 7.0, RAIL_COLOR)
	if pulley == Vector2.ZERO:
		return
	# The chain from the tip over the pulley to the drum, and the drum with its
	# pawl: up while the brake's rope holds it, down in the teeth once locked.
	var to_local := func(p: Vector2) -> Vector2: return (p - position).rotated(-rotation)
	var wheel: Vector2 = to_local.call(pulley)
	var barrel: Vector2 = to_local.call(drum)
	var turn := elevation() / 30.0
	var body := ObjectLook.picture("winch_body")
	var drum_picture := ObjectLook.picture("winch_drum")
	if body != null and drum_picture != null:
		# The winch body is bolted to the wall: it never turns with the board.
		var size := Vector2(body.get_size()) / ObjectLook.texel("winch_body")
		draw_set_transform(barrel, -rotation, Vector2.ONE)
		draw_texture_rect(body, Rect2(-size * WINCH_HOLE, size), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var d_dir := (pulley - drum).normalized()
	var d_up := Vector2(d_dir.y, -d_dir.x)
	var tip_room := position + tip_at.rotated(rotation)
	var t_dir := (tip_room - pulley).normalized()
	var t_side := Vector2(t_dir.y, -t_dir.x)
	var chain_drum_a: Vector2 = to_local.call(drum + d_up * 19.0)
	var chain_pulley_a: Vector2 = to_local.call(pulley + d_up * 11.0)
	var chain_pulley_b: Vector2 = to_local.call(pulley + t_side * 11.0)
	draw_chain(self, tip_at, chain_pulley_b, 5.5)
	draw_chain(self, chain_pulley_a, chain_drum_a, 5.5)
	if body != null and drum_picture != null:
		ObjectLook.draw_turned(self, drum_picture, barrel, Vector2(DRUM_PX, DRUM_PX), turn - rotation)
		draw_pulley(self, wheel, PULLEY_PX, turn * 2.0, -rotation)
		return
	draw_circle(wheel, 12.0, DRUM_COLOR)
	draw_circle(barrel, 22.0, DRUM_COLOR)
	for k in 8:
		var a := turn + k * TAU / 8.0
		draw_line(barrel + Vector2.from_angle(a) * 14.0, barrel + Vector2.from_angle(a) * 24.0, CHAIN_COLOR, 3.0)
	var pawl := barrel + Vector2(-30.0, -18.0).rotated(-rotation)
	var tip_pawl := barrel + (Vector2(-18.0, -6.0) if locked else Vector2(-24.0, -30.0)).rotated(-rotation)
	draw_line(pawl, tip_pawl, PAWL_COLOR, 5.0)


## A rusty iron chain from `from` to `to` using `hoist_chain` from the kit
## (fallback: a dark steel line).
static func draw_chain(item: CanvasItem, from: Vector2, to: Vector2, width_px := 5.5,
		tint := Color(0.84, 0.80, 0.76)) -> void:
	var delta := to - from
	var length := delta.length()
	if length < 0.5:
		return
	var chain := ObjectLook.picture("hoist_chain")
	if chain != null:
		item.draw_set_transform(from, delta.angle() - PI / 2.0, Vector2.ONE)
		ObjectLook.draw_region_down(item, chain, Rect2(Vector2.ZERO, Vector2(chain.get_size())),
			Rect2(-width_px / 2.0, 0.0, width_px, length), tint)
		item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		item.draw_line(from, to, CHAIN_COLOR, 3.0)


## A grooved pulley of sheet P-03 (D258) on `item` at `at`, `px` across,
## turned by `turn`, hanging in its fork from above (`upright` turns the fork
## back to plumb in a turned canvas). False without the pictures.
static func draw_pulley(item: CanvasItem, at: Vector2, px: float, turn: float, upright := 0.0) -> bool:
	var wheel := ObjectLook.picture("pulley_wheel")
	var fork := ObjectLook.picture("pulley_fork")
	if wheel == null or fork == null:
		return false
	var fork_size := Vector2(fork.get_size()) / ObjectLook.texel("pulley_fork") * (px / PULLEY_PX)
	item.draw_set_transform(at, upright, Vector2.ONE)
	item.draw_texture_rect(fork, Rect2(Vector2(-fork_size.x / 2.0, -fork_size.y * FORK_AXLE), fork_size), false)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ObjectLook.draw_turned(item, wheel, at, Vector2(px, px), turn)
	return true
