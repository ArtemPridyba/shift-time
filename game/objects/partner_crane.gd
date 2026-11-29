class_name PartnerCrane
extends Node2D
## The crane of level 10 «Partner» (card docs/levels/05_new.md, D230), one
## recorded object for everything that moves together: the trolley on the
## rail, the hook with its yellow beam, the gate Z on the rail, stone K on
## its console with the exit door that follows it, stone S on the ledge. The
## rules are `PartnerPlan` (core/); this node keeps the bodies she stands on
## where the recorded state says and draws the parts (blockout look).
##
## Lever H sets `hook`, lever T sets `powered` (`Lever.power_key`); plate P
## sets `target` like a shutter's. Under Shift the room only restores frames,
## so her work at the levers and on the plate replays by itself.
##
## The node stands at the room's origin: every rect is in room pixels.
##
## Temporal object contract: docs/architecture.md, section 4.1.

## The exit door is open (the zone of `exit_path` waits for it).
signal opened

const BEAM_COLOR := Color("#d9b400")
const BEAM_EDGE := Color("#5a4a10")
const IRON_COLOR := Color("#3c4148")
const IRON_LIGHT := Color("#6b717a")
const STONE_COLOR := Color("#6e6258")
const STONE_EDGE := Color("#3a332e")
const CHAIN_COLOR := Color("#8a9096")
const GAUGE_FACE := Color("#c9c2ad")
const LAMP_ON := Color("#ffcf6a")
const LAMP_OFF := Color("#4a4238")

@export var object_id := "crane"
## The numbers of `PartnerPlan` that come from the scene (pixels).
@export var geometry := {}
## The rail: its top y and its two ends in x.
@export var rail_y := 160.0
@export var rail_x := Vector2(576.0, 1856.0)
@export var trolley_size := Vector2(128.0, 40.0)
## The gate Z where it is shut, on the rail.
@export var gate_rect := Rect2()
## The exit door's slab where it is shut, in the doorway; it rises its own
## height into the wall as K falls.
@export var door_rect := Rect2()
## The console under K and the ledge under S (look only).
@export var console_rect := Rect2()
@export var ledge_rect := Rect2()
## The height gauge of K: a round dial in this rect.
@export var gauge_rect := Rect2()
## The lamp on the levers' desk: lit while lever H can move the hook.
@export var desk_lamp := Vector2.ZERO
@export var exit_path := NodePath()

var state := {}
var plan: PartnerPlan

var _beam: AnimatableBody2D
var _k: AnimatableBody2D
var _s: AnimatableBody2D
var _door: AnimatableBody2D
var _work_light: PointLight2D
var _margin := 20.0
var _carry := 8.0
var _was_open := false


func _ready() -> void:
	add_to_group("temporal")
	_carry = float(Content.objects().get("carry_margin_px", 8))
	_plan()
	state = plan.initial()
	# A stone moves at most this far a frame. The room checks every frame of
	# a fast rewind on its own and stops before one that would crush her, so
	# a stone rising into her feet carries her a frame at a time and never
	# sinks into her deeper than the physics can push her out.
	var fastest := maxf(float(plan.k_fall_y(plan.struck_end()) - plan.k_fall_y(plan.struck_end() - 1)),
		float(plan.s_fall_y(plan.s_level_ticks * 3) - plan.s_fall_y(plan.s_level_ticks * 3 - 1)))
	_margin = _carry + ceilf(fastest)
	_beam = _body(plan.beam_size)
	_k = _body(plan.k_size)
	_s = _body(plan.s_size)
	_door = _body(door_rect.size)
	_work_light = PointLight2D.new()
	_work_light.name = "WorkLight"
	_work_light.texture = KitTextures.soft_disc()
	_work_light.texture_scale = 320.0 / float(_work_light.texture.get_width())
	_work_light.color = Color("#ffd59a")
	_work_light.energy = 0.9
	add_child(_work_light)
	var zone := get_node_or_null(exit_path) as ExitZone if not exit_path.is_empty() else null
	if zone != null:
		zone.lock_until(self)
	_was_open = is_open()
	_show()


