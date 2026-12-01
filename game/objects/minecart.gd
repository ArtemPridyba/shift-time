class_name Minecart
extends Node2D
## The minecart of level 04 (card docs/levels/04.md, D168): out of time, like
## the heroine. It is never recorded and Shift never turns it back: while Shift
## is held it rolls on at the same speed while the world around it rewinds.
## The ride itself is `CartRide`; this node draws the cart, reads the switches
## it reaches, carries the heroine and lets the plates feel its wheels.
##
## One tub on two wheels (D237): she sits in its back half, facing its front,
## her legs hidden by its near wall (drawn over her). At a bend each wheel
## follows its own piece of the rails and the tub lies on the chord between
## them (`CartRide.wheel_points`), so it turns smoothly. The time device is on
## her gauntlet only: the cart has none (D60 holds, D237).
##
## The heroine boards by landing in the tub of the parked cart (its seat floor
## is a floor only then); she gets off with a jump, at the ramp or at the
## station. Riding, she can only hold Shift.
##
## A level may ask for an intro ride (`objects.minecart.intro_ride` in its
## entry of data/levels.json, level 07, D191): at the start the empty cart
## leaves the park by itself, rides its way and comes back on the hoist, so the
## player sees where the way leads before boarding. A reset runs it again.
## Level 04 gives it as an object (D219): `{"segment", "distance_px",
## "hoist_after_seconds"}`: after that many seconds the hoist takes the empty
## cart from the park and lets it down onto the rails there, past the
## walkway's switches that still lead to dead ends.
##
## A level may also put a barrier at the end of the walkway over the park
## (`gate_rect`, D192): a wall while the cart is away, open while it stands
## parked, so nobody steps into the empty shaft.
##
## Numbers: `minecart` in data/objects.json.

const BODY_COLOR := Color("#6b5a48")
const BODY_EDGE := Color("#2e2620")
## Worn signal yellow: the rim of the tub she lands in (D65).
const RIM_COLOR := Color("#c9a400")
const INNER_COLOR := Color("#3a3029")
const RIVET_COLOR := Color("#8a7660")
const WHEEL_COLOR := Color("#2b2e33")
const CHAIN_COLOR := Color("#5a5f66")
const STOPPER_COLOR := Color("#b8352a")
## Where the parts of sheet P-04's hoist are in their pictures, as fractions
## of the picture: the left and right rollers' axles and the lug of the
## trolley; the top of the hook block's straps and the bow of the hook.
const TROLLEY_ROLLER := Vector2(0.26, 0.27)
const TROLLEY_ROLLER_RIGHT := 0.75
const TROLLEY_LUG := Vector2(0.5, 0.9)
const HOOK_EYE := 0.03
const HOOK_BOW := Vector2(0.49, 0.83)

@export var object_id := "minecart"
## The rails (`Rails`), a sibling.
@export var rails_path: NodePath
## The segment whose start is the park at the top of the ramp.
@export var park_segment := "ramp"
## The barrier at the end of the walkway, in the parent's coordinates; no area
## means no barrier.
@export var gate_rect := Rect2()
## The folding step on the shaft wall over the park, in the parent's
## coordinates (Artem 29.11): folded up against the wall while she is on foot
## (so a jump into the shaft never lands on it), it swings out when the hoist
## brings her back to the park in the tub. A jump up from the tub lands on it,
## a jump left from it reaches the walkway; a step back into the tub starts a
## new ride. It folds again once she is out of the shaft or rides. No area:
## no step.
@export var step_rect := Rect2()
## Recorded objects of the room the launch unlocks by the same pull (the press
## of level 04, D219): `{"locked": false}` through the room.
@export var starts_on_launch := PackedStringArray()

var ride: CartRide
## True when the level asks for the intro ride.
var intro_ride := false

var _params := {}
var _rider: Node2D = null
var _was_touching := false
var _deck: AnimatableBody2D
var _deck_shape: CollisionShape2D
var _hoist_rail_y := 0.0
var _clock := 0.0
var _intro_pending := false
## The intro from the hoist (level 04); empty for the intro from the park.
var _intro_hoist := {}
## Seconds left before the hoist takes the cart for the intro; -1 not yet.
var _intro_wait := -1.0
var _was_mode := CartRide.Mode.PARKED
var _in_intro := false
var _gate: StaticBody2D
var _gate_shape: CollisionShape2D
var _gate_bar: Control
## Pictures of sheet P-04 in a painted room (level 04), or null: drawn by code.
var _kit := {}
var _step: StaticBody2D
var _step_shape: CollisionShape2D
var _step_look: Node2D
## Whether the step is wanted out, and how far out it is (0 folded, 1 out).
var _step_wanted := false
var _step_out := 0.0
## The near wall of the tub, drawn over her.
var _wall: Node2D
## Where she landed in the tub, in the cart's own pixels, and how far she has
## slid from there to her seat (0..1).
var _landed := Vector2.ZERO
var _slide := 1.0


