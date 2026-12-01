class_name RailCart
extends Node2D
## A recorded cart of level 10 «Partner» v3 (card docs/levels/05.md, D244;
## С8 session 3): V on its brake on the lower rails, G in the dead end of the
## store, W2 on the station DOWN. Recorded like a crate: it rolls by the rules
## of `CartRoll` only at the head, and under Shift the frames take it back. It
## is not the minecart of level 04 (`Minecart`, out of time).
##
## - It rolls downhill along the rails of `CartRails` (sibling `rails_id`): to
##   the nearest closed `RailStop` (stop U at D1, the cradle's stop at UP), a
##   barrier that has not burnt (a `RailStop` following B) or the cart ahead.
## - A braked cart stands. E by it lets the brake go, once: the card's «E —
##   отпустить». Left of the head that is a touch of the past and the room
##   branches, like every lever.
## - At the cradle UP it takes the segment that switch H picks (`fork` of the
##   rails).
## - It catches stone K (group `stone_catcher`): a cart with the stone in it is
##   heavy and presses a `WeightPlate` under its wheels (group `plate_weight`).
##   An empty cart is light.
## - Its floor is a one-way deck: she jumps in and rides, the world carries her
##   both ways. Otherwise she passes in front of it: a cart never pushes her,
##   never blocks her and the world never waits for it.
##
## - Lifted (С8 session 4) it leaves its rails: on the crane's hook or on pan
##   P its carrier puts it at a point every tick (`hold`) and sets it down on
##   a segment where it arrives (`put`); dropped by a hook without pressure it
##   falls down the shaft onto the end of `drop_segment` (DOWN). Its floor
##   carries her all the way, both ways.
## - W2 carries wood (`wood`): set down at DOWN it pours it into the hopper
##   (the crane does it).
##
## The node is the rail point under the cart's middle.
##
## State recorded: { "seg": String, "d": float, "v": float, "braked": bool,
## "lift": String — empty on the rails, else the carrier's object_id or
## `LIFT_FALL`, "at": Vector2 — where it is, "wood": bool } (see `CartRoll`).
## `d` jumps when a carrier sets the cart on another segment; `at` never does.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const TUB_COLOR := Color("#5d5148")
const INNER_COLOR := Color("#2c2622")
const RIM_COLOR := Color("#8a7a5c")
const WHEEL_COLOR := Color("#2a2d31")
const RIVET_COLOR := Color("#9aa0a6")
## Everything she uses is worn signal yellow (D65): the brake's handle.
const BRAKE_COLOR := Color("#d9b400")
const BRAKE_OFF_COLOR := Color("#6b6a62")
const WOOD_COLOR := Color("#6b4a2a")
const WOOD_END := Color("#a07a4a")
## `lift` of a cart falling down the shaft.
const LIFT_FALL := "fall"

@export var object_id := "cart"
## The object_id of the `CartRails` it runs on.
@export var rails_id := "rails"
## The object_id of the stone it may catch (`HangingStone`).
@export var stone_id := "K"
@export var segment := ""
@export var distance := 0.0
@export var braked := false
## W2: wood for the hopper in the tub.
@export var wood := false
## Where a dropped cart lands: the end of this segment (DOWN).
@export var drop_segment := ""
## Its letter on the side, for the schema look («V», «G», «W2»).
@export var label := ""

var speed := 0.0
## The carrier's object_id while lifted (`LIFT_FALL` falling), else empty.
var lift := ""

var _accel := 0.0
var _max := 0.0
var _friction := 0.0
var _length := 112.0
var _body := 48.0
var _deck_h := 12.0
var _wheel := 10.0
var _radius := 80.0
var _fall_accel := 0.5
var _fall_max := 20.0
var _deck: AnimatableBody2D
## Neighbours found once, after the room is in the tree (its parts never change).
var _rails_node: CartRails
var _stone: Node
var _stops: Array = []
var _others: Array = []
var _found := false
## What the last drawing showed: [braked, distance].
var _drawn: Array = []


