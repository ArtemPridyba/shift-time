class_name PartnerCrane
extends Node2D
## The crane of level 10 «Partner» (card docs/levels/05_new.md, scheme v2,
## D233), one recorded object for everything that moves together: the
## trolley on the rail, the hook with its yellow beam, the gate Z on the rail
## and stone K on its console. The rules are `PartnerPlan` (core/); this node
## keeps the bodies she stands on where the recorded state says, drives the
## tank by the slot (its level follows the hook), opens the exit door as K
## falls (`door_fraction`, the `ExitDoor` follows it) and throws her off the
## beam at the strike. It draws the parts (blockout look) and the crane's own
## water tank on the back wall with the pipe from the tank below.
##
## Lever H sets `hook`, lever T sets `powered` (`Lever.power_key`); plate P
## sets `target` like a shutter's. Under Shift the room only restores frames,
## so her work at the levers and on the plate replays by itself.
##
## The node stands at the room's origin: every rect is in room pixels. It must
## come after the tank in the room, so its pour stays the tank's last word on
## a tick (see `Water.pour`).
##
## Temporal object contract: docs/architecture.md, section 4.1.

const BEAM_COLOR := Color("#d9b400")
const BEAM_EDGE := Color("#5a4a10")
const IRON_COLOR := Color("#3c4148")
const IRON_LIGHT := Color("#6b717a")
const STONE_COLOR := Color("#6e6258")
const STONE_EDGE := Color("#3a332e")
const CHAIN_COLOR := Color("#8a9096")
const GATE_COLOR := Color("#a8322a")
const GLASS_COLOR := Color(0.55, 0.62, 0.66, 0.35)
const TANK_WATER := Color(0.32, 0.42, 0.5, 0.75)

@export var object_id := "crane"
## The numbers of `PartnerPlan` that come from the scene (pixels).
@export var geometry := {}
## The rail: its top y and its two ends in x.
@export var rail_y := 160.0
@export var rail_x := Vector2(320.0, 1760.0)
@export var trolley_size := Vector2(128.0, 40.0)
## The gate Z where it is shut, on the rail.
@export var gate_rect := Rect2()
## The console under K (look only).
@export var console_rect := Rect2()
## The `object_id` of the tank whose level follows the hook.
@export var tank_id := "tank"
## The crane's water tank on the back wall (look only): it fills as the tank
## below runs empty. The pipe runs through these points (room px).
@export var cistern_rect := Rect2()
@export var pipe := PackedVector2Array()
## Where the rod from K's console meets the exit door (look only).
@export var door_point := Vector2.ZERO

var state := {}
var plan: PartnerPlan
var time_direction := 1

var _beam: AnimatableBody2D
var _k: AnimatableBody2D
var _work_light: PointLight2D
var _margin := 20.0
var _carry := 8.0


func _ready() -> void:
	add_to_group("temporal")
	_carry = float(Content.objects().get("carry_margin_px", 8))
	_plan()
	state = plan.initial()
	# K moves at most this far a frame. The room checks every frame of a fast
	# rewind on its own and stops before one that would crush her, so K
	# rising into her feet carries her a frame at a time and never sinks into
	# her deeper than the physics can push her out.
	var fastest := float(plan.k_fall_y(plan.struck_end()) - plan.k_fall_y(plan.struck_end() - 1))
	_margin = _carry + ceilf(maxf(fastest, float(plan.hook_step)))
	_beam = _body(plan.beam_size)
	_k = _body(plan.k_size)
	_work_light = PointLight2D.new()
	_work_light.name = "WorkLight"
	_work_light.texture = KitTextures.soft_disc()
	_work_light.texture_scale = 320.0 / float(_work_light.texture.get_width())
	_work_light.color = Color("#ffd59a")
	_work_light.energy = 0.9
	add_child(_work_light)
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


## Under Shift and in the replay the room only restores frames; the replay
## of the strike throws her off the beam all the same.
func restore_state(saved: Dictionary) -> void:
	var before := state
	state = saved.duplicate()
	if time_direction > 0 and PartnerPlan.struck_now(before, state):
		_throw_off()
	_show()


func simulate_tick(_tick: int) -> void:
	var before := state
	state = plan.step(state)
	if PartnerPlan.struck_now(before, state):
		_throw_off()
	_fill_tank()
	_show()


func on_time_direction_changed(direction: int) -> void:
	time_direction = direction


## The tank's level follows the hook (at the head; under Shift the tank
## restores its own frames, recorded from this).
func _fill_tank() -> void:
	var tank := _tank()
	if tank != null:
		tank.pour(int(round(plan.tank_share(state) * Water.LEVEL_MAX)) - tank.level)


func _tank() -> Water:
	var room := get_parent()
	if room == null:
		return null
	for child in room.get_children():
		var tank := child as Water
		if tank != null and tank.object_id == tank_id:
			return tank
	return null


## The strike throws her off the beam if she stands on it (the card: no ride
## through the strike).
func _throw_off() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player if is_inside_tree() else null
	if player == null or not player.has_method("knock"):
		return
	var feet := Rect2(to_local(player.global_position) - Vector2(22.0, 92.0), Vector2(44.0, 92.0))
	if _stands_on(feet, beam_now()):
		player.knock(plan.shove, plan.shove_seconds)


## The world waits rather than crush her (CLAUDE.md): true when K or the beam
## in `next` would come into her body above her feet; any body may come at
## most `_margin` into her feet, which the physics pushes her out of. A body
## she stands on now carries her, but lifts her at most as far a frame as K
## ever falls (the physics moves her a tick behind it: a faster lift under the
## rewind would sink her into it).
func blocks_player_at(next: Dictionary, player_rect: Rect2) -> bool:
	if not player_rect.has_area() or next.is_empty() or state.is_empty():
		return false
	var body := Rect2(player_rect.position, Vector2(player_rect.size.x, maxf(player_rect.size.y - _margin, 1.0)))
	var now := _solid_rects(state)
	var then := _solid_rects(next)
	for i in then.size():
		if _stands_on(player_rect, now[i]):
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