func _init() -> void:
	# After RoomTime (-50), before the player (0): she sits where the cart is
	# this tick, and the switches it meets have already moved.
	process_physics_priority = -40
	z_index = -1
	_params = Content.objects().get("minecart", {})


func _ready() -> void:
	add_to_group("minecart")
	for name: String in ["cart_tub", "cart_wheel", "cart_step", "barrier_bar", "hoist_trolley", "hoist_roller", "hoist_chain", "hoist_hook", "column", "switch_box"]:
		_kit[name] = ObjectLook.painted_picture(self, name)
	var rails := get_node_or_null(rails_path) as Rails
	var track := rails.track() if rails != null else RailTrack.from_data([])
	_hoist_rail_y = rails.hoist_rail_y if rails != null else 0.0
	ride = CartRide.new(track, _params, park_segment, rails.hoist_y if rails != null else 0.0)
	_make_deck()
	_make_wall()
	_make_gate()
	_make_step()
	var asked: Variant = _level_intro()
	intro_ride = (asked is bool and bool(asked)) or asked is Dictionary
	_intro_hoist = asked if asked is Dictionary else {}
	_intro_pending = intro_ride
	_apply()


## Back at the park with nobody on it: the room was reset.
func reset_ride() -> void:
	if _rider != null and is_instance_valid(_rider) and _rider.has_method("leave_carrier"):
		_rider.call("leave_carrier")
	_rider = null
	_was_touching = false
	_intro_pending = intro_ride
	_intro_wait = -1.0
	_in_intro = false
	_slide = 1.0
	_step_wanted = false
	_step_out = 0.0
	ride.park()
	_was_mode = ride.mode
	_apply()


func _physics_process(delta: float) -> void:
	_clock += delta
	if _slide < 1.0:
		var launch := _number("launch_seconds")
		_slide = minf(1.0, _slide + (delta / launch if launch > 0.0 else 1.0))
	if _intro_pending and _rider == null and ride.mode == CartRide.Mode.PARKED:
		_in_intro = true
		if _intro_hoist.is_empty():
			# The empty cart leaves by itself: the stopper drops, nobody aboard.
			_intro_pending = false
			_launch()
		else:
			_intro_from_hoist(delta)
	ride.step(delta, _leads_main)
	if ride.mode == CartRide.Mode.PARKED and _was_mode != CartRide.Mode.PARKED and not _intro_pending:
		_in_intro = false
	_was_mode = ride.mode
	_apply()
	_check_boarding()
	_update_step(delta)
	queue_redraw()
	_wall.queue_redraw()


## Back at the park with her aboard the step swings out; it folds once she
## rides off or has left the shaft for the walkway.
func _update_step(delta: float) -> void:
	if _step == null:
		return
	if _rider != null:
		_step_wanted = ride.mode == CartRide.Mode.PARKED and not _intro_pending
	elif _step_wanted:
		var player := _find_player()
		var parent := get_parent() as Node2D
		var feet := parent.to_local(player.global_position) if player != null and parent != null else Vector2.ZERO
		if player == null or feet.x < step_rect.position.x - step_rect.size.x - 64.0:
			_step_wanted = false
	var seconds := _number("step_seconds")
	var rate := delta / seconds if seconds > 0.0 else 1.0
	_step_out = move_toward(_step_out, 1.0 if _step_wanted else 0.0, rate)
	_step_shape.set_deferred("disabled", _step_out < 1.0)
	_step_look.queue_redraw()


## True while the step stands out from the wall and holds her.
func step_out() -> bool:
	return _step_out >= 1.0


## The intro from the hoist: the hoist comes for the cart after
## `hoist_after_seconds`.
func _intro_from_hoist(delta: float) -> void:
	if _intro_wait < 0.0:
		_intro_wait = float(_intro_hoist.get("hoist_after_seconds", 0.0))
		return
	_intro_wait -= delta
	if _intro_wait <= 0.0:
		_intro_pending = false
		ride.drop_from_hoist(str(_intro_hoist.get("segment", "")), float(_intro_hoist.get("distance_px", 0.0)))


