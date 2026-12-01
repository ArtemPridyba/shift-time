class_name HoistCrane
extends Node2D
## The crane of level 10 «Partner» v3 «Пуск» (card docs/levels/05_new.md,
## D244; С8 session 4): the hook in the shaft between the store's cradle UP
## and the cradle DOWN over the furnace's hopper, lever T in the cab. The rules
## are `HoistRules` (core/); this node reads its neighbours at the head (the
## carts at the stations, tank C of the `Plant`), carries the cart on the hook
## (`RailCart.hold`), sets it down where the hook arrives (`put`), drops it
## when the pressure gives out (`drop`), takes the pressure out of C and pours
## the wood of W2 into the hopper at DOWN. Under Shift the frames take the
## hook and its cart back, and she rides in the cart both ways.
##
## The node stays at the room's origin: every point is in room pixels.
## It must stand after the carts and the plant in the room (it moves the cart
## and takes from C last in a tick).
##
## State recorded: { "y": float, "to": int, "cart": String, "auto": bool }
## (see `HoistRules`).
##
## Temporal object contract: docs/architecture.md, section 4.1.

const IRON := Color("#3c4148")
const IRON_EDGE := Color("#6b717a")
const CABLE := Color("#8a9096")
## Everything she uses is worn signal yellow (D65): lever T.
const LEVER := Color("#d9b400")
const LEVER_BASE := Color("#4a4e55")

@export var object_id := "crane"
@export var rails_id := "rails"
@export var plant_id := "plant"
## The segments that start at UP (the cradle's fork) and the one that ends at DOWN.
@export var up_segments := PackedStringArray()
@export var down_segment := ""
## The cart's point (its rail point) at UP and at DOWN: one x, the shaft.
@export var up_point := Vector2.ZERO
@export var down_point := Vector2.ZERO
## Where the cable comes from: the trolley under the roof.
@export var top_y := 160.0
## Lever T: its floor point in the cab.
@export var lever_point := Vector2.ZERO
## The cradle UP: a grating over the shaft at the hall's floor, this wide
## (the shaft); 0 — none. One-way: she walks across the store over it, and the
## hook brings a cart (and her in it) up through it (С8 session 5).
@export var cradle_width := 0.0
## Lever T wears the colour of its purpose (`PartnerLook`, D279); empty keeps
## signal yellow.
@export var lever_role := ""

var rules := HoistRules.new()
var y := 0.0
var to := HoistRules.UP
var cart := ""
var auto := true

var _radius := 80.0
var _hook_over := 70.0
var _cradle_px := 12.0
var _carts: Array = []
var _found := false


func _init() -> void:
	_radius = float((Content.objects().get("hoist", {}) as Dictionary).get("interact_radius_px", 80))
	_cradle_px = float((Content.objects().get("hoist", {}) as Dictionary).get("cradle_px", 12))


func _ready() -> void:
	add_to_group("temporal")
	_configure({})
	var cart_data: Dictionary = Content.objects().get("rail_cart", {})
	_hook_over = float(cart_data.get("body_px", 48)) + float(cart_data.get("wheel_radius_px", 10)) * 2.0 + 6.0
	if cradle_width > 0.0:
		add_child(_cradle_body())


## The cradle UP as a one-way floor flush with the hall's floor.
func _cradle_body() -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "CradleUP"
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(cradle_width, _cradle_px)
	shape.shape = rect
	shape.one_way_collision = true
	shape.position = up_point + Vector2(0.0, _cradle_px / 2.0)
	body.add_child(shape)
	return body


func _configure(settings: Dictionary) -> void:
	var data: Dictionary = (Content.objects().get("hoist", {}) as Dictionary).duplicate()
	data.merge(settings, true)
	rules = HoistRules.from_data(data, Content.time(), maxf(down_point.y - up_point.y, 1.0))
	restore_state(HoistRules.start_state())


## Per-level settings: any number of `objects.hoist` in data/objects.json.
func apply_settings(settings: Dictionary) -> void:
	_configure(settings)


func capture_state() -> Dictionary:
	return {"y": y, "to": to, "cart": cart, "auto": auto}


func restore_state(state: Dictionary) -> void:
	var moved := float(state["y"]) != y or int(state["to"]) != to
	y = float(state["y"])
	to = int(state["to"])
	cart = str(state["cart"])
	auto = bool(state["auto"])
	if moved:
		queue_redraw()


func simulate_tick(tick: int) -> void:
	var plant := _find(plant_id)
	var here := _cart_at(rules.station_at(y)) if cart == "" else null
	var held := _cart(cart)
	var heavy_one := held if held != null else here
	var out := rules.step(capture_state(), {
		"tick": tick,
		"here": str(here.object_id) if here != null else "",
		"heavy": heavy_one != null and heavy_one.is_heavy(),
		"pressure": int(plant.get("c")) if plant != null else 0,
		"busy": _busy(int(out_to(capture_state()))),
	})
	restore_state(out)
	if int(out["spend"]) > 0 and plant != null:
		plant.call("spend_c", int(out["spend"]))
	var dropped := _cart(str(out["dropped"]))
	if dropped != null:
		dropped.drop()
	var riding := _cart(cart)
	if riding != null:
		riding.hold(object_id, hook_point())
	var landed := _cart(str(out["landed"]))
	if landed != null:
		_set_down(landed, rules.station_at(y), plant)