## The plan of this level, read once from the entry of the parent's scene.
func _plan() -> PartnerPlan:
	if plan != null:
		return plan
	var room := get_parent()
	var entry := Content.level_for_scene(room.scene_file_path if room != null else "")
	plan = PartnerPlan.from_data(entry.get("partner"), float(Content.time().get("physics_ticks_per_second", 60)), geometry)
	return plan


func _body(size: Vector2) -> AnimatableBody2D:
	var body := AnimatableBody2D.new()
	body.sync_to_physics = true
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	return body


func capture_state() -> Dictionary:
	return state.duplicate()


func restore_state(saved: Dictionary) -> void:
	state = saved.duplicate()
	_show()


func simulate_tick(_tick: int) -> void:
	state = plan.step(state)
	_show()


func on_time_direction_changed(_direction: int) -> void:
	pass


## The world waits rather than crush her (CLAUDE.md): true when a stone, the
## beam or the door in `next` would come into her body above her feet; any
## body may come at most `_margin` into her feet, which the physics pushes her
## out of. A body she stands on now carries her, but lifts her at most as far
## a frame as a stone ever falls (the physics moves her a tick behind it: a
## faster lift under the rewind would sink her into it).
func blocks_player_at(next: Dictionary, player_rect: Rect2) -> bool:
	if not player_rect.has_area() or next.is_empty() or state.is_empty():
		return false
	var body := Rect2(player_rect.position, Vector2(player_rect.size.x, maxf(player_rect.size.y - _margin, 1.0)))
	var now := _solid_rects(state)
	var then := _solid_rects(next)
	for i in then.size():
		if i < now.size() and _stands_on(player_rect, now[i]):
			if then[i].position.y < now[i].position.y - (_margin - _carry):
				return true
			continue
		if then[i].intersects(body):
			return true
	return false


## True when her feet rest on the top of `rect`.
func _stands_on(player_rect: Rect2, rect: Rect2) -> bool:
	return absf(player_rect.end.y - rect.position.y) <= _margin \
		and player_rect.end.x > rect.position.x and player_rect.position.x < rect.end.x


## The rects she collides with in `s`: beam, K, S, door.
func _solid_rects(s: Dictionary) -> Array[Rect2]:
	# Always four, in the same order, so the rects of two states pair up; a
	# lost S is far below the room.
	return [plan.beam_rect(int(s["tx"]), int(s["hy"])), plan.k_rect(s), plan.s_rect(s), door_now(s)]


## The door's slab in `s`: it rises as K falls.
func door_now(s: Dictionary) -> Rect2:
	return Rect2(door_rect.position - Vector2(0.0, door_rect.size.y * plan.k_share(s)), door_rect.size)


func is_open() -> bool:
	return plan != null and not state.is_empty() and plan.door_open(state)


## The beam's rect now (for tests and the look).
func beam_now() -> Rect2:
	return plan.beam_rect(int(state["tx"]), int(state["hy"]))


func k_now() -> Rect2:
	return plan.k_rect(state)


func s_now() -> Rect2:
	return plan.s_rect(state)


## True while lever H can move the hook: the trolley over the slot and
## nothing lying on the beam.
func hook_free() -> bool:
	return plan.at_start(state) and not bool(state["kon"]) and not bool(state["son"])


func _show() -> void:
	if plan == null or state.is_empty():
		return
	_place(_beam, beam_now(), false)
	_place(_k, k_now(), false)
	_place(_s, s_now(), bool(state["lost"]))
	_place(_door, door_now(state), false)
	if _work_light != null:
		_work_light.position = Vector2(float(state["tx"]), rail_y + trolley_size.y + 24.0)
	var open := is_open()
	if open and not _was_open:
		opened.emit()
	_was_open = open
	queue_redraw()


func _place(body: AnimatableBody2D, rect: Rect2, off: bool) -> void:
	if body == null:
		return
	body.position = rect.get_center()
	(body.get_child(0) as CollisionShape2D).set_deferred("disabled", off)