## True from the start of the intro ride until the cart is back at the park.
func intro_running() -> bool:
	return _intro_pending or _in_intro


## True while the heroine rides it.
func has_rider() -> bool:
	return _rider != null


## Where her feet go, in global pixels: her seat in the tub, after she slid
## there from where she landed.
func seat_position() -> Vector2:
	var seat := Vector2(_number("seat_px"), -_number("seat_height_px"))
	return to_global(_landed.lerp(seat, smoothstep(0.0, 1.0, _slide)))


## Which way she looks while she rides: to the front of the cart, -1 left or
## 1 right (D237).
func rider_facing() -> float:
	return 1.0 if ride.facing().x > 0.0 else -1.0


func can_get_off() -> bool:
	return ride.can_get_off()


## She jumped off.
func get_off() -> void:
	_rider = null
	# She leaves from the tub: it boards her again only after a new landing.
	_was_touching = true


## What the camera needs while she rides: which way to look ahead.
func ride_view() -> Dictionary:
	return {"direction": ride.motion()}


## The wheels on the rails, in the parent's coordinates, for time plates under
## them (a plate's top lies on the rail): from one wheel to the other, a wheel
## high; empty while hoisted.
func wheel_rect() -> Rect2:
	if not ride.on_rails():
		return Rect2()
	var wheels := ride.wheel_points(_leads_main)
	var radius := _number("wheel_radius_px")
	var low := Vector2(minf(wheels[0].x, wheels[1].x) - radius, minf(wheels[0].y, wheels[1].y) - radius)
	var high := Vector2(maxf(wheels[0].x, wheels[1].x) + radius, maxf(wheels[0].y, wheels[1].y))
	return Rect2(low, high - low)


## The top of the tub's floor she lands on, in the parent's coordinates (the
## cart stands level at the park).
func seat_rect() -> Rect2:
	var back := _number("length_px") / 2.0 - 8.0
	var deck := _number("deck_px")
	return Rect2(position + Vector2(back - deck, -_number("seat_height_px")), Vector2(deck, 8.0))


func _leads_main(switch_id: String) -> bool:
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("rail_switch"):
		if room != null and room.is_ancestor_of(node) and str(node.get("object_id")) == switch_id:
			return bool(node.call("leads_main"))
	return true


func _apply() -> void:
	var wheels := ride.wheel_points(_leads_main)
	var at := (wheels[0] + wheels[1]) / 2.0
	var shake := ride.shake_px()
	if shake > 0.0:
		at += Vector2(sin(_clock * 71.0), cos(_clock * 53.0)) * shake
	position = at
	# Local +x points to the back of the cart: from the front wheel to the back.
	rotation = (wheels[1] - wheels[0]).angle()
	var parked := ride.mode == CartRide.Mode.PARKED and _rider == null and not _intro_pending
	if _deck_shape != null:
		_deck_shape.set_deferred("disabled", not parked)
	if _gate_shape != null:
		var shut := ride.mode != CartRide.Mode.PARKED or _intro_pending
		_gate_shape.set_deferred("disabled", not shut)
		_gate_bar.visible = shut


## True while the barrier at the end of the walkway stands closed.
func gate_closed() -> bool:
	return _gate_shape != null and (ride.mode != CartRide.Mode.PARKED or _intro_pending)


## She lands in the tub of the parked cart: she rides, the stopper drops.
func _check_boarding() -> void:
	var player := _find_player()
	if player == null:
		return
	var touching := false
	if ride.mode == CartRide.Mode.PARKED and _rider == null and not _intro_pending:
		var rect: Rect2 = player.call("body_rect")
		var deck := seat_rect()
		touching = absf(rect.end.y - deck.position.y) <= _number("board_px") \
				and rect.end.x > deck.position.x and rect.position.x < deck.end.x
		if touching and not _was_touching and player.has_method("board"):
			_landed = Vector2(to_local(player.global_position).x, -_number("seat_height_px"))
			_slide = 0.0
			_rider = player
			player.call("board", self)
			_launch()
	_was_touching = touching


## The stopper drops; the same pull starts what `starts_on_launch` names.
func _launch() -> void:
	if not ride.board():
		return
	var room_time := _room_time()
	if room_time == null:
		return
	for id in starts_on_launch:
		room_time.call("apply_change", id, {"locked": false})