## The station the hook goes to once `auto` is taken into account.
func out_to(state: Dictionary) -> int:
	return HoistRules.DOWN if bool(state["auto"]) else int(state["to"])


func on_time_direction_changed(_direction: int) -> void:
	pass


## The hook never blocks her: she rides in the cart, not under it.
func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## E at lever T while the hook stands at a station sends it to the other one.
func interaction_candidate() -> Dictionary:
	var at := lever_point + Vector2(0.0, -32.0)
	return {"id": object_id, "position": at, "radius": _radius if rules.stands(capture_state()) else -1.0}


func get_interaction_change(_room_objects: Array) -> Array:
	if not rules.stands(capture_state()):
		return []
	return [{"id": object_id, "state": HoistRules.call_change(capture_state())}]


## Where the window of the other floor looks while the crane moves (`FloorWindow`).
func window_point() -> Vector2:
	return hook_point()


## The cart's point under the hook now, room px.
func hook_point() -> Vector2:
	return Vector2(up_point.x, up_point.y + y)


## The hook stands where T sent it.
func stands() -> bool:
	return rules.stands(capture_state())


func _set_down(one: RailCart, station: int, plant: Node) -> void:
	var rails := _find(rails_id) as CartRails
	if station == HoistRules.DOWN:
		var length := rails.track.length(down_segment) if rails != null else 0.0
		one.put(down_segment, length)
		if one.wood:
			one.wood = false
			if plant != null:
				plant.call("load_wood")
	elif not up_segments.is_empty():
		one.put(up_segments[0], 0.0)


## The cart standing at `station` (UP or DOWN), or null.
func _cart_at(station: int) -> RailCart:
	if station < 0:
		return null
	for one: RailCart in _all_carts():
		if str(one.object_id) == cart:
			continue
		if station == HoistRules.DOWN and one.stands_at_end(down_segment):
			return one
		if station == HoistRules.UP:
			for seg in up_segments:
				if one.stands_at_start(seg):
					return one
	return null


## Another cart stands at the station the hook goes to.
func _busy(station: int) -> bool:
	return _cart_at(station) != null


func _cart(id: String) -> RailCart:
	if id == "":
		return null
	for one: RailCart in _all_carts():
		if str(one.object_id) == id:
			return one
	return null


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
	var hook := hook_point() + Vector2(0.0, -_hook_over)
	# The cradle UP: an iron grating over the shaft.
	if cradle_width > 0.0:
		var grating := Rect2(up_point + Vector2(-cradle_width / 2.0, 0.0), Vector2(cradle_width, _cradle_px))
		draw_rect(grating, IRON)
		for i in int(cradle_width / 32.0) + 1:
			var x := grating.position.x + i * 32.0
			draw_line(Vector2(x, grating.position.y), Vector2(x, grating.end.y), IRON_EDGE, 2.0)
		draw_rect(grating, IRON_EDGE, false, 2.0)
	# The trolley under the roof, the cable and the hook's yoke.
	draw_rect(Rect2(Vector2(up_point.x - 56.0, top_y - 24.0), Vector2(112.0, 28.0)), IRON)
	draw_rect(Rect2(Vector2(up_point.x - 56.0, top_y - 24.0), Vector2(112.0, 28.0)), IRON_EDGE, false, 2.0)
	for dx: float in [-36.0, 36.0]:
		draw_line(Vector2(up_point.x + dx, top_y), hook + Vector2(dx * 0.9, -14.0), CABLE, 3.0)
	draw_rect(Rect2(hook + Vector2(-64.0, -16.0), Vector2(128.0, 14.0)), IRON)
	draw_rect(Rect2(hook + Vector2(-64.0, -16.0), Vector2(128.0, 14.0)), IRON_EDGE, false, 2.0)
	for dx: float in [-56.0, 56.0]:
		draw_line(hook + Vector2(dx, -2.0), hook + Vector2(dx, 18.0), IRON_EDGE, 4.0)
	# Lever T: forward (to the right) sends the hook down, back brings it up.
	var colour := LEVER if lever_role.is_empty() else PartnerLook.colour(lever_role)
	var base := Rect2(lever_point + Vector2(-18.0, -16.0), Vector2(36.0, 16.0))
	draw_rect(base, LEVER_BASE)
	draw_rect(Rect2(base.position, Vector2(base.size.x, 5.0)), colour)
	var lean := 0.5 if out_to(capture_state()) == HoistRules.DOWN else -0.5
	var pivot := lever_point + Vector2(0.0, -14.0)
	var tip := pivot + Vector2(0.0, -46.0).rotated(lean)
	draw_line(pivot, tip, PartnerLook.DARK, 10.0)
	draw_line(pivot, tip, colour, 6.0)
	draw_circle(tip, 9.0, PartnerLook.DARK)
	draw_circle(tip, 7.0, colour)
