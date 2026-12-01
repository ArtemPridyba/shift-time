class_name PartnerLinks
extends Node2D
## What drives what in level 10 v3 «Пуск» (D279, after Artem's play 1.12:
## «непонятно, какой рычаг что двигает»). From each lever and plate a dash and
## dot line runs to the machine it drives, in the colour of its purpose
## (`PartnerLook`): T to the crane, H to the cradle UP, D2 to the stop at UP,
## U down its rod to the stop by D1, D1 to the standpipe's valve, S to the pump
## or to the door, D3 to the pan's lock. While the control acts (a lever on, a
## plate pressed, the crane on its way) its line runs from the control to the
## machine by the world clock, so under Shift it runs back; idle, it stays
## faint and still. A badge with the same icon sits at both ends, and the
## machines the board names (pump, crane, light, door) wear their badge too,
## so the board, the machine and its lever read as one.
##
## Only the look: it reads the parts by their ids and records nothing.
##
## `links`: [{"id": control, "role": colour, "icon": badge by the control,
## optional "end_icon": badge on the machine, "points": room px
## from the control to the machine, optional "key" and "value" (the control
## acts while its state's `key` equals `value`, true by default; no key —
## always), or "method" (a method of the control whose result is compared to
## `value` instead), optional "also": [{"id", "key", "value"}] that must hold
## too}]. `badges`: [{"icon", "role", "at"}] on the machines.

@export var links: Array = []
@export var badges: Array = []

var _offset := 0.0
var _per_second := 48.0
var _speed := 90.0
var _width := 3.0
var _alpha := 0.95
var _idle := 0.4
var _active: Array[bool] = []
## The controls found by id.
var _nodes := {}


func _ready() -> void:
	add_to_group("world_clock")
	_per_second = Content.world_ticks_per_second(Content.time())
	_speed = PartnerLook.number("link_speed_px", 90.0)
	_width = PartnerLook.number("link_width_px", 3.0)
	_alpha = PartnerLook.number("link_alpha", 0.95)
	_idle = PartnerLook.number("link_idle_alpha", 0.4)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded


func on_world_tick(tick: int, _recorded: bool) -> void:
	_offset = float(tick) / _per_second * _speed
	queue_redraw()


func _process(_delta: float) -> void:
	var now: Array[bool] = []
	for entry: Dictionary in links:
		now.append(_acts(entry))
	if now != _active:
		_active = now
		queue_redraw()


## Whether the link of control `id` acts now (tests): the first link of it
## that does, else false.
func acts(id: String) -> bool:
	for entry: Dictionary in links:
		if str(entry.get("id", "")) == id and _acts(entry):
			return true
	return false


## The ids of the controls that have a link (tests).
func controls() -> Array:
	return links.map(func(e: Dictionary) -> String: return str(e.get("id", "")))


func _acts(entry: Dictionary) -> bool:
	if not _holds(entry):
		return false
	for also: Variant in entry.get("also", []):
		if also is Dictionary and not _holds(also as Dictionary):
			return false
	return true


func _holds(entry: Dictionary) -> bool:
	var node := _find(str(entry.get("id", "")))
	if node == null:
		return false
	var want: Variant = entry.get("value", true)
	var method := str(entry.get("method", ""))
	if not method.is_empty():
		return node.has_method(method) and node.call(method) == want
	var key := str(entry.get("key", ""))
	if key.is_empty():
		return true
	var state: Dictionary = node.call("capture_state")
	return state.get(key) == want


func _find(id: String) -> Node:
	var known: Variant = _nodes.get(id)
	if known is Node and is_instance_valid(known):
		return known
	var room := get_parent()
	if room == null or id.is_empty() or not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group("temporal"):
		if room.is_ancestor_of(node) and str(node.get("object_id")) == id:
			_nodes[id] = node
			return node
	return null


func _draw() -> void:
	for i in links.size():
		var entry: Dictionary = links[i]
		var points: PackedVector2Array = entry.get("points", PackedVector2Array())
		if points.size() < 2:
			continue
		var on := i < _active.size() and _active[i]
		var colour := PartnerLook.colour(str(entry.get("role", "")))
		PartnerLook.draw_link(self, points, Color(colour, _alpha if on else _idle), _offset if on else 0.0, _width)
		var shade := 1.0 if on else 0.7
		var icon := str(entry.get("icon", ""))
		if not icon.is_empty():
			PartnerLook.draw_badge(self, icon, points[0], 11.0, Color(PartnerLook.colour(PartnerLook.icon_role(icon)), shade))
		var end_icon := str(entry.get("end_icon", ""))
		if not end_icon.is_empty():
			PartnerLook.draw_badge(self, end_icon, points[points.size() - 1], 13.0, Color(PartnerLook.colour(PartnerLook.icon_role(end_icon)), shade))
	for badge: Variant in badges:
		if badge is Dictionary:
			var b := badge as Dictionary
			PartnerLook.draw_badge(self, str(b.get("icon", "")), b.get("at", Vector2.ZERO) as Vector2, float(b.get("radius", 18.0)), PartnerLook.colour(str(b.get("role", ""))))
