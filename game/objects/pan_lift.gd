class_name PanLift
extends Node2D
## Pan P and cage L of level 10 «Partner» v3 «Пуск» (card
## docs/levels/05_new.md, D244; С8 session 4): one recorded object for the two
## ends of one rope over a pulley under the roof. The pan stands in the hall's
## floor at the end of the rails `pan_segment`; the cage, where she starts, at
## the bottom of its shaft in the boiler room. The rules are `PanRules`
## (core/): plate D3 is the pan's lock; with weight on it a heavy cart takes
## the pan down and the cage up to the door's platform. The cart on the pan
## goes with it (`RailCart.hold`). The cage's emergency grate opens at the end
## of the prologue.
##
## Floors are solid bodies she stands on and rides; the grate's bars are solid
## while it is not open. Nothing crushes her: a floor or bars coming onto her
## make the world wait.
##
## The node stays at the room's origin: every rect is in room pixels.
## It must stand after the carts in the room (it moves the cart on the pan).
##
## State recorded: { "pos": float, "grate": int } (see `PanRules`).
##
## Temporal object contract: docs/architecture.md, section 4.1.

const PAN := Color("#3c4148")
const PAN_EDGE := Color("#6b717a")
const CAGE_FLOOR := Color("#d9b400")
const BARS := Color("#5a5040")
const GRATE := Color("#7a6a4a")
const ROPE := Color("#4a4e54")
const PULLEY := Color("#26282c")
const BAR_PX := 10.0

@export var object_id := "P"
@export var plate_id := "D3"
@export var rails_id := "rails"
@export var pan_segment := ""
## The pan's top face up (in the hall's floor), its width.
@export var pan_rect := Rect2()
## The cage's floor top at the bottom, its width.
@export var cage_rect := Rect2()
## The pulley under the roof (look).
@export var pulley_rect := Rect2()
@export var travel_px := 1024.0

var rules := PanRules.new()
var pos := 0.0
var grate := 0

var _floor_px := 20.0
var _bars_px := 150.0
var _carry := 8.0
var _pan: AnimatableBody2D
var _cage: AnimatableBody2D
var _grate: StaticBody2D
var _carts: Array = []
var _found := false


func _init() -> void:
	var data: Dictionary = Content.objects().get("pan_lift", {})
	_floor_px = float(data.get("floor_px", 20))
	_bars_px = float(data.get("bars_px", 150))
	_carry = float(Content.objects().get("carry_margin_px", 8))


func _ready() -> void:
	add_to_group("temporal")
	_configure({})
	_pan = _body(Vector2(pan_rect.size.x, _floor_px))
	_cage = _body(Vector2(cage_rect.size.x, _floor_px))
	_grate = StaticBody2D.new()
	_grate.name = "Grate"
	_grate.collision_layer = 1
	_grate.collision_mask = 0
	for side: float in [-1.0, 1.0]:
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(BAR_PX, _bars_px)
		shape.shape = box
		shape.position = Vector2(side * (cage_rect.size.x - BAR_PX) / 2.0, -_bars_px / 2.0)
		_grate.add_child(shape)
	_cage.add_child(_grate)
	_apply()


func _configure(settings: Dictionary) -> void:
	var data: Dictionary = (Content.objects().get("pan_lift", {}) as Dictionary).duplicate()
	data.merge(settings, true)
	rules = PanRules.from_data(data, Content.time(), travel_px)
	restore_state(PanRules.start_state())


## Per-level settings: any number of `objects.pan_lift` in data/objects.json.
func apply_settings(settings: Dictionary) -> void:
	_configure(settings)


func capture_state() -> Dictionary:
	return {"pos": pos, "grate": grate}


func restore_state(state: Dictionary) -> void:
	pos = float(state["pos"])
	grate = int(state["grate"])
	_apply()


func simulate_tick(tick: int) -> void:
	var plate := _find(plate_id)
	var one := cart_on_pan()
	var out := rules.step(capture_state(), plate != null and bool(plate.get("pressed")), one != null and one.is_heavy(), tick)
	restore_state(out)
	if one == null:
		return
	if pos > 0.0:
		one.hold(object_id, _pan_point() + Vector2(0.0, pos))
	elif one.lift == object_id:
		var rails := _find(rails_id) as CartRails
		one.put(pan_segment, rails.track.length(pan_segment) if rails != null else 0.0)


func on_time_direction_changed(_direction: int) -> void:
	pass


## A floor or the grate's bars coming onto her: the world waits.
func blocks_player_at(state: Dictionary, player_rect: Rect2) -> bool:
	if not player_rect.has_area():
		return false
	var step := rules.speed * 1.5
	var body := Rect2(player_rect.position, Vector2(player_rect.size.x, maxf(player_rect.size.y - _carry - ceilf(step), 1.0)))
	var at := float(state["pos"])
	if pan_floor_at(at).intersects(body) or cage_floor_at(at).intersects(body):
		return true
	if rules.grate_open(state) < 1.0:
		for bar in bar_rects_at(at):
			if (bar as Rect2).intersects(body):
				return true
	return false