func _init() -> void:
	configure(Content.objects().get("rail_cart", {}), Content.time())


## Seconds of the world clock (D96) into steps of a world tick.
func configure(data: Dictionary, time_data: Dictionary) -> void:
	var ticks := Content.world_ticks_per_second(time_data)
	_accel = float(data.get("accel_px", 300)) / (ticks * ticks)
	_max = float(data.get("max_speed_px", 400)) / ticks
	_friction = float(data.get("friction_px", 200)) / (ticks * ticks)
	_length = float(data.get("length_px", 112))
	_body = float(data.get("body_px", 48))
	_deck_h = float(data.get("deck_px", 12))
	_wheel = float(data.get("wheel_radius_px", 10))
	_radius = float(data.get("interact_radius_px", 96))
	_fall_accel = float(data.get("fall_accel_px", 1800)) / (ticks * ticks)
	_fall_max = float(data.get("fall_max_px", 1500)) / ticks


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("rail_cart")
	add_to_group("stone_catcher")
	add_to_group("plate_weight")
	_make_deck()
	_place()


func capture_state() -> Dictionary:
	return {"seg": segment, "d": distance, "v": speed, "braked": braked,
		"lift": lift, "at": position, "wood": wood}


func restore_state(state: Dictionary) -> void:
	segment = str(state["seg"])
	distance = float(state["d"])
	speed = float(state["v"])
	braked = bool(state["braked"])
	lift = str(state.get("lift", ""))
	wood = bool(state.get("wood", wood))
	if lift != "":
		_move_to(state.get("at", position) as Vector2)
	else:
		_place()


func simulate_tick(_tick: int) -> void:
	if lift == LIFT_FALL:
		_fall()
		return
	if lift != "":
		return
	var rails := _rails()
	if rails == null or braked:
		return
	# Standing at its buffer it has nowhere to go (the cheap common case).
	if speed == 0.0 and distance > 0.0 and distance >= rails.track.length(segment):
		return
	var state := capture_state()
	var fork: Dictionary = rails.fork
	if not fork.is_empty():
		state = CartRoll.at_fork(state, str(fork["main"]), str(fork["side"]), rails.fork_thrown())
	var limit := CartRoll.nearest_limit(float(state["d"]), _limits(rails, str(state["seg"]), float(state["d"])))
	restore_state(CartRoll.step(rails.track, state, _accel, _max, _friction, limit))


func on_time_direction_changed(_direction: int) -> void:
	pass


## A cart never blocks her (she passes in front of it).
func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## E by a braked cart lets its brake go; a cart already free offers nothing.
func interaction_candidate() -> Dictionary:
	if not braked:
		return {"id": object_id, "position": global_position, "radius": -1.0}
	return {"id": object_id, "position": global_position + Vector2(0.0, -_body / 2.0), "radius": _radius}


func get_interaction_change(_room_objects: Array) -> Array:
	if not braked:
		return []
	return [{"id": object_id, "state": {"braked": false}}]


## Where it stops: the closed stops on its segment, the cart ahead on it.
func _limits(rails: Node, seg: String, d: float) -> Array:
	var limits: Array = []
	_find_neighbours()
	for stop: RailStop in _stops:
		if stop.holds(seg):
			limits.append(stop.distance)
	for other: RailCart in _others:
		if other.lift == "" and other.segment == seg and other.distance > d:
			limits.append(other.distance - (_length + other._length) / 2.0)
	return limits


## True while the cart rolls (for the look and the sound).
func is_rolling() -> bool:
	return speed > 0.0 and lift == ""


## A carrier (the hook, the pan) holds it at `point`, room px.
func hold(carrier_id: String, point: Vector2) -> void:
	lift = carrier_id
	speed = 0.0
	_move_to(point)


