class_name WorldBackdrop
extends Node2D
## The painted room (D131): one Gemini picture of the whole room in place of
## the kit pieces of `WorldBack` and `WorldGround`. It lies on a canvas layer of
## its own behind the level, so the room's darkness (`CanvasModulate` of
## `WorldLight`) does not dim it twice: the picture is already dark. Its light
## is its own: the dark picture everywhere, the lit picture through a soft cone
## under every lamp, as bright as `WorldLight` says the lamp is now — it
## flickers, dies when the lamp falls and comes back under Shift; while the
## room shakes the cone swings with its lamp and drops with a falling one
## (`WorldLight.bulb_at`, `tilt`). Nodes of the
## level whose still parts the picture already has (`painted` of
## `world.backdrop`) are told to draw only what moves (`use_backdrop`); those
## drawn by code get the picture's light too (`use_picture_light`, the shader
## `object_light.gdshader`, numbers `kit_objects.picture_light` of look.json):
## dim like the wall behind them in the dark, warm under a lamp's cone, a
## little soft like the picture (24.11, level 01 notes).
## The lamps hang in the near plane (D258): with `cone.far` below 1 a cone lights
## the far plane of the picture (the hall's air, the back wall) only that much;
## the near plane is the level's solid cells and bodies and a band of
## `cone.near_band_px` above every floor (`near_mask`).
## Decoration only: nothing is recorded, nothing collides.

const MAX_LAMPS := 8
const SHADER := preload("res://art/world/backdrop.gdshader")
const OBJECT_SHADER := preload("res://art/world/object_light.gdshader")

## The level's id in levels.json.
@export var level_id := ""
## The room's lamps (their brightness lights the cones).
@export var light_path := NodePath("../../WorldLight")

var layer: CanvasLayer
var picture: Node2D
## Foreground strips of the same painted picture drawn over the heroine so she
## walks through painted doorways instead of over their front jambs.
var fg_layer: CanvasLayer
var fg_picture: Node2D
var _foreground: Array[Rect2] = []
var _data: Dictionary
var _lit: Texture2D
var _rect := Rect2()
var _material: ShaderMaterial
var _bulbs := PackedVector2Array()
## Near plane of the room (D258): 1 on floors, walls and what stands on them,
## 0 in the hall's air; MASK_PER_CELL texels a cell from the level's origin.
var near_mask: Image
const MASK_PER_CELL := 4
## The light of the picture for the objects drawn over it (`use_picture_light`).
var object_material: ShaderMaterial


func _ready() -> void:
	var layout := WorldData.layout(WorldData.entry(level_id))
	_data = WorldData.backdrop(layout)
	if _data.is_empty():
		return
	_lit = load(str(_data.get("lit", ""))) as Texture2D
	var r: Array = _data.get("rect", [0, 0, 1, 1])
	_rect = Rect2(Vector2(float(r[0]), float(r[1])) * WorldData.CELL, Vector2(float(r[2]), float(r[3])) * WorldData.CELL)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("dark_picture", load(str(_data.get("dark", ""))) as Texture2D)
	var cone: Dictionary = _data.get("cone", {})
	for key: String in ["top_px", "spread", "length_px", "soft", "above_px"]:
		if cone.has(key):
			_material.set_shader_parameter(key, float(cone[key]))
	var ceiling := WorldData.ceiling(layout)
	for lamp: Variant in layout.get("lamps", []):
		if _bulbs.size() < MAX_LAMPS and lamp is Dictionary:
			_bulbs.append(WorldData.lamp_at(lamp, ceiling))
	_material.set_shader_parameter("lamp_count", _bulbs.size())
	var far := float(cone.get("far", 1.0))
	_material.set_shader_parameter("far_light", far)
	if far < 1.0:
		near_mask = _build_near_mask(float(cone.get("near_band_px", 96.0)))
		if near_mask != null:
			_material.set_shader_parameter("near_mask", ImageTexture.create_from_image(near_mask))
			var cell := float(WorldData.CELL) / float(MASK_PER_CELL)
			_material.set_shader_parameter("mask_size_px", Vector2(near_mask.get_size()) * cell)
	object_material = ShaderMaterial.new()
	object_material.shader = OBJECT_SHADER
	for key: String in ["top_px", "spread", "length_px", "soft", "above_px", "lamp_count"]:
		object_material.set_shader_parameter(key, _material.get_shader_parameter(key))
	var look := ObjectLook.of("picture_light")
	object_material.set_shader_parameter("dark", ObjectLook.number(look, "dark", 0.35))
	object_material.set_shader_parameter("lit_color", ObjectLook.color(look, "lit_color", Color.WHITE))
	object_material.set_shader_parameter("soft_px", ObjectLook.number(look, "soft_px", 0.0))
	object_material.set_shader_parameter("lit_gain", ObjectLook.number(look, "lit_gain", 1.0))
	object_material.set_shader_parameter("haze_color", ObjectLook.color(look, "haze_color", Color.BLACK))
	object_material.set_shader_parameter("haze", ObjectLook.number(look, "haze", 0.0))
	object_material.set_shader_parameter("yellow_keep", ObjectLook.number(look, "yellow_keep", 0.0))
	# Behind the level, moving with its camera, out of reach of its darkness.
	layer = CanvasLayer.new()
	layer.name = "BackdropLayer"
	layer.layer = -1
	layer.follow_viewport_enabled = true
	add_child(layer)
	picture = Node2D.new()
	picture.name = "Picture"
	picture.material = _material
	# The pictures are bigger than the screen shows them at the start zoom
	# (D185): mipmaps keep them from shimmering when the camera pulls back.
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.draw.connect(_draw_picture)
	layer.add_child(picture)
	var fg_raw: Variant = _data.get("foreground", [])
	if fg_raw is Array:
		for item: Variant in fg_raw:
			if item is Array and (item as Array).size() == 4:
				_foreground.append(Rect2(float(item[0]), float(item[1]), float(item[2]), float(item[3])))
	if not _foreground.is_empty():
		fg_layer = CanvasLayer.new()
		fg_layer.name = "BackdropForeground"
		fg_layer.layer = 1
		fg_layer.follow_viewport_enabled = true
		add_child(fg_layer)
		fg_picture = Node2D.new()
		fg_picture.name = "Foreground"
		fg_picture.material = _material
		fg_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		fg_picture.draw.connect(_draw_foreground)
		fg_layer.add_child(fg_picture)
	_follow_level.call_deferred()
	_paint_nodes()
	_shine()