func _draw() -> void:
	if plan == null or state.is_empty():
		return
	_draw_rail()
	_draw_gate()
	_draw_door()
	_draw_ledge_and_console()
	var tx := float(state["tx"])
	var beam := beam_now()
	# The chains from the trolley down to the beam.
	var hang := rail_y + trolley_size.y
	for side: float in [-0.3, 0.3]:
		var x := tx + side * beam.size.x
		draw_line(Vector2(tx + side * trolley_size.x * 0.6, hang), Vector2(x, beam.position.y), CHAIN_COLOR, 3.0)
	_draw_trolley(tx)
	draw_rect(beam, BEAM_COLOR)
	draw_rect(beam, BEAM_EDGE, false, 2.0)
	for i in range(1, 8):
		var x := beam.position.x + beam.size.x * float(i) / 8.0
		draw_line(Vector2(x, beam.position.y + 4.0), Vector2(x - 8.0, beam.end.y - 4.0), BEAM_EDGE, 2.0)
	_draw_stone(k_now(), _shake())
	if not bool(state["lost"]):
		_draw_s()
	_draw_gauge()
	draw_circle(desk_lamp, 6.0, LAMP_ON if hook_free() else LAMP_OFF)


## K creaks on its console after the strike: a small shake, look only.
func _shake() -> Vector2:
	var struck := int(state["struck"])
	if struck < 0 or struck >= plan.k_at or bool(state["kon"]):
		return Vector2.ZERO
	var t := float(struck)
	return Vector2(sin(t * 1.7) * 2.0, sin(t * 2.3 + 0.7) * 1.0)


func _draw_rail() -> void:
	draw_rect(Rect2(Vector2(rail_x.x, rail_y - 6.0), Vector2(rail_x.y - rail_x.x, 6.0)), IRON_COLOR)
	draw_rect(Rect2(Vector2(rail_x.x - 8.0, rail_y - 24.0), Vector2(8.0, 30.0)), IRON_LIGHT)
	# The spring stop by the door: it squeezes as the trolley comes in.
	var rest_left := float(plan.x_end + plan.trolley_half) - 24.0
	var left := maxf(rest_left, float(state["tx"]) + float(plan.trolley_half))
	var turns := 10
	var prev := Vector2(left, rail_y + 12.0)
	for i in range(1, turns + 1):
		var p := Vector2(lerpf(left, rail_x.y, float(i) / float(turns)), rail_y + 12.0 + (8.0 if i % 2 == 0 else -8.0))
		draw_line(prev, p, IRON_LIGHT, 2.0)
		prev = p


func _draw_trolley(tx: float) -> void:
	var body := Rect2(Vector2(tx - trolley_size.x / 2.0, rail_y), trolley_size)
	draw_rect(body, IRON_COLOR)
	draw_rect(body, IRON_LIGHT, false, 2.0)
	for side: float in [-0.3, 0.3]:
		draw_circle(Vector2(tx + side * trolley_size.x, rail_y - 2.0), 8.0, IRON_LIGHT)
	draw_circle(Vector2(tx, body.end.y + 6.0), 5.0, LAMP_ON)


func _draw_gate() -> void:
	var open := 1.0 - float(state["gate"]) / float(PartnerPlan.GATE_MAX)
	var rect := Rect2(gate_rect.position - Vector2(0.0, gate_rect.size.y * open), gate_rect.size)
	# Only the part below the roof shows: it slides up into it.
	var top := maxf(rect.position.y, rail_y - 48.0)
	if rect.end.y <= top:
		return
	var shown := Rect2(Vector2(rect.position.x, top), Vector2(rect.size.x, rect.end.y - top))
	draw_rect(shown, IRON_LIGHT)
	draw_rect(shown, IRON_COLOR, false, 2.0)
	draw_line(Vector2(shown.position.x, shown.end.y - 6.0), Vector2(shown.end.x, shown.end.y - 6.0), BEAM_COLOR, 4.0)
	draw_string(ThemeDB.fallback_font, Vector2(shown.position.x + 2.0, shown.end.y - 10.0), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, BEAM_COLOR)