func _room_time() -> Node:
	var room := get_parent()
	if room == null:
		return null
	for node in room.get_children():
		if node is RoomTime:
			return node
	return null


func _find_player() -> Node2D:
	var room := get_parent()
	for node in get_tree().get_nodes_in_group("player"):
		if room != null and room.is_ancestor_of(node) and node.has_method("body_rect"):
			return node as Node2D
	return null


## Her seat floor is a floor only while the cart stands parked with nobody in
## it: she lands on it to board.
func _make_deck() -> void:
	_deck = AnimatableBody2D.new()
	_deck.name = "Deck"
	_deck.sync_to_physics = false
	_deck.collision_layer = 1
	_deck.collision_mask = 0
	_deck_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(_number("deck_px"), 8.0)
	_deck_shape.shape = rect
	_deck_shape.one_way_collision = true
	_deck_shape.position = Vector2(_number("length_px") / 2.0 - 8.0 - _number("deck_px") / 2.0, -_number("seat_height_px") + 4.0)
	_deck.add_child(_deck_shape)
	add_child(_deck)


## The near wall of the tub: a child drawn over her (she is in front of the
## cart, which stands behind the room's things).
func _make_wall() -> void:
	_wall = Node2D.new()
	_wall.name = "Wall"
	_wall.z_as_relative = false
	_wall.z_index = 3
	_wall.draw.connect(_draw_wall)
	add_child(_wall)


## The folding step: a body of its own outside the cart's moving transform,
## hinged at the wall (the step's right edge).
func _make_step() -> void:
	if not step_rect.has_area():
		return
	_step = StaticBody2D.new()
	_step.name = "Step"
	_step.top_level = true
	_step.collision_layer = 1
	_step.collision_mask = 0
	_step_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = step_rect.size
	_step_shape.shape = rect
	_step_shape.one_way_collision = true
	_step_shape.disabled = true
	_step.add_child(_step_shape)
	_step_look = Node2D.new()
	_step_look.name = "Look"
	_step_look.draw.connect(_draw_step)
	_step.add_child(_step_look)
	add_child(_step)
	var parent := get_parent() as Node2D
	_step.global_position = parent.to_global(step_rect.get_center()) if parent != null else step_rect.get_center()


## The step's plate turns about its hinge at the wall: straight up folded,
## level out; a dark strut under it when out.
func _draw_step() -> void:
	var half := step_rect.size / 2.0
	var hinge := Vector2(half.x, 0.0)
	var angle := lerpf(-PI / 2.0, 0.0, _step_out)
	var plate := PackedVector2Array()
	for corner: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		plate.append(hinge + (corner - hinge).rotated(-angle))
	var picture: Texture2D = _kit.get("cart_step")
	if picture != null:
		# The step of sheet P-04: plate and bracket turn together about the hinge.
		var w := step_rect.size.x + 6.0
		_step_look.draw_set_transform(hinge, -angle, Vector2.ONE)
		_step_look.draw_texture_rect(picture, Rect2(-w + 4.0, -half.y, w, w * float(picture.get_height()) / float(picture.get_width())), false)
		_step_look.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if _step_out > 0.0:
		var tip := hinge + Vector2(-step_rect.size.x * 0.6, half.y).rotated(-angle)
		_step_look.draw_line(hinge + Vector2(0.0, 22.0), tip, BODY_EDGE, 3.0)
	_step_look.draw_colored_polygon(plate, RIM_COLOR)
	_step_look.draw_polyline(plate + PackedVector2Array([plate[0]]), BODY_EDGE, 2.0)


## The barrier: a body of its own outside the cart's moving transform.
func _make_gate() -> void:
	if not gate_rect.has_area():
		return
	_gate = StaticBody2D.new()
	_gate.name = "Gate"
	_gate.top_level = true
	_gate.collision_layer = 1
	_gate.collision_mask = 0
	_gate_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = gate_rect.size
	_gate_shape.shape = rect
	_gate.add_child(_gate_shape)
	var picture: Texture2D = _kit.get("barrier_bar")
	if picture != null:
		var bar := TextureRect.new()
		bar.texture = picture
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.stretch_mode = TextureRect.STRETCH_SCALE
		bar.modulate = Color(0.76, 0.72, 0.68)
		_gate_bar = bar
		# Extend slightly into the doorway lintel above and tuck inside the opening
		# behind the foreground jamb (collision stays gate_rect.size).
		_gate_bar.position = -gate_rect.size / 2.0 + Vector2(2.0, -14.0)
		_gate_bar.size = gate_rect.size + Vector2(-4.0, 14.0)
	else:
		var plain := ColorRect.new()
		plain.color = STOPPER_COLOR
		_gate_bar = plain
		_gate_bar.position = -gate_rect.size / 2.0
		_gate_bar.size = gate_rect.size
	_gate_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gate.add_child(_gate_bar)
	add_child(_gate)
	var parent := get_parent() as Node2D
	_gate.global_position = parent.to_global(gate_rect.get_center()) if parent != null else gate_rect.get_center()