func _process(_delta: float) -> void:
	_shine()


## How bright the cone of every lamp is now, 0..1 (what the shader gets).
func lamp_weights() -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	var light := get_node_or_null(light_path) as WorldLight
	for i in _bulbs.size():
		weights.append(clampf(light.shine(i), 0.0, 1.0) if light != null else 1.0)
	return weights


## Where the cone of every lamp starts now, room px: the swinging or falling
## bulb of `WorldLight`, the lamp at rest without it.
func lamp_bulbs() -> PackedVector2Array:
	var light := _moving_light()
	if light == null:
		return _bulbs.duplicate()
	var out := PackedVector2Array()
	for i in _bulbs.size():
		out.append(light.bulb_at(i))
	return out


## How far the cone of every lamp leans from the plumb now, radians.
func lamp_tilts() -> PackedFloat32Array:
	var light := _moving_light()
	var out := PackedFloat32Array()
	for i in _bulbs.size():
		out.append(light.tilt(i) if light != null else 0.0)
	return out


## The room's lamps once they are ready to say where they are, else null.
func _moving_light() -> WorldLight:
	var light := get_node_or_null(light_path) as WorldLight
	return light if light != null and light.is_node_ready() else null


func _shine() -> void:
	if _material == null:
		return
	var weights := lamp_weights()
	var tilts := lamp_tilts()
	var padded := PackedFloat32Array()
	padded.resize(MAX_LAMPS)
	var leaning := PackedFloat32Array()
	leaning.resize(MAX_LAMPS)
	for i in weights.size():
		padded[i] = weights[i]
		leaning[i] = tilts[i]
	var bulbs := _padded(lamp_bulbs(), Vector2.ZERO)
	for target: ShaderMaterial in [_material, object_material]:
		target.set_shader_parameter("lamp_shine", padded)
		target.set_shader_parameter("lamp_at", bulbs)
		target.set_shader_parameter("lamp_tilt", leaning)


func _draw_picture() -> void:
	if _lit != null:
		picture.draw_texture_rect(_lit, _rect, false)


func _draw_foreground() -> void:
	if _lit == null or _rect.size.x <= 0.0 or _rect.size.y <= 0.0:
		return
	var tex_size := Vector2(_lit.get_size())
	for piece: Rect2 in _foreground:
		var src_pos := (piece.position - _rect.position) / _rect.size * tex_size
		var src_size := piece.size / _rect.size * tex_size
		fg_picture.draw_texture_rect_region(_lit, piece, Rect2(src_pos, src_size))