## A carrier sets it down on its rails: `segment` at `d`.
func put(seg: String, d: float) -> void:
	lift = ""
	segment = seg
	distance = d
	speed = 0.0
	_place()


## The hook lost its pressure: the cart falls down the shaft.
func drop() -> void:
	lift = LIFT_FALL
	speed = 0.0


## It stands still at the end of `seg` on its rails (a station, the pan).
func stands_at_end(seg: String) -> bool:
	var rails := _rails()
	return lift == "" and segment == seg and rails != null and speed == 0.0 \
		and distance >= rails.track.length(seg) - CartRoll.HOLD_EPS


## It stands still at the start of `seg` on its rails (the cradle UP).
func stands_at_start(seg: String) -> bool:
	return lift == "" and segment == seg and speed == 0.0 and distance <= CartRoll.HOLD_EPS


## Falls down the shaft onto the end of `drop_segment`, or onto a cart
## standing there.
func _fall() -> void:
	var rails := _rails()
	if rails == null or not rails.track.has(drop_segment):
		return
	var length := rails.track.length(drop_segment)
	var floor_y := rails.track.point_at(drop_segment, length).y
	var on_cart := false
	_find_neighbours()
	for other: RailCart in _others:
		if other.stands_at_end(drop_segment):
			floor_y = minf(floor_y, other.position.y - _wheel * 2.0 - other._body)
			on_cart = true
	speed = minf(speed + _fall_accel, _fall_max)
	var y := position.y + speed
	if y < floor_y:
		_move_to(Vector2(position.x, y))
	elif on_cart:
		speed = 0.0
		_move_to(Vector2(position.x, floor_y))
	else:
		put(drop_segment, length)


## Stone K lies in it.
func is_heavy() -> bool:
	_find_neighbours()
	var stone := _stone if _stone != null else _find(stone_id)
	return stone != null and stone.has_method("in_catcher") and bool(stone.call("in_catcher", object_id))


## Group `stone_catcher`: the tub, room px.
func catch_rect() -> Rect2:
	return Rect2(position + Vector2(-_length / 2.0, -_body - _wheel), Vector2(_length, _body + _wheel))


## Where the stone's middle rests in the tub, room px.
func stone_point() -> Vector2:
	return position + Vector2(0.0, -_wheel - _deck_h - 26.0)


## Group `plate_weight`: a heavy cart presses the plate under its wheels.
func presses_plate(plate_top: Rect2) -> bool:
	var wheels := Rect2(position + Vector2(-_length / 2.0, -_wheel * 2.0), Vector2(_length, _wheel * 2.0 + 12.0))
	return wheels.intersects(plate_top) and is_heavy()


## Her rect stands on the cart's floor.
func carries(rect: Rect2) -> bool:
	var floor_y := position.y - _wheel - _deck_h
	return absf(rect.end.y - floor_y) <= 8.0 and rect.end.x > position.x - _length / 2.0 and rect.position.x < position.x + _length / 2.0


func _place() -> void:
	var rails := _rails()
	if rails == null or rails.track == null or not rails.track.has(segment):
		return
	_move_to(rails.track.point_at(segment, distance))


func _move_to(at: Vector2) -> void:
	var look := [braked, distance, wood]
	if at != position:
		position = at
		_stone_follows()
	if _deck != null and _deck.is_inside_tree() and _deck.global_position != global_position:
		_deck.global_position = global_position
	if look != _drawn:
		_drawn = look
		queue_redraw()


## Stone K lying in the tub goes where the tub goes, the same tick.
func _stone_follows() -> void:
	if _stone != null and _stone.has_method("follow") and is_heavy():
		_stone.call("follow")


func _rails() -> CartRails:
	_find_neighbours()
	return _rails_node if _rails_node != null else _find(rails_id) as CartRails