## `objects.<id>.intro_ride` of this room's entry in data/levels.json: true,
## an object (the intro from the hoist) or false.
func _level_intro() -> Variant:
	var room := get_parent()
	var entry := Content.level_for_scene(room.scene_file_path if room != null else "")
	var settings: Variant = entry.get("objects", {})
	var mine: Variant = (settings as Dictionary).get(object_id, {}) if settings is Dictionary else {}
	return (mine as Dictionary).get("intro_ride", false) if mine is Dictionary else false


func _draw() -> void:
	var half := _number("length_px") / 2.0
	var body_h := _number("body_px")
	var axle := _number("wheelbase_px") / 2.0
	var radius := _number("wheel_radius_px")
	# The chain of the hoist while it carries the cart.
	if ride.mode == CartRide.Mode.HOISTED:
		var top := to_local(Vector2(global_position.x, _hoist_rail_y if _hoist_rail_y < global_position.y - body_h else 0.0))
		if _kit.get("hoist_hook") != null and _kit.get("hoist_trolley") != null and _kit.get("hoist_chain") != null:
			_draw_hoist(top, axle, body_h)
		else:
			_draw_hoist_plain(top, axle, body_h)
	# The far wall of the tub, seen inside above her seat.
	draw_colored_polygon(_tub(half, body_h, radius), INNER_COLOR)
	# Wheels, turning with the ride, on the rails at the ends of the chord.
	for x: float in [-axle, axle]:
		var hub := Vector2(x, -radius)
		var wheel: Texture2D = _kit.get("cart_wheel")
		if wheel != null:
			ObjectLook.draw_turned(self, wheel, hub, Vector2.ONE * (radius * 2.0 + 1.0), -ride.distance / radius)
			continue
		draw_circle(hub, radius, WHEEL_COLOR)
		var spoke := Vector2.RIGHT.rotated(-ride.distance / radius) * (radius - 2.0)
		draw_line(hub - spoke, hub + spoke, RIVET_COLOR, 2.0)
	# The stopper at the park, dropping when she boards.
	if ride.is_held():
		var drop := ride.stopper_fraction() * 26.0
		var stop_h := 26.0 - drop
		var stopper_tex: Texture2D = _kit.get("column")
		if stopper_tex != null and stop_h > 0.5:
			var stop_r := Rect2(Vector2(-half - 14.0, -26.0 + drop), Vector2(10.0, stop_h))
			KitTextures.draw_down(self, stopper_tex, stop_r, Color(0.85, 0.78, 0.72))
			var cap: Texture2D = _kit.get("switch_box")
			if cap != null and stop_h > 6.0:
				draw_texture_rect(cap, Rect2(Vector2(-half - 16.0, -26.0 + drop), Vector2(14.0, minf(12.0, stop_h))), false, Color(0.85, 0.72, 0.6))
		else:
			draw_rect(Rect2(Vector2(-half - 14.0, -26.0 + drop), Vector2(10.0, stop_h)), STOPPER_COLOR)


## The hoist drawn by code: two chains from the tub's corners to a hook block.
func _draw_hoist_plain(top: Vector2, axle: float, body_h: float) -> void:
	draw_line(Vector2(-axle, -body_h), top, CHAIN_COLOR, 3.0)
	draw_line(Vector2(axle, -body_h), top, CHAIN_COLOR, 3.0)
	draw_circle(top, 8.0, CHAIN_COLOR)


