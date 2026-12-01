class_name FloorWindow
extends CanvasLayer
## The window of the other floor in level 10 v3 (card docs/levels/05.md:
## «когда на другом этаже что-то движется, всплывает окошко того этажа»). A
## small view in the top right corner of the screen, a second camera on the
## same world (`SubViewport` sharing the room's `World2D`, so the room's dark
## and its lamps show in it as on the screen). It opens while a watched part
## (`watch`: object ids — the crane, the carts, the pan and cage) moves on a
## floor (`floors`, room px) where she is not, looks at that part
## (`window_point()` of the part, else its position) and stays
## `window_hold_seconds` after the motion stops. Only the look.

@export var player_path := NodePath("../Player")
## The floors, room px: the hall over the boiler room.
@export var floors: Array[Rect2] = []
@export var watch := PackedStringArray()

var _last := {}
var _hold := 0.0
var _shown := 0.0
var _look_at := Vector2.ZERO
var _hold_seconds := 2.5
var _fade_seconds := 0.3
var _box: SubViewportContainer
var _view: SubViewport
var _camera: Camera2D
var _backdrop_attached := false


func _ready() -> void:
	layer = 40
	var data := Content.objects().get("partner_look", {}) as Dictionary
	_hold_seconds = float(data.get("window_hold_seconds", 2.5))
	_fade_seconds = float(data.get("window_fade_seconds", 0.3))
	var width := float(data.get("window_width_px", 420))
	_box = SubViewportContainer.new()
	_box.name = "Box"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.stretch = false
	_box.size = Vector2(width, round(width * 9.0 / 16.0))
	_box.modulate.a = 0.0
	_box.visible = false
	add_child(_box)
	_view = SubViewport.new()
	_view.name = "View"
	_view.size = Vector2i(_box.size)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_box.add_child(_view)
	_camera = Camera2D.new()
	_camera.zoom = Vector2.ONE * float(data.get("window_zoom", 0.45))
	_view.add_child(_camera)
	var frame := ReferenceRect.new()
	frame.border_color = Color("#4a4e55")
	frame.border_width = 3.0
	frame.editor_only = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.add_child(frame)


## Whether the window shows now (tests).
func is_open() -> bool:
	return _hold > 0.0


## Where it looks, room px (tests).
func looks_at() -> Vector2:
	return _look_at


## The floor `point` is on, its index in `floors`, or -1.
func floor_of(point: Vector2) -> int:
	for i in floors.size():
		if floors[i].has_point(point):
			return i
	return -1


func _process(delta: float) -> void:
	if _view.world_2d != get_viewport().world_2d:
		_view.world_2d = get_viewport().world_2d
	if not _backdrop_attached:
		var room := get_parent()
		var backdrop := room.get_node_or_null("WorldBack/Backdrop") as WorldBackdrop if room != null else null
		if backdrop != null:
			backdrop.attach_to_viewport(_view)
			_backdrop_attached = true
	var player := get_node_or_null(player_path)
	var hers := -1
	if player != null and player.has_method("body_rect"):
		var rect: Rect2 = player.call("body_rect")
		hers = floor_of(Vector2(rect.get_center().x, rect.end.y - 2.0))
	var moved := false
	for id in watch:
		var node := _find(id)
		if node == null:
			continue
		var state: Dictionary = node.call("capture_state")
		if _last.has(id) and _last[id] != state:
			var point: Vector2 = node.call("window_point") if node.has_method("window_point") else (node as Node2D).position
			var where := floor_of(point)
			if where >= 0 and hers >= 0 and where != hers:
				moved = true
				_look_at = point
		_last[id] = state
	_hold = _hold_seconds if moved else maxf(_hold - delta, 0.0)
	var target := 1.0 if _hold > 0.0 else 0.0
	_shown = move_toward(_shown, target, delta / maxf(_fade_seconds, 0.01))
	_box.visible = _shown > 0.0
	_box.modulate.a = _shown
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _box.visible else SubViewport.UPDATE_DISABLED
	var screen := get_viewport().get_visible_rect().size
	_box.position = Vector2(screen.x - _box.size.x - 16.0, 16.0)
	_camera.position = _look_at
	if not floors.is_empty() and _camera.limit_right == 10000000:
		var room := floors[0]
		for one in floors:
			room = room.merge(one)
		_camera.limit_left = int(room.position.x)
		_camera.limit_top = int(room.position.y)
		_camera.limit_right = int(room.end.x)
		_camera.limit_bottom = int(room.end.y)


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group("temporal"):
		if room.is_ancestor_of(node) and str(node.get("object_id")) == id:
			return node
	return null