## Mirrors this backdrop into a secondary `SubViewport` (e.g. `FloorWindow`),
## because a `CanvasLayer` only renders in its own viewport even when `world_2d`
## is shared.
func attach_to_viewport(viewport: SubViewport) -> void:
	if viewport == null or _lit == null or _material == null:
		return
	if viewport.get_node_or_null("BackdropLayer") != null:
		return
	var level := get_parent() as Node2D
	var sub_layer := CanvasLayer.new()
	sub_layer.name = "BackdropLayer"
	sub_layer.layer = -1
	sub_layer.follow_viewport_enabled = true
	viewport.add_child(sub_layer)
	var sub_picture := Node2D.new()
	sub_picture.name = "Picture"
	sub_picture.material = _material
	sub_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if level != null:
		sub_picture.transform = level.global_transform
	sub_picture.draw.connect(func() -> void:
		if _lit != null:
			sub_picture.draw_texture_rect(_lit, _rect, false))
	sub_layer.add_child(sub_picture)


## The layer has no parent transform: it takes the level's own.
func _follow_level() -> void:
	var level := get_parent() as Node2D
	if level != null and picture != null:
		picture.transform = level.global_transform
		if fg_picture != null:
			fg_picture.transform = level.global_transform
		object_material.set_shader_parameter("level_origin", level.global_position)


func _paint_nodes() -> void:
	var nodes: Variant = _data.get("painted", {})
	var level := get_parent().get_parent() if get_parent() != null else null
	if not nodes is Dictionary or level == null:
		return
	for path: Variant in nodes:
		var node := level.get_node_or_null(NodePath(str(path)))
		var config := nodes[path] as Dictionary
		if node is CanvasItem and bool(config.get("hide", false)):
			# A plain node of the level (a ColorRect) the picture covers.
			(node as CanvasItem).visible = false
		elif node != null and node.has_method("use_backdrop"):
			node.call("use_backdrop", config)
			if node is CanvasItem and node.has_method("use_picture_light"):
				node.call("use_picture_light", object_material)
		else:
			push_error("world.backdrop.painted: %s is not a node of the level with use_backdrop" % path)


## 1 where the picture shows the near plane, 0 in the far plane, at a point
## of the room in px (the level's coordinates); 1 without a mask.
func near_at(room: Vector2) -> float:
	if near_mask == null:
		return 1.0
	var at := Vector2i((room * float(MASK_PER_CELL) / float(WorldData.CELL)).floor())
	if at.x < 0 or at.y < 0 or at.x >= near_mask.get_width() or at.y >= near_mask.get_height():
		return 0.0
	return near_mask.get_pixel(at.x, at.y).r


## The near plane from the level: the cells of its `Blocks`, every rectangle
## body that is its direct child (a mezzanine), and `band_px` above every top
## of them, where floors show their top face and things stand. Soft by one
## texel.
func _build_near_mask(band_px: float) -> Image:
	var level := get_parent().get_parent() if get_parent() != null else null
	var blocks := level.get_node_or_null("Blocks") as TileMapLayer if level != null else null
	if blocks == null:
		return null
	var used := blocks.get_used_rect()
	var per := MASK_PER_CELL
	var size := Vector2i(used.end.x * per, used.end.y * per)
	if size.x <= 0 or size.y <= 0:
		return null
	var solid := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	for c: Vector2i in blocks.get_used_cells():
		solid.fill_rect(Rect2i(c * per, Vector2i(per, per)), Color.WHITE)
	var texel := float(WorldData.CELL) / float(per)
	for child: Node in level.get_children():
		var body := child as StaticBody2D
		if body == null:
			continue
		for shape_node: Node in body.get_children():
			var shape := shape_node as CollisionShape2D
			if shape != null and shape.shape is RectangleShape2D:
				var half := (shape.shape as RectangleShape2D).size / 2.0
				var centre := body.position + shape.position
				var r := Rect2(centre - half, half * 2.0)
				solid.fill_rect(Rect2i(Vector2i((r.position / texel).floor()), Vector2i((r.size / texel).ceil())), Color.WHITE)
	var mask := solid.duplicate() as Image
	var band := int(ceil(band_px / texel))
	for x in size.x:
		for y in range(1, size.y):
			if solid.get_pixel(x, y).r > 0.5 and solid.get_pixel(x, y - 1).r < 0.5:
				mask.fill_rect(Rect2i(x, maxi(y - band, 0), 1, mini(band, y)), Color.WHITE)
	return mask


func _padded(points: PackedVector2Array, fill: Vector2) -> PackedVector2Array:
	var out := points.duplicate()
	while out.size() < MAX_LAMPS:
		out.append(fill)
	return out