func _draw_door() -> void:
	var rect := door_now(state)
	draw_rect(rect, IRON_COLOR)
	draw_rect(rect, IRON_LIGHT, false, 2.0)
	# The rod from K's console under the roof to the door, over the rail.
	var rod_y := rail_y - 30.0
	var from := Vector2(console_rect.get_center().x, rod_y)
	var to := Vector2(door_rect.get_center().x, rod_y)
	draw_line(from, to, CHAIN_COLOR, 2.0)
	draw_line(to, Vector2(to.x, rect.position.y), CHAIN_COLOR, 2.0)
	draw_line(from, Vector2(from.x, k_now().position.y), CHAIN_COLOR, 2.0)


func _draw_ledge_and_console() -> void:
	draw_rect(ledge_rect, IRON_COLOR)
	draw_rect(console_rect, IRON_COLOR)
	var struck := int(state["struck"])
	if struck >= 0:
		# The cracked console hangs down at one end once struck.
		var tip := console_rect.position + Vector2(0.0, console_rect.size.y)
		draw_line(tip, tip + Vector2(-10.0, 14.0), IRON_LIGHT, 3.0)


func _draw_stone(rect: Rect2, offset: Vector2) -> void:
	var r := Rect2(rect.position + offset, rect.size)
	draw_rect(r, STONE_COLOR)
	draw_rect(r, STONE_EDGE, false, 3.0)
	draw_line(r.position + Vector2(r.size.x * 0.3, 0.0), r.position + Vector2(r.size.x * 0.45, r.size.y * 0.6), STONE_EDGE, 2.0)
	draw_line(r.position + Vector2(r.size.x * 0.45, r.size.y * 0.6), r.position + Vector2(r.size.x * 0.7, r.size.y), STONE_EDGE, 2.0)


## S tumbles on its way down: half a turn by the time it reaches the beam by
## the door, so it lies on it the right way up (a turn of its fall, look only).
func _draw_s() -> void:
	var rect := s_now()
	var drop := float(plan.hy_up) - (plan.s_at_ledge.y + plan.s_size.y)
	var fallen := maxf(rect.position.y - plan.s_at_ledge.y, 0.0)
	var angle := PI * fallen / maxf(drop, 1.0) if not bool(state["son"]) else 0.0
	draw_set_transform(rect.get_center(), angle)
	_draw_stone(Rect2(-rect.size / 2.0, rect.size), Vector2.ZERO)
	draw_set_transform(Vector2.ZERO, 0.0)


## The round gauge: the needle follows K's recorded height, the mark is the
## beam's level by the gate.
func _draw_gauge() -> void:
	if not gauge_rect.has_area():
		return
	var centre := gauge_rect.get_center()
	var radius := minf(gauge_rect.size.x, gauge_rect.size.y) / 2.0
	draw_circle(centre, radius, GAUGE_FACE)
	draw_arc(centre, radius, 0.0, TAU, 32, IRON_COLOR, 4.0)
	var mark := _gauge_angle(plan.mark_share())
	draw_line(centre + Vector2.from_angle(mark) * radius * 0.7, centre + Vector2.from_angle(mark) * radius, Color("#b3261e"), 4.0)
	var needle := _gauge_angle(plan.k_share(state))
	draw_line(centre, centre + Vector2.from_angle(needle) * radius * 0.85, IRON_COLOR, 3.0)
	draw_circle(centre, 4.0, IRON_COLOR)
	draw_string(ThemeDB.fallback_font, centre + Vector2(-5.0, radius * 0.55), "K", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, IRON_COLOR)


## The needle turns clockwise from the top left (K on its console) to the
## bottom left (K on the pool's bottom), a sweep of 270°.
static func _gauge_angle(share: float) -> float:
	return deg_to_rad(-225.0 + 270.0 * clampf(share, 0.0, 1.0))