## Kept once the whole room is ready (carts after this one join their group
## only in their own `_ready`); before that (the prologue runs in the room's
## last child's `_ready`) looked up again on every call.
func _find_neighbours() -> void:
	if _found or not is_inside_tree():
		return
	var room := get_parent()
	_found = room.is_node_ready()
	_rails_node = _find(rails_id) as CartRails
	_stone = _find(stone_id)
	_stops.clear()
	_others.clear()
	for node in get_tree().get_nodes_in_group("rail_stop"):
		if room.is_ancestor_of(node):
			_stops.append(node)
	for node in get_tree().get_nodes_in_group("rail_cart"):
		if node != self and room.is_ancestor_of(node):
			_others.append(node)


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
	return null


## The floor of the tub: one-way, so she lands in it and rides, and walks
## through the cart otherwise.
func _make_deck() -> void:
	_deck = AnimatableBody2D.new()
	_deck.name = "Deck"
	_deck.sync_to_physics = true
	_deck.collision_layer = 1
	_deck.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(_length - 16.0, 8.0)
	shape.shape = rect
	shape.one_way_collision = true
	shape.position = Vector2(0.0, -_wheel - _deck_h + 4.0)
	_deck.add_child(shape)
	# Its own transform (top level): a synced body only follows changes of its
	# own position, never its parent's, so `_move_to` moves it explicitly.
	_deck.top_level = true
	add_child(_deck)
	_deck.global_position = global_position


func _draw() -> void:
	var half := _length / 2.0
	var bottom := -_wheel
	var top := bottom - _body
	var has_skin := get_node_or_null("Skin") != null
	if not has_skin:
		var tub := PackedVector2Array([Vector2(-half, top), Vector2(half, top), Vector2(half - 10.0, bottom), Vector2(-half + 10.0, bottom)])
		draw_colored_polygon(tub, TUB_COLOR)
		draw_rect(Rect2(Vector2(-half + 6.0, top + 4.0), Vector2(_length - 12.0, 6.0)), INNER_COLOR)
	if wood:
		for i in 4:
			var at := Vector2(-half + 22.0 + float(i) * 22.0, top - 6.0 + float(i % 2) * 4.0)
			draw_line(at + Vector2(-10.0, 0.0), at + Vector2(10.0, 0.0), WOOD_COLOR, 12.0)
			draw_circle(at + Vector2(10.0, 0.0), 6.0, WOOD_END)
	if not has_skin:
		draw_line(Vector2(-half, top), Vector2(half, top), RIM_COLOR, 4.0)
		for x: float in [-half + 8.0, -8.0, half - 22.0]:
			draw_circle(Vector2(x + 7.0, top + 18.0), 2.5, RIVET_COLOR)
	var axle := half - 22.0
	for x: float in [-axle, axle]:
		var hub := Vector2(x, -_wheel)
		draw_circle(hub, _wheel, WHEEL_COLOR)
		var spoke := Vector2.RIGHT.rotated(distance / _wheel) * (_wheel - 2.0)
		draw_line(hub - spoke, hub + spoke, RIVET_COLOR, 2.0)
	# The brake: a shoe on the back wheel and its handle, up while it holds.
	var shoe := Vector2(axle + _wheel + 2.0, -_wheel)
	if braked:
		draw_rect(Rect2(shoe + Vector2(0.0, -8.0), Vector2(6.0, 16.0)), BRAKE_COLOR)
		draw_line(shoe + Vector2(3.0, -8.0), shoe + Vector2(14.0, -_body - 8.0), BRAKE_COLOR, 4.0)
		draw_circle(shoe + Vector2(14.0, -_body - 8.0), 5.0, BRAKE_COLOR)
	elif not has_skin:
		draw_line(shoe + Vector2(8.0, -4.0), shoe + Vector2(26.0, -12.0), BRAKE_OFF_COLOR, 3.0)
	if label != "" and not has_skin:
		draw_string(ThemeDB.fallback_font, Vector2(-half + 12.0, top + 36.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, RIM_COLOR)