## The hoist of sheet P-04 (level 04): the trolley on the beam, its rollers
## turning as it travels, the chain from its lug down to the hook and two
## short slings from the hook's bow to the tub's corners. `top` is the
## middle of the beam over the cart.
func _draw_hoist(top: Vector2, axle: float, body_h: float) -> void:
	var trolley: Texture2D = _kit["hoist_trolley"]
	var chain: Texture2D = _kit["hoist_chain"]
	var hook: Texture2D = _kit["hoist_hook"]
	var roller: Texture2D = _kit.get("hoist_roller")
	var ts := trolley.get_size() / KitTextures.texel("hoist_trolley")
	var hs := hook.get_size() / KitTextures.texel("hoist_hook")
	var chain_w := chain.get_size().x / KitTextures.texel("hoist_chain")
	var whole := Rect2(Vector2.ZERO, chain.get_size())
	# The rollers' axles on the beam's middle line; the lug under the body.
	var corner := top - Vector2(TROLLEY_ROLLER.x * ts.x, TROLLEY_ROLLER.y * ts.y)
	var lug := corner + Vector2(TROLLEY_LUG.x * ts.x, TROLLEY_LUG.y * ts.y)
	# The hook hangs `sling_px` over the rim; close under the beam the chain
	# shortens to nothing and the slings take the rest.
	var bow_y := -body_h - _number("sling_px")
	var hook_top := maxf(bow_y - HOOK_BOW.y * hs.y, lug.y - HOOK_EYE * hs.y)
	bow_y = minf(hook_top + HOOK_BOW.y * hs.y, -body_h - 2.0)
	var hook_at := Vector2(top.x - HOOK_BOW.x * hs.x, hook_top)
	var bow := Vector2(top.x, bow_y)
	for x: float in [-axle, axle]:
		var to := Vector2(x, -body_h) - bow
		draw_set_transform(bow, to.angle() - PI / 2.0, Vector2.ONE)
		ObjectLook.draw_region_down(self, chain, whole, Rect2(-chain_w / 2.0, 0.0, chain_w, to.length()))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var drop := hook_top + HOOK_EYE * hs.y - lug.y
	if drop > 0.5:
		ObjectLook.draw_region_down(self, chain, whole, Rect2(lug.x - chain_w / 2.0, lug.y, chain_w, drop))
	draw_texture_rect(hook, Rect2(hook_at, hs), false)
	draw_texture_rect(trolley, Rect2(corner, ts), false)
	if roller == null:
		return
	var rs := roller.get_size() / KitTextures.texel("hoist_roller")
	var turn := global_position.x / maxf(rs.x / 2.0, 1.0)
	for fx: float in [TROLLEY_ROLLER.x, TROLLEY_ROLLER_RIGHT]:
		ObjectLook.draw_turned(self, roller, corner + Vector2(fx * ts.x, TROLLEY_ROLLER.y * ts.y), rs, turn)


## The near wall of the tub, over her legs: a trapezoid, wider at the top,
## with a worn yellow rim and rivets.
func _draw_wall() -> void:
	var half := _number("length_px") / 2.0
	var body_h := _number("body_px")
	var radius := _number("wheel_radius_px")
	var tub := _tub(half, body_h, radius)
	var picture: Texture2D = _kit.get("cart_tub")
	if picture != null:
		# The tub of sheet P-04: its rim on the body's top, its foot over the wheels' hubs.
		_wall.draw_texture_rect(picture, Rect2(-half - 2.0, -body_h - 2.0, 2.0 * half + 4.0, body_h - radius + 4.0), false)
		return
	_wall.draw_colored_polygon(tub, BODY_COLOR)
	_wall.draw_polyline(tub + PackedVector2Array([tub[0]]), BODY_EDGE, 3.0)
	_wall.draw_rect(Rect2(Vector2(-half + 1.0, -body_h), Vector2(2.0 * half - 2.0, 7.0)), RIM_COLOR)
	_wall.draw_line(Vector2(-half, -body_h), Vector2(half, -body_h), BODY_EDGE, 2.0)
	for i in 5:
		var x := lerpf(-half + 20.0, half - 20.0, float(i) / 4.0)
		_wall.draw_circle(Vector2(x, -body_h + 16.0), 2.5, RIVET_COLOR)
		_wall.draw_circle(Vector2(x * 0.92, -radius - 10.0), 2.5, RIVET_COLOR)


func _tub(half: float, body_h: float, bottom: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-half, -body_h), Vector2(half, -body_h),
		Vector2(half - 8.0, -bottom - 2.0), Vector2(-half + 8.0, -bottom - 2.0)])


func _number(key: String) -> float:
	var value: Variant = _params.get(key, 0.0)
	return float(value) if value is float or value is int else 0.0