## The cart standing on the pan (at the end of its rails or carried down), or null.
func cart_on_pan() -> RailCart:
	for one: RailCart in _all_carts():
		if one.lift == object_id or one.stands_at_end(pan_segment):
			return one
	return null


func pan_floor_at(at: float) -> Rect2:
	return Rect2(pan_rect.position + Vector2(0.0, at), Vector2(pan_rect.size.x, _floor_px))


## Where the window of the other floor looks while the pan rides: the cage.
func window_point() -> Vector2:
	return cage_floor_at(pos).get_center()


func cage_floor_at(at: float) -> Rect2:
	return Rect2(cage_rect.position - Vector2(0.0, at), Vector2(cage_rect.size.x, _floor_px))


func bar_rects_at(at: float) -> Array:
	var floor_rect := cage_floor_at(at)
	return [Rect2(floor_rect.position + Vector2(0.0, -_bars_px), Vector2(BAR_PX, _bars_px)),
		Rect2(Vector2(floor_rect.end.x - BAR_PX, floor_rect.position.y - _bars_px), Vector2(BAR_PX, _bars_px))]


## 0 shut … 1 open.
func grate_fraction() -> float:
	return rules.grate_open(capture_state())


## The cage has come up to the door's platform.
func cage_up() -> bool:
	return is_equal_approx(pos, travel_px)


## The cart's point at the end of the pan's rails, the pan up.
func _pan_point() -> Vector2:
	var rails := _find(rails_id) as CartRails
	if rails == null or not rails.track.has(pan_segment):
		return pan_rect.get_center()
	return rails.track.point_at(pan_segment, rails.track.length(pan_segment))


func _body(size: Vector2) -> AnimatableBody2D:
	var body := AnimatableBody2D.new()
	body.sync_to_physics = true
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = size / 2.0
	body.add_child(shape)
	add_child(body)
	return body


func _apply() -> void:
	if _pan == null:
		return
	_pan.position = pan_floor_at(pos).position
	_cage.position = cage_floor_at(pos).position
	var open := grate_fraction() >= 1.0
	_grate.position = Vector2(cage_rect.size.x / 2.0, 0.0)
	for shape: CollisionShape2D in _grate.get_children():
		shape.disabled = open
	queue_redraw()


## Kept once the room is ready; during the prologue looked up on every call
## (see `RailCart._find_neighbours`).
func _all_carts() -> Array:
	if not _found and is_inside_tree():
		var room := get_parent()
		_found = room.is_node_ready()
		_carts.clear()
		for node in get_tree().get_nodes_in_group("rail_cart"):
			if room.is_ancestor_of(node):
				_carts.append(node)
	return _carts


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
	return null


func _draw() -> void:
	var pan := pan_floor_at(pos)
	var cage := cage_floor_at(pos)
	var pulley := pulley_rect.get_center()
	var r := pulley_rect.size.y / 2.0
	# The rope: from the pan's yoke up over the pulley and down to the cage's roof.
	var pan_top := Vector2(pan.get_center().x, pan.position.y - 90.0)
	var cage_top := Vector2(cage.get_center().x, cage.position.y - _bars_px - 10.0)
	draw_line(pan.position, pan_top, ROPE, 3.0)
	draw_line(Vector2(pan.end.x, pan.position.y), pan_top, ROPE, 3.0)
	draw_line(pan_top, Vector2(pulley.x - r, pulley.y), ROPE, 4.0)
	draw_line(Vector2(pulley.x + r, pulley.y), cage_top, ROPE, 4.0)
	draw_circle(pulley, r, PULLEY)
	draw_arc(pulley, r, 0.0, TAU, 24, PAN_EDGE, 3.0)
	draw_line(pulley, pulley + Vector2(r * 0.8, 0.0).rotated(pos / maxf(r, 1.0)), PAN_EDGE, 3.0)
	# The pan.
	draw_rect(pan, PAN)
	draw_rect(pan, PAN_EDGE, false, 2.0)
	# The cage: floor, roof, side bars and the grate sliding up into the roof.
	draw_rect(cage, CAGE_FLOOR)
	var roof := Rect2(cage.position + Vector2(0.0, -_bars_px - 10.0), Vector2(cage.size.x, 10.0))
	draw_rect(roof, BARS)
	for x: float in [cage.position.x, cage.end.x - 4.0]:
		draw_rect(Rect2(Vector2(x, roof.end.y), Vector2(4.0, _bars_px)), BARS)
	var shut := 1.0 - grate_fraction()
	if shut > 0.0:
		var h := _bars_px * shut
		for bar in bar_rects_at(pos):
			var b := bar as Rect2
			for i in 3:
				var x := b.position.x + float(i) * 4.0 - (8.0 if b.position.x > cage.get_center().x else 0.0)
				draw_line(Vector2(x, roof.end.y), Vector2(x, roof.end.y + h), GRATE, 3.0)