## The rects she collides with in `s`: the beam and K, always in this order.
func _solid_rects(s: Dictionary) -> Array[Rect2]:
	return [plan.beam_rect(int(s["tx"]), int(s["hy"])), plan.k_rect(s)]


## How far the exit door has opened, 0 … 1 (the `ExitDoor` follows it).
func door_fraction() -> float:
	return plan.door_fraction(state) if plan != null and not state.is_empty() else 0.0


func is_open() -> bool:
	return plan != null and not state.is_empty() and plan.door_open(state)


## The beam's rect now (for tests and the look).
func beam_now() -> Rect2:
	return plan.beam_rect(int(state["tx"]), int(state["hy"]))


func k_now() -> Rect2:
	return plan.k_rect(state)


func _show() -> void:
	if plan == null or state.is_empty():
		return
	_place(_beam, beam_now())
	_place(_k, k_now())
	if _work_light != null:
		_work_light.position = Vector2(float(state["tx"]), rail_y + trolley_size.y + 24.0)
	queue_redraw()


func _place(body: AnimatableBody2D, rect: Rect2) -> void:
	if body != null:
		body.position = rect.get_center()


func _draw() -> void:
	if plan == null or state.is_empty():
		return
	_draw_cistern()
	_draw_rail()
	_draw_gate()
	_draw_rod()
	draw_rect(console_rect, IRON_COLOR)
	if int(state["struck"]) >= 0:
		# The cracked console hangs down at one end once struck.
		var tip := console_rect.position + Vector2(0.0, console_rect.size.y)
		draw_line(tip, tip + Vector2(-10.0, 14.0), IRON_LIGHT, 3.0)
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


## K creaks on its console after the strike: a small shake, look only.
func _shake() -> Vector2:
	var struck := int(state["struck"])
	if struck < 0 or struck >= plan.k_at or bool(state["kon"]):
		return Vector2.ZERO
	var t := float(struck)
	return Vector2(sin(t * 1.7) * 2.0, sin(t * 2.3 + 0.7) * 1.0)


## The pipe from the tank below and the crane's glass tank: its water is what
## lever H took from the tank by the slot.
func _draw_cistern() -> void:
	if pipe.size() >= 2:
		draw_polyline(pipe, IRON_COLOR, 12.0)
		draw_polyline(pipe, IRON_LIGHT, 4.0)
	if not cistern_rect.has_area():
		return
	draw_rect(cistern_rect, GLASS_COLOR)
	var full := 1.0 - plan.tank_share(state)
	var h := cistern_rect.size.y * full
	if h > 0.5:
		draw_rect(Rect2(Vector2(cistern_rect.position.x, cistern_rect.end.y - h), Vector2(cistern_rect.size.x, h)), TANK_WATER)
	draw_rect(cistern_rect, IRON_LIGHT, false, 4.0)
	for i in range(1, 4):
		var y := cistern_rect.position.y + cistern_rect.size.y * float(i) / 4.0
		draw_line(Vector2(cistern_rect.position.x, y), Vector2(cistern_rect.position.x + 12.0, y), IRON_LIGHT, 2.0)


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
	draw_circle(Vector2(tx, body.end.y + 6.0), 5.0, Color("#ffcf6a"))


## The red gate Z: it slides up into the roof as it opens.
func _draw_gate() -> void:
	var open := 1.0 - float(state["gate"]) / float(PartnerPlan.GATE_MAX)
	var rect := Rect2(gate_rect.position - Vector2(0.0, gate_rect.size.y * open), gate_rect.size)
	var top := maxf(rect.position.y, rail_y - 48.0)
	if rect.end.y <= top:
		return
	var shown := Rect2(Vector2(rect.position.x, top), Vector2(rect.size.x, rect.end.y - top))
	draw_rect(shown, GATE_COLOR)
	draw_rect(shown, IRON_COLOR, false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(shown.position.x + 2.0, shown.end.y - 6.0), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, BEAM_COLOR)


## The rod under the roof from K's console to the exit door: it hangs from K
## and pulls the door's wheel as K falls.
func _draw_rod() -> void:
	if door_point == Vector2.ZERO:
		return
	var rod_y := rail_y - 30.0
	var from := Vector2(console_rect.get_center().x, rod_y)
	var to := Vector2(door_point.x, rod_y)
	draw_line(from, to, CHAIN_COLOR, 2.0)
	draw_line(to, door_point, CHAIN_COLOR, 2.0)
	draw_line(from, Vector2(from.x, k_now().position.y), CHAIN_COLOR, 2.0)


func _draw_stone(rect: Rect2, offset: Vector2) -> void:
	var r := Rect2(rect.position + offset, rect.size)
	draw_rect(r, STONE_COLOR)
	draw_rect(r, STONE_EDGE, false, 3.0)
	draw_line(r.position + Vector2(r.size.x * 0.3, 0.0), r.position + Vector2(r.size.x * 0.45, r.size.y * 0.6), STONE_EDGE, 2.0)
	draw_line(r.position + Vector2(r.size.x * 0.45, r.size.y * 0.6), r.position + Vector2(r.size.x * 0.7, r.size.y), STONE_EDGE, 2.0)
	draw_string(ThemeDB.fallback_font, r.position + Vector2(6.0, 20.0), "K", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, STONE_EDGE)
