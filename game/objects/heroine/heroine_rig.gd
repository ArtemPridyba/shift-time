class_name HeroineRig
extends Node2D
## The heroine as a cutout doll (task Д5, D77): a tree of `Node2D` joints, one
## picture per part, every number from `data/heroine.json`. The rig's origin is
## between her feet; `set_facing(-1)` mirrors her. The indicator strip on the
## gauntlet is drawn by code in the time colour (D76), the cable from the
## battery to the gauntlet is a `Line2D` that sags.
##
## Motion: on the floor she stands or runs (the run by the distance walked), in
## the air she blends from the rise to the fall pose by her vertical speed;
## short overlays (press, land) turn only the parts they name; the walk out of
## the doorway bows her and brings her out of the dark. The gauntlet lights only
## her own body (`heroine_light.gdshader`): weak forward, stronger under Shift,
## with an even glow of the time colour and motes of time that spiral into the gauntlet (D80.1). After a second under
## Shift threads come in from beyond the screen edge by the same spiral, more
## and more the longer Shift is held (D85, `TimeThreads`). In forward time the
## strip and its light slowly breathe (D86). She never reads world time
## herself: the time device tells her through `set_time_light`.

const LIGHT_SHADER := preload("res://objects/heroine/heroine_light.gdshader")
const LOOK_SHADER := preload("res://objects/heroine/heroine_look.gdshader")
## How far a boot may go into a tread before it is lifted: the reach is
## exact to about this much.
const SINK_PX := 0.5

var _data: Dictionary = {}
## Joint node of each part: rotates the part around its pivot.
var _joints: Dictionary = {}
var _sprites: Dictionary = {}
var _body: Node2D
var _cable: Line2D
var _strip: HeroineStrip
var _pose := ""
## The angles and lift she has now, blending towards the pose she takes.
var _angles: Dictionary = {}
var _lift := 0.0
var _distance := 0.0
## The phase of the run or of the walk on stairs, in cycles.
var _phase := 0.0
## On a flight of stairs (D120), what the player told `step` this tick:
## `ground` (rig x -> rig y of the tread there), `at` (where she is in the
## room), `treads` (room x of the middle of every tread) and `flight` (room x
## of the flight's two ends). Empty on a plain floor and in the air.
var _footing: Dictionary = {}
var _walking := false
## A step on stairs (D143): the leg in the air (0, 1; -1: no step), the way she
## walks (+1 right, -1 left), where each foot stands in the room (the one in
## the air: where it left), where the swinging foot lands, where her middle is
## (room x) when the step starts and when it lands, how far the step has gone
## (0..1), and whether the flight goes up her way.
var _swing_leg := -1
var _step_dir := 0.0
var _planted_at: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _step_to := Vector2.ZERO
var _body_from_x := 0.0
var _body_to_x := 0.0
var _step_s := 0.0
var _climbing := false
## How far down her body is on stairs now, body px; it follows its target
## within `stairs.crouch_seconds`, so the pelvis does not jerk.
var _crouch_now := 0.0
var _delta := 0.0
## 1 while the lowest sole stands on the floor, 0 while the pelvis keeps its
## idle height in the air; blends like the angles.
var _ground := 1.0
## The lowest sole in the idle pose with the pelvis at its joint: the height the
## pelvis keeps in the air.
var _idle_sole := 0.0
var _was_on_floor := true
var _air_speed := 0.0
## The overlay that plays now ("" for none), how long it has played, and a
## weight that pins it for showcases (negative: by the clock).
var _overlay := ""
var _overlay_time := 0.0
var _overlay_pin := -1.0
var _exit := 0.0
var _material: ShaderMaterial
## The material of the whole doll: her brightness (D81).
var _look: ShaderMaterial
## [picture, part, scale]: every picture in the group and the joint it follows.
var _flat: Array = []
var _accent := Color("#7FE8FF")
## The time colour's light core and dark edge (D86).
var _core := Color("#FFFFFF")
var _edge := Color("#202020")
var _glow := 1.0
var _rewind := 0.0
## Her own time for the motes, in seconds: it always runs forward.
var _mote_time := 0.0
## The motes of time drawn over the doll (D80.1).
var _motes: Node2D
var _mote_list: Array[Dictionary] = []
## The trial far motes (D85.6) and the turn chosen for each of their trips.
var _far_list: Array[Dictionary] = []
var _far_swirls := {}
## The threads of time drawn under the motes (D85), and how long Shift has
## been held, in her seconds: the threads build up with it.
var _threads: Node2D
var _held := 0.0
## The turn chosen for each trip ("thread:trip"), so it never changes mid-way.
var _swirls := {}


## The showcase sets this before adding the rig: the parts at sheet size from
## `parts_dir/full`, sharp when the doll is drawn large. `sheet_parts` of
## heroine.json does the same for the game (D84).
var full_size := false
## True while she sits in the minecart (D237): standing still she takes the
## pose "sit" instead of "idle".
var seated := false
## True while the parts come from `parts_dir/full`, drawn with mipmaps and
## smoothing, so she stays sharp at any zoom of the camera (D84).
var _full := false


func _ready() -> void:
	if _body == null:
		build(HeroineData.load_data())


func build(data: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	_data = data
	_joints.clear()
	_sprites.clear()
	_full = full_size or bool(data.get("sheet_parts", false))
	# One group, so the look shader draws her as one picture (D81).
	var group := CanvasGroup.new()
	_look = ShaderMaterial.new()
	_look.shader = LOOK_SHADER
	group.material = _look
	_body = group
	_body.name = "Body"
	var scale_px := float(data.get("scale", 1.0))
	_body.scale = Vector2(scale_px, scale_px)
	add_child(_body)
	var parts: Dictionary = data.get("parts", {})
	var dir := _parts_dir(data)
	var far_tint := Color.from_string(String(data.get("far_tint", "#ffffff")), Color.WHITE)
	var bakes := {} if _full else HeroineData.bake_factors(data)
	var colors: Dictionary = Content.time_hud().get("colors", {})
	set_time_colours(Color.from_string(String(colors.get("accent", "#7FE8FF")), Color.CYAN),
		Color.from_string(String(colors.get("core", "")), Color(0, 0, 0, 0)),
		Color.from_string(String(colors.get("edge", "")), Color(0, 0, 0, 0)))
	_material = ShaderMaterial.new()
	_material.shader = LIGHT_SHADER
	for name in HeroineData.build_order(parts):
		var part: Dictionary = parts[name]
		var parent := String(part.get("parent", ""))
		var joint := Node2D.new()
		joint.name = name
		var at := _vec(part.get("at"))
		if parent == "":
			_body.add_child(joint)
			joint.position = at
		else:
			(_joints[parent] as Node2D).add_child(joint)
			joint.position = at - _vec((parts[parent] as Dictionary).get("pivot"))
		# A part may be drawn larger than on the sheet (the gauntlet reads at 94 px).
		var size := float(part.get("size", 1.0))
		joint.scale = Vector2(size, size)
		var sprite := _picture(dir, String(part.get("texture", "")), _vec(part.get("pivot")), bakes, float(part.get("top", 0.0)))
		sprite.name = "Picture_" + name
		if bool(part.get("far", false)):
			sprite.modulate = far_tint
		sprite.material = _material
		_joints[name] = joint
		_sprites[name] = sprite
	# The pictures are not children of their joints: they lie flat in the
	# group, in the order of their z, and follow their joints (`_sync`). Parts
	# with their own z_index would be drawn outside the group (D81).
	var order: Array = []
	for name: String in _sprites:
		order.append([int((parts[name] as Dictionary).get("z", 0)), order.size(), _sprites[name], name])
	_build_strip(data, order)
	_build_cable(data, order)
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	_flat.clear()
	for entry: Array in order:
		_body.add_child(entry[2] as Node2D)
		if entry[3] != "":
			_flat.append([entry[2], entry[3], (entry[2] as Node2D).scale])
	_mote_list = HeroineData.motes(data.get("light", {}))
	var far: Dictionary = (data.get("light", {}) as Dictionary).get("far_motes", {})
	_far_list = FarMotes.list(far) if bool(far.get("enabled", false)) else ([] as Array[Dictionary])
	_threads = Node2D.new()
	_threads.name = "Threads"
	_threads.draw.connect(_draw_threads)
	add_child(_threads)
	_motes = Node2D.new()
	_motes.name = "Motes"
	_motes.draw.connect(_draw_motes)
	add_child(_motes)
	_pose = ""
	_overlay = ""
	_exit = 0.0
	_angles = HeroineData.pose_angles(_data, "idle").duplicate()
	_lift = 0.0
	_ground = 1.0
	_footing = {}
	_phase = 0.0
	_apply_angles(_angles)
	_idle_sole = _sole_with_root_at_joint()
	set_pose("idle")
	_update_light(0.0)


func set_facing(facing: float) -> void:
	if _body == null:
		build(HeroineData.load_data())
	_body.scale.x = absf(_body.scale.y) * (-1.0 if facing < 0.0 else 1.0)
	_update_cable()


## Shows a pose at once, without blending: for showcases. The air poses keep
## the pelvis at its idle height, as in a jump.
func set_pose(pose: String) -> void:
	_pose = pose
	_angles = HeroineData.pose_angles(_data, pose).duplicate()
	_lift = HeroineData.pose_lift(_data, pose)
	var air: Dictionary = _data.get("air", {})
	_ground = 0.0 if pose in [String(air.get("rise", "")), String(air.get("fall", ""))] else 1.0
	_apply()


## Moves her by how she moves in the game: `velocity` is her real velocity in
## px/s. Running, the pose follows the distance walked, so the feet do not
## slide; standing she takes the idle pose, in the air the rise or the fall by
## her vertical speed. Poses blend over `run.blend_seconds`. Touching down after
## a fast fall plays the land overlay. On a flight of stairs the player gives
## `footing` (see `_footing`): she walks the stairs cycle and her feet stand on
## the treads (D120).
func step(velocity: Vector2, on_floor: bool, delta: float, footing := {}) -> void:
	var run: Dictionary = _data.get("run", {})
	var target_angles: Dictionary
	var target_lift: float
	var target_ground := 1.0
	_footing = footing if on_floor else {}
	_delta = delta
	if not on_floor or _footing.is_empty():
		_swing_leg = -1
		_crouch_now = 0.0
	if on_floor and absf(velocity.x) >= float(run.get("min_speed_px", 1.0)):
		_distance += absf(velocity.x) * delta
		var cycle := "run"
		var keys := "keys"
		if _footing.is_empty():
			_phase += absf(velocity.x) * delta / float(run.get("cycle_px", 1.0))
		else:
			cycle = "stairs"
			_walk_stairs(signf(velocity.x))
			keys = "keys_up" if _climbing else "keys_down"
		_phase = fposmod(_phase, 1.0)
		var key := HeroineData.run_pose(_data, _phase, cycle, keys)
		target_angles = key["angles"]
		target_lift = float(key["lift"])
		_pose = "run"
		_walking = true
	elif on_floor:
		var still := "sit" if seated else "idle"
		target_angles = HeroineData.pose_angles(_data, still)
		target_lift = HeroineData.pose_lift(_data, still)
		_pose = still
		_walking = false
		_swing_leg = -1
	else:
		var air := HeroineData.air_pose(_data, velocity.y)
		target_angles = air["angles"]
		target_lift = float(air["lift"])
		target_ground = 0.0
		_pose = "fall" if float(air["fall"]) > 0.5 else "jump"
		_air_speed = velocity.y
	if on_floor and not _was_on_floor:
		var land: Dictionary = (_data.get("overlays", {}) as Dictionary).get("land", {})
		if _air_speed >= float(land.get("min_speed_px", 0.0)):
			play("land")
	_was_on_floor = on_floor
	# On stairs the poses follow the cycle closer, so the feet land on time.
	var blend := float(run.get("blend_seconds", 0.0))
	if not _footing.is_empty():
		blend = float((_data.get("stairs", {}) as Dictionary).get("blend_seconds", blend))
	var k := 1.0 if blend <= 0.0 else 1.0 - exp(-delta / blend)
	_angles = HeroineData.blend_angles(_angles, target_angles, k)
	_lift = lerpf(_lift, target_lift, k)
	_ground = lerpf(_ground, target_ground, k)
	if _overlay != "" and _overlay_pin < 0.0:
		_overlay_time += delta
		if _overlay_time >= float(((_data.get("overlays", {}) as Dictionary).get(_overlay, {}) as Dictionary).get("seconds", 0.0)):
			_overlay = ""
	_apply()


## Starts a short overlay pose from `overlays` (press, land).
func play(overlay: String) -> void:
	if not (_data.get("overlays", {}) as Dictionary).has(overlay):
		return
	_overlay = overlay
	_overlay_time = 0.0
	_overlay_pin = -1.0
	_apply()


## Shows an overlay at a fixed weight (0..1), for showcases; "" clears it.
func set_overlay(overlay: String, weight: float) -> void:
	_overlay = overlay
	_overlay_time = 0.0
	_overlay_pin = weight
	_apply()


## The overlay that plays now, "" for none.
func overlay() -> String:
	return _overlay


## The walk out of the doorway: 1 as she steps out, 0 once she is out. Bows
## her by the exit pose and brings her from the dark tint to her own colours.
func set_exit(amount: float) -> void:
	_exit = clampf(amount, 0.0, 1.0)
	var dark := Color.from_string(String((_data.get("exit", {}) as Dictionary).get("dark", "#000000")), Color.BLACK)
	modulate = Color.WHITE.lerp(dark, smoothstep(0.0, 1.0, _exit))
	_apply()


## The gauntlet's light on her body: `glow` is the device's brightness (it
## flickers in rewind), `rewind` 0 in forward time and 1 under Shift (it fades
## in and out with the edges of the screen).
func set_time_light(glow: float, rewind: float) -> void:
	_glow = glow
	_rewind = clampf(rewind, 0.0, 1.0)


func _process(delta: float) -> void:
	_update_light(delta)


## The light's strength now: between `light.forward` and `light.rewind`.
func light_strength() -> float:
	var light: Dictionary = _data.get("light", {})
	var breath := (light.get("breath", {}) as Dictionary)
	var low := float(breath.get("low", 1.0))
	# Breathing keeps the same light on average: from low up to 2 - low.
	var forward := float(light.get("forward", 0.0)) * (low + 2.0 * (1.0 - low) * breath_amount())
	return lerpf(forward, float(light.get("rewind", 0.0)), _rewind) * _glow


## The time colour, its light core and its dark edge; a transparent core or
## edge is made from the colour.
func set_time_colours(accent: Color, core := Color(0, 0, 0, 0), edge := Color(0, 0, 0, 0)) -> void:
	_accent = accent
	_core = core if core.a > 0.0 else accent.lerp(Color.WHITE, 0.8)
	_edge = edge if edge.a > 0.0 else accent.lerp(Color.BLACK, 0.55)
	if _strip != null:
		_strip.color = strip_colour()


## The breath of the strip in forward time (D86): 0 at its dimmest, 1 at its
## brightest (as she starts), once every `light.breath.seconds`.
func breath_amount() -> float:
	var breath: Dictionary = (_data.get("light", {}) as Dictionary).get("breath", {})
	var seconds := float(breath.get("seconds", 0.0))
	if seconds <= 0.0:
		return 0.5
	return 0.5 + 0.5 * cos(TAU * _mote_time / seconds)


## The strip's colour now: breathing from the dark edge to the time colour in
## forward time, the light core under Shift.
func strip_colour() -> Color:
	var breath: Dictionary = (_data.get("light", {}) as Dictionary).get("breath", {})
	var low := float(breath.get("low", 1.0))
	var forward := _edge.lerp(_accent, low + (1.0 - low) * breath_amount())
	return forward.lerp(_core, _rewind)


## The even glow of the time colour over her body: 0 in forward time (D80.1).
func tint_strength() -> float:
	return float((_data.get("light", {}) as Dictionary).get("tint", 0.0)) * _rewind


func _update_light(delta: float) -> void:
	if _material == null:
		return
	var light: Dictionary = _data.get("light", {})
	_mote_time += delta
	_held = _held + delta if _rewind > 0.0 else 0.0
	if _strip != null:
		_strip.color = strip_colour()
	if _motes != null:
		_motes.queue_redraw()
		_threads.queue_redraw()
	var to_canvas := get_global_transform() if is_inside_tree() else transform
	var scale_px := absf(to_canvas.get_scale().y)
	_material.set_shader_parameter("light_pos", to_canvas * device_point())
	_material.set_shader_parameter("radius", float(light.get("radius_px", 1.0)) * scale_px)
	_material.set_shader_parameter("light", light_strength())
	_material.set_shader_parameter("accent", _accent)
	_update_look()


## Brightness of `look` in heroine.json (D81): she is never a black cut-out.
func _update_look() -> void:
	if _look == null:
		return
	var look: Dictionary = _data.get("look", {})
	_look.set_shader_parameter("gain", float(look.get("gain", 1.0)))
	_look.set_shader_parameter("gamma", float(look.get("gamma", 1.0)))
	_look.set_shader_parameter("accent", _accent)
	_look.set_shader_parameter("tint", tint_strength())


## A shader uniform of the whole doll's look, for tests.
func look_parameter(parameter: StringName) -> Variant:
	return _look.get_shader_parameter(parameter)


## The motes of time now, as offsets from the gauntlet and how bright each is
## (0..1); empty in forward time (D80.1).
func motes_now() -> Array[Dictionary]:
	var now: Array[Dictionary] = []
	if _rewind <= 0.0:
		return now
	var light: Dictionary = _data.get("light", {})
	for mote in _mote_list:
		var at := HeroineData.mote_at(light, mote, _mote_time)
		now.append({"offset": at["offset"], "alpha": float(at["along"]) * _rewind, "size": mote["size"]})
	return now


## The trial far motes now (D85.6): where each is in the rig's pixels, its
## radius there and how bright it is. Empty in forward time or when disabled.
func far_motes_now() -> Array[Dictionary]:
	var now: Array[Dictionary] = []
	if _rewind <= 0.0 or _far_list.is_empty() or _motes == null or not _motes.is_inside_tree():
		return now
	var spec: Dictionary = (_data.get("light", {}) as Dictionary).get("far_motes", {})
	var to_screen := _motes.get_global_transform_with_canvas()
	var back := to_screen.affine_inverse()
	var per_px := 1.0 / maxf(absf(to_screen.get_scale().y), 0.0001)
	var screen := _motes.get_viewport().get_visible_rect()
	var gauntlet := to_screen * device_point()
	var used := {}
	for i in _far_list.size():
		var mote := _far_list[i]
		var trip := FarMotes.trip(spec, i, mote, _mote_time)
		var start := TimeThreads.start_point(screen, float(trip["edge"]), float(spec.get("margin_px", 30.0))) - gauntlet
		var key := "%d:%d" % [i, int(trip["cycle"])]
		if not _far_swirls.has(key):
			_far_swirls[key] = TimeThreads.choose_swirl(spec, start, gauntlet, screen)
		used[key] = _far_swirls[key]
		var along := float(trip["along"])
		now.append({
			"at": back * (gauntlet + TimeThreads.offset(spec, start, along, float(_far_swirls[key]))),
			"radius": FarMotes.size_px(spec, mote, along) * per_px,
			"alpha": FarMotes.alpha(spec, along) * _rewind,
		})
	_far_swirls = used
	return now


## Under Shift small motes of the time colour spiral in from all around and
## vanish in the gauntlet: the device takes time from the world. They light
## nothing (D76).
func _draw_motes() -> void:
	# Rects of one texture: the whole swarm is one draw call (FPS, 24.11).
	var dot := KitTextures.dot()
	var centre := device_point()
	for mote in motes_now():
		var alpha := float(mote["alpha"])
		if alpha > 0.0:
			var at := centre + (mote["offset"] as Vector2)
			_dot(dot, at, float(mote["size"]) * 1.9, Color(_accent, alpha * 0.45))
			_dot(dot, at, float(mote["size"]) * 0.8, Color(_core, alpha))
	# The trial far motes (D85.6): a soft wide disc and a brighter middle.
	for far in far_motes_now():
		var alpha := float(far["alpha"])
		if alpha > 0.004:
			_dot(dot, far["at"] as Vector2, float(far["radius"]), Color(_accent, alpha * 0.45))
			_dot(dot, far["at"] as Vector2, float(far["radius"]) * 0.45, Color(_core, alpha))


func _dot(dot: Texture2D, at: Vector2, radius: float, color: Color) -> void:
	# The texture's rim is soft from 0.7 of its radius: a little larger, so
	# the dot looks as big as the circle it replaces.
	var r := radius * 1.15
	_motes.draw_texture_rect(dot, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, color)


## The threads out now (D85): the head of each on its way in (0..1), how far it
## has faded in, and where its trip starts as an offset from the gauntlet, in
## screen pixels. Empty in forward time and for the first second of Shift.
func threads_now() -> Array[Dictionary]:
	var now: Array[Dictionary] = []
	if _rewind <= 0.0 or _threads == null or not _threads.is_inside_tree():
		return now
	var spec: Dictionary = (_data.get("light", {}) as Dictionary).get("threads", {})
	var screen := _threads.get_viewport().get_visible_rect()
	var gauntlet := _threads.get_global_transform_with_canvas() * device_point()
	var used := {}
	for i in TimeThreads.count(spec, _held):
		var trip := TimeThreads.trip(spec, i, _mote_time)
		var fade := TimeThreads.fade_in(spec, i, _held) * _rewind
		if float(trip["along"]) < 0.0 or fade <= 0.0:
			continue
		var start := TimeThreads.start_point(screen, float(trip["edge"]), float(spec.get("margin_px", 40.0))) - gauntlet
		var key := "%d:%d" % [i, int(trip["cycle"])]
		if not _swirls.has(key):
			_swirls[key] = TimeThreads.choose_swirl(spec, start, gauntlet, screen)
		used[key] = _swirls[key]
		now.append({"head": trip["along"], "fade": fade, "start": start, "swirl": _swirls[key]})
	_swirls = used
	return now


## Under Shift soft threads whirl in from beyond the screen edge, clockwise,
## into the gauntlet (D85.5): very wide and faint at the edge, narrowing on
## the way, sharp only near the gauntlet, where the eye should be. Each is a
## feathered strip (clear at its sides) with a thin core that shows near the
## gauntlet. They light nothing (D76).
func _draw_threads() -> void:
	var spec: Dictionary = (_data.get("light", {}) as Dictionary).get("threads", {})
	var to_screen := _threads.get_global_transform_with_canvas()
	var back := to_screen.affine_inverse()
	var per_px := 1.0 / maxf(absf(to_screen.get_scale().y), 0.0001)
	var gauntlet := to_screen * device_point()
	var soft := _accent.lerp(_core, 0.2)
	# Every strip goes into one of two triangle arrays, the bodies and over
	# them the cores: two draw calls for all threads, not two per thread.
	var bodies := [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var cores := [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	for thread in threads_now():
		var head := float(thread["head"])
		var points := TimeThreads.trail(spec, thread["start"] as Vector2, head, float(thread["swirl"]))
		var centres := PackedVector2Array()
		var wide := PackedFloat32Array()
		var thin := PackedFloat32Array()
		var body := PackedColorArray()
		var core := PackedColorArray()
		for point in points:
			centres.append(back * (gauntlet + (point["offset"] as Vector2)))
			var along := float(point["along"])
			var a := TimeThreads.alpha(spec, along, head, float(point["trail"])) * float(thread["fade"])
			var sharp := TimeThreads.sharpness(spec, along)
			wide.append(TimeThreads.width_px(spec, along) * per_px)
			thin.append(float(spec.get("core_px", 1.0)) * 2.0 * per_px)
			body.append(Color(soft, a * 0.8))
			core.append(Color(_core, a * 0.7 * sharp))
		_feathered_strip(bodies, centres, wide, body)
		_feathered_strip(cores, centres, thin, core)
	var item := _threads.get_canvas_item()
	for strips: Array in [bodies, cores]:
		if not (strips[0] as PackedVector2Array).is_empty():
			RenderingServer.canvas_item_add_triangle_array(item, strips[2], strips[0], strips[1])


## A strip along `centres`, `widths` wide, coloured `colours` along its middle
## and clear at both sides, so it has no hard edge; added to `into`
## ([points, colours, indices] of one triangle array).
func _feathered_strip(into: Array, centres: PackedVector2Array, widths: PackedFloat32Array, colours: PackedColorArray) -> void:
	var count := centres.size()
	if count < 2:
		return
	var points := into[0] as PackedVector2Array
	var tints := into[1] as PackedColorArray
	var indices := into[2] as PackedInt32Array
	var base := points.size()
	for j in count:
		var ahead := centres[mini(j + 1, count - 1)] - centres[maxi(j - 1, 0)]
		var side := Vector2(-ahead.y, ahead.x).normalized() * widths[j] * 0.5
		var clear := Color(colours[j], 0.0)
		points.append_array([centres[j] - side, centres[j], centres[j] + side])
		tints.append_array([clear, colours[j], clear])
		if j > 0:
			var p := base + (j - 1) * 3
			var q := base + j * 3
			indices.append_array([p, p + 1, q, p + 1, q + 1, q, p + 1, p + 2, q + 1, p + 2, q + 2, q + 1])
	into[0] = points
	into[1] = tints
	into[2] = indices


## A shader uniform of the light, for tests.
func light_parameter(parameter: StringName) -> Variant:
	return _material.get_shader_parameter(parameter)


## The center of the gauntlet's strip in the rig's pixels: the time device
## draws its indicator there.
func device_point() -> Vector2:
	var strip_data: Dictionary = _data.get("strip", {})
	var part := String(strip_data.get("part", ""))
	if _body == null or not _joints.has(part):
		return Vector2.ZERO
	return _body.transform * _part_point(part, _vec(strip_data.get("center")))


## Shows the air pose at vertical speed `speed_y` at once: for showcases.
func set_air(speed_y: float) -> void:
	var air := HeroineData.air_pose(_data, speed_y)
	_angles = air["angles"]
	_lift = float(air["lift"])
	_ground = 0.0
	_pose = "fall" if float(air["fall"]) > 0.5 else "jump"
	_apply()


## Shows the run at `phase` (cycles) at once, without blending: for showcases.
func set_run_phase(phase: float) -> void:
	var key := HeroineData.run_pose(_data, phase)
	_angles = key["angles"]
	_lift = float(key["lift"])
	_ground = 1.0
	_pose = "run"
	_phase = fposmod(phase, 1.0)
	_apply()


## The distance walked in the run, in game pixels: the phase of the run.
func distance() -> float:
	return _distance


## The phase of her run or of her walk on stairs, 0..1.
func run_phase() -> float:
	return _phase


## The points of her soles in the rig's pixels, by the boot's part.
func sole_points() -> Dictionary:
	var points := {}
	var soles: Dictionary = _data.get("soles", {})
	for part: String in soles:
		var list := PackedVector2Array()
		for point: Array in soles[part]:
			list.append(_body.transform * _part_point(part, Vector2(float(point[0]), float(point[1]))))
		points[part] = list
	return points


## The lowest point of her soles in the rig's pixels: 0 when she stands.
func sole_y() -> float:
	return _lowest_sole() * absf(_body.scale.y)


func _apply() -> void:
	var angles := _angles
	if _overlay != "":
		var weight := _overlay_pin if _overlay_pin >= 0.0 else HeroineData.overlay_weight(_data, _overlay, _overlay_time)
		var entry: Dictionary = (_data.get("overlays", {}) as Dictionary).get(_overlay, {})
		angles = HeroineData.lay_over(_data, angles, String(entry.get("pose", _overlay)), weight)
	if _exit > 0.0:
		angles = HeroineData.lay_over(_data, angles, String((_data.get("exit", {}) as Dictionary).get("pose", "exit")), _exit)
	_apply_angles(angles)
	# On the floor the lowest sole stands on it, whatever the pose does to the
	# legs; in the air the pelvis keeps its idle height, the legs swing free.
	var sole := _sole_with_root_at_joint()
	if (_data.get("soles", {}) as Dictionary).is_empty():
		sole = 0.0
		_idle_sole = 0.0
	var root_joint := _root_joint()
	root_joint.position.y -= _lift + lerpf(_idle_sole, sole, _ground)
	if not _footing.is_empty() and _ground > 0.5:
		_stand_on_treads()
	_update_cable()


## On stairs (D120, D143): the body goes along the slope and comes down as far
## as its legs need, within `max_crouch_px`; walking, the standing foot stays
## on its tread and the other goes along `_swing_point` to its landing; at
## rest, both boots stand on the treads under them. A boot that would go into
## a tread is lifted onto it.
func _stand_on_treads() -> void:
	var stairs: Dictionary = _data.get("stairs", {})
	var legs: Array = stairs.get("legs", [])
	var ground: Callable = _footing["ground"]
	var at: Vector2 = _footing.get("at", Vector2.ZERO)
	var max_reach := float(stairs.get("max_reach", 0.95))
	var root_joint := _root_joint()
	root_joint.position.y += float(_footing.get("slope", 0.0)) / absf(_body.scale.y)
	# Where each foot must stand (rig px) and how much its reach counts.
	var targets: Array[Vector2] = []
	var weights: Array[float] = []
	var stepping := _walking and _swing_leg >= 0
	for i in legs.size():
		if not stepping:
			targets.append(_rest_foot(legs[i], ground, at))
			weights.append(1.0)
		elif i == _swing_leg:
			targets.append(_swing_point(ground, at))
			# The leg in the air counts as it leaves and as it lands.
			weights.append(maxf(1.0 - smoothstep(0.0, 0.3, _step_s), smoothstep(0.6, 1.0, _step_s)))
		else:
			targets.append(_planted_at[i] - at)
			weights.append(1.0)
	var down := 0.0
	for i in legs.size():
		down = maxf(down, weights[i] * _crouch(legs[i], targets[i], max_reach))
	# She bends her knees only so far; a foot left further behind comes off
	# its tread, as a heel does at the end of a step.
	down = minf(down, float(stairs.get("max_crouch_px", 0.0)) / absf(_body.scale.y))
	var seconds := float(stairs.get("crouch_seconds", 0.0))
	_crouch_now = down if seconds <= 0.0 or _delta <= 0.0 else lerpf(_crouch_now, down, 1.0 - exp(-_delta / seconds))
	root_joint.position.y += _crouch_now
	for i in legs.size():
		var leg: Array = legs[i]
		_reach(String(leg[0]), String(leg[1]), targets[i], ground)
		_lift_clear(String(leg[0]), String(leg[1]), ground, stepping and i == _swing_leg)


## Where a boot stands at rest, rig px: whole on one tread. A boot whose
## middle is near the edge of a tread goes onto the lower of the two treads
## there when the leg reaches it with the body coming down at most
## `max_crouch_px`, else onto the higher one; it never straddles the edge.
func _rest_foot(leg: Array, ground: Callable, at: Vector2) -> Vector2:
	var shin := String(leg[1])
	var x := _sole_middle(shin).x
	var stairs: Dictionary = _data.get("stairs", {})
	var treads: PackedFloat32Array = _footing.get("treads", PackedFloat32Array())
	var flight: Vector2 = _footing.get("flight", Vector2(-INF, INF))
	if treads.size() < 2 or at.x + x < flight.x or at.x + x > flight.y:
		return Vector2(x, _leg_ground(shin, ground))
	var half_tread := absf(treads[1] - treads[0]) * 0.5
	var half := minf(float(stairs.get("sole_half_px", 6.0)), half_tread)
	var max_reach := float(stairs.get("max_reach", 0.95))
	var max_down := float(stairs.get("max_crouch_px", 0.0)) / absf(_body.scale.y)
	var spots: Array[Vector2] = []
	for middle: float in treads:
		if absf(at.x + x - middle) <= half_tread + half:
			var spot_x := clampf(at.x + x, middle - half_tread + half, middle + half_tread - half) - at.x
			spots.append(Vector2(spot_x, float(ground.call(spot_x))))
	if spots.is_empty():
		return Vector2(x, _leg_ground(shin, ground))
	# The lowest first.
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	for spot in spots:
		if _crouch(leg, spot, max_reach) <= max_down + 0.01:
			return spot
	return spots[spots.size() - 1]


## Where the swinging foot is now, rig px: from where it left to where it
## lands, by how far the step has gone; going up it rises early, going down
## it goes straight; it arcs `lift_px` over that way and keeps clear of the
## treads it passes.
func _swing_point(ground: Callable, at: Vector2) -> Vector2:
	var stairs: Dictionary = _data.get("stairs", {})
	var s := _step_s
	var from := _planted_at[_swing_leg] - at
	var to := _step_to - at
	var x := lerpf(from.x, to.x, smoothstep(0.0, 1.0, s))
	var v := 1.0 - (1.0 - s) * (1.0 - s) if to.y < from.y else s
	var arc := float(stairs.get("lift_px", 0.0)) * sin(PI * s)
	var y := lerpf(from.y, to.y, v) - arc
	var half := float(stairs.get("sole_half_px", 6.0))
	var top := minf(float(ground.call(x)), minf(float(ground.call(x - half)), float(ground.call(x + half))))
	return Vector2(x, minf(y, top - arc))


## Walking on stairs (D143): her steps are planned on the treads, not on the
## clock. A step starts with one foot standing and ends when her middle comes
## to where the other foot, landing about `stride_px` ahead of the standing
## one, is `land_ahead_up_px` (or `_down_px`) in front of her; the phase of the pose cycle
## follows the steps, the first leg landing at 0 and the second at 0.5.
func _walk_stairs(dir: float) -> void:
	var at: Vector2 = _footing.get("at", Vector2.ZERO)
	var ground: Callable = _footing["ground"]
	_climbing = float(ground.call(dir * 16.0)) < float(ground.call(-dir * 16.0))
	if _swing_leg < 0 or dir != _step_dir:
		# She starts on the flight or turns: the standing foot is under her.
		var stance := 1 if _swing_leg < 0 else _swing_leg
		_swing_leg = 1 - stance
		_step_dir = dir
		var x := _foothold(at.x, at.x, 0.0)
		_planted_at[stance] = Vector2(x, at.y + float(ground.call(x - at.x)))
		var legs: Array = (_data.get("stairs", {}) as Dictionary).get("legs", [])
		_planted_at[_swing_leg] = at + _sole_middle(String(legs[_swing_leg][1]))
		_body_from_x = at.x
		_plan_step(at, ground)
	for i in 3:
		var span := maxf(_step_dir * (_body_to_x - _body_from_x), 1.0)
		_step_s = clampf(_step_dir * (at.x - _body_from_x) / span, 0.0, 1.0)
		if _step_s < 1.0:
			break
		# The foot lands; the other one leaves its tread.
		_planted_at[_swing_leg] = _step_to
		_swing_leg = 1 - _swing_leg
		_body_from_x = _body_to_x
		_plan_step(at, ground)
	_phase = (0.5 if _swing_leg == 0 else 0.0) + 0.5 * _step_s


## Where the swinging foot will land and where her middle is then.
func _plan_step(at: Vector2, ground: Callable) -> void:
	var stairs: Dictionary = _data.get("stairs", {})
	var stride := float(stairs.get("stride_px", 40.0))
	var ahead := float(stairs.get("land_ahead_up_px" if _climbing else "land_ahead_down_px", 0.0))
	var stance_x := _planted_at[1 - _swing_leg].x
	var x := _foothold(stance_x + _step_dir * stride, stance_x, stride * 0.5)
	_body_to_x = x - _step_dir * ahead
	# Her middle never goes back to land a step.
	if _step_dir * (_body_to_x - _body_from_x) < stride * 0.25:
		_body_to_x = _body_from_x + _step_dir * stride * 0.25
	_step_to = Vector2(x, at.y + float(ground.call(x - at.x)))


## The room x where a foot aiming at `target` lands: the middle of the tread
## nearest to it, at least `min_ahead` beyond `from` her way; off the flight,
## the floor at `target` itself.
func _foothold(target: float, from: float, min_ahead: float) -> float:
	var flight: Vector2 = _footing.get("flight", Vector2(-INF, INF))
	if target < flight.x or target > flight.y:
		return target
	var best := target
	var best_gap := INF
	for middle: float in _footing.get("treads", PackedFloat32Array()):
		var gap := absf(middle - target)
		if gap < best_gap and (min_ahead <= 0.0 or _step_dir * (middle - from) >= min_ahead):
			best = middle
			best_gap = gap
	return best


## How far the body must come down, in body pixels, so the leg reaches its
## planted foot with at most `max_reach` of its length.
func _crouch(leg: Array, target: Vector2, max_reach: float) -> float:
	var shin: Node2D = _joints[String(leg[1])]
	var hip := _joint_in_body(_joints[String(leg[0])])
	var knee := _joint_in_body(shin)
	var length := (hip.distance_to(knee) + knee.distance_to(_middle_in_body(String(leg[1])))) * max_reach
	var goal := _body.transform.affine_inverse() * target
	var across := absf(goal.x - hip.x)
	var highest := goal.y - sqrt(maxf(length * length - across * across, 0.0))
	return maxf(highest - hip.y, 0.0)


## The middle of a boot's soles in the rig's pixels.
func _sole_middle(shin: String) -> Vector2:
	var points: Array = (_data.get("soles", {}) as Dictionary).get(shin, [])
	var sum := Vector2.ZERO
	for point: Array in points:
		sum += _body.transform * _part_point(shin, Vector2(float(point[0]), float(point[1])))
	return sum / float(maxi(points.size(), 1))


## Turns the thigh and the shin so the middle of the boot's soles comes to
## `target` (rig px) with the knee forward, as far as the leg reaches; then
## once more so the lowest sole, not the middle, stands at the target's height.
func _reach(thigh_name: String, shin_name: String, target: Vector2, ground: Callable) -> void:
	var to_body := _body.transform.affine_inverse()
	var goal := to_body * target
	for i in 2:
		_two_bones(thigh_name, shin_name, goal)
		var lowest := -INF
		for point: Array in (_data.get("soles", {}) as Dictionary).get(shin_name, []):
			lowest = maxf(lowest, (_body.transform * _part_point(shin_name, Vector2(float(point[0]), float(point[1])))).y)
		var middle := _sole_middle(shin_name)
		goal = to_body * Vector2(target.x, target.y - (lowest - middle.y))


## Two-bone reach in the body's pixels: the hip, the knee and the middle of
## the soles make a triangle of the leg's two fixed lengths.
func _two_bones(thigh_name: String, shin_name: String, goal: Vector2) -> void:
	var thigh: Node2D = _joints[thigh_name]
	var shin: Node2D = _joints[shin_name]
	var hip := _joint_in_body(thigh)
	var knee := _joint_in_body(shin)
	var foot := _middle_in_body(shin_name)
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(foot)
	var reach := clampf(hip.distance_to(goal), absf(upper - lower) + 0.01, upper + lower - 0.01)
	var to_goal := (goal - hip).normalized()
	var cos_hip := clampf((upper * upper + reach * reach - lower * lower) / (2.0 * upper * reach), -1.0, 1.0)
	# The knee goes forward: to the side of +x in the body's pixels.
	var bend := acos(cos_hip)
	var knee_a := hip + to_goal.rotated(bend) * upper
	var knee_b := hip + to_goal.rotated(-bend) * upper
	var new_knee := knee_a if knee_a.x > knee_b.x else knee_b
	thigh.rotation += (new_knee - hip).angle() - (knee - hip).angle()
	knee = _joint_in_body(shin)
	foot = _middle_in_body(shin_name)
	var aim := hip + to_goal * reach
	shin.rotation += (aim - knee).angle() - (foot - knee).angle()


func _joint_in_body(joint: Node2D) -> Vector2:
	var walk: Node = joint
	var to_body := Transform2D.IDENTITY
	while walk != null and walk != _body:
		to_body = (walk as Node2D).transform * to_body
		walk = walk.get_parent()
	return to_body.origin


func _middle_in_body(shin: String) -> Vector2:
	return _body.transform.affine_inverse() * _sole_middle(shin)


## The top of the tread the boot stands on, rig y: the highest under its soles.
func _leg_ground(shin: String, ground: Callable) -> float:
	var top := INF
	for point: Array in (_data.get("soles", {}) as Dictionary).get(shin, []):
		var at := _body.transform * _part_point(shin, Vector2(float(point[0]), float(point[1])))
		top = minf(top, float(ground.call(at.x)))
	return top


## How deep the boot goes into the treads under it, rig px (0 or less: clear).
func _sink(shin: String, ground: Callable) -> float:
	var deepest := -INF
	for point: Array in (_data.get("soles", {}) as Dictionary).get(shin, []):
		var at := _body.transform * _part_point(shin, Vector2(float(point[0]), float(point[1])))
		deepest = maxf(deepest, at.y - float(ground.call(at.x)))
	return deepest


## A boot that would go into the treads under it is lifted straight up onto
## the highest of them, the leg bending at the knee.
## A swinging leg folded as far as it goes puts the boot a little further
## forward instead (`swinging`); a standing boot stays where it is.
func _lift_clear(thigh_name: String, shin_name: String, ground: Callable, swinging: bool) -> void:
	# Lifted, the boot may come over the next tread: look again.
	var forward := 0.0
	for i in 6:
		if _sink(shin_name, ground) <= SINK_PX:
			return
		_reach(thigh_name, shin_name, Vector2(_sole_middle(shin_name).x + forward, _leg_ground(shin_name, ground)), ground)
		if swinging:
			forward = 4.0 * signf(_body.scale.x)


func _apply_angles(angles: Dictionary) -> void:
	for name: String in _joints:
		(_joints[name] as Node2D).rotation_degrees = float(angles.get(name, 0.0))


func _root_joint() -> Node2D:
	var parts: Dictionary = _data.get("parts", {})
	for name: String in parts:
		if String((parts[name] as Dictionary).get("parent", "")) == "":
			return _joints[name]
	return null


## The lowest sole with the root part at its joint (no lift): puts the root
## there and measures.
func _sole_with_root_at_joint() -> float:
	var parts: Dictionary = _data.get("parts", {})
	var root_joint := _root_joint()
	root_joint.position = _vec((parts[String(root_joint.name)] as Dictionary).get("at"))
	if (_data.get("soles", {}) as Dictionary).is_empty():
		return 0.0
	return _lowest_sole()


func _lowest_sole() -> float:
	var lowest := -INF
	var soles: Dictionary = _data.get("soles", {})
	for part: String in soles:
		for point: Array in soles[part]:
			lowest = maxf(lowest, _part_point(part, Vector2(float(point[0]), float(point[1]))).y)
	return lowest


func pose() -> String:
	return _pose


func joint(part: String) -> Node2D:
	return _joints.get(part)


func strip() -> HeroineStrip:
	return _strip


## The box around every part's picture, in the rig's own pixels.
func body_rect() -> Rect2:
	var box := Rect2()
	var first := true
	for name: String in _sprites:
		var sprite: Sprite2D = _sprites[name]
		var to_rig := _to_rig(sprite)
		var rect := sprite.get_rect()
		for corner in [rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]:
			var point: Vector2 = to_rig * corner
			if first:
				box = Rect2(point, Vector2.ZERO)
				first = false
			else:
				box = box.expand(point)
	return box


func _to_rig(node: Node2D) -> Transform2D:
	var transform_to := Transform2D.IDENTITY
	var walk: Node = node
	while walk != null and walk != self:
		transform_to = (walk as Node2D).transform * transform_to
		walk = walk.get_parent()
	return transform_to


## A part's picture: baked by tools/cut_heroine_parts.py to its size in the
## game, so it is drawn back at sheet scale and shows 1:1 on screen. Nearest
## pixels: at 1:1 linear filtering at a fraction of a pixel blurs the picture
## (the showcase's large doll keeps linear).
## `top`: the rows of the picture above this y (picture px) are not drawn.
func _picture(dir: String, texture: String, pivot: Vector2, bakes: Dictionary, top := 0.0) -> Sprite2D:
	var bake := float(bakes.get(texture, 1.0))
	var sprite := Sprite2D.new()
	sprite.texture = load("%s/%s.png" % [dir, texture])
	sprite.centered = false
	sprite.offset = -pivot * bake
	if top > 0.0:
		var size := sprite.texture.get_size()
		var cut := minf(top * bake, size.y)
		sprite.region_enabled = true
		sprite.region_rect = Rect2(0.0, cut, size.x, size.y - cut)
		sprite.offset.y += cut
	sprite.scale = Vector2.ONE / bake
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _full else CanvasItem.TEXTURE_FILTER_NEAREST
	return sprite


## The indicator strip: a white mask of the strip cut from the gauntlet, laid
## exactly over the gauntlet's picture and tinted with the time colour.
func _build_strip(data: Dictionary, order: Array) -> void:
	var strip_data: Dictionary = data.get("strip", {})
	var part := String(strip_data.get("part", ""))
	if not _joints.has(part):
		return
	var under: Sprite2D = _sprites[part]
	_strip = HeroineStrip.new()
	_strip.name = "Strip"
	_strip.texture = load("%s/%s.png" % [_parts_dir(data), String(strip_data.get("texture", ""))])
	_strip.centered = false
	_strip.offset = under.offset
	_strip.scale = under.scale
	_strip.texture_filter = under.texture_filter
	_strip.color = strip_colour()
	# Right above the gauntlet's picture.
	var z := int((data["parts"][part] as Dictionary).get("z", 0))
	order.append([z, order.size(), _strip, part])


func _build_cable(data: Dictionary, order: Array) -> void:
	var cable: Dictionary = data.get("cable", {})
	if cable.is_empty():
		return
	_cable = Line2D.new()
	_cable.name = "Cable"
	_cable.width = float(cable.get("width", 2.0))
	_cable.default_color = Color.from_string(String(cable.get("color", "#202020")), Color.BLACK)
	_cable.joint_mode = Line2D.LINE_JOINT_ROUND
	_cable.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_cable.end_cap_mode = Line2D.LINE_CAP_ROUND
	_cable.antialiased = true
	order.append([int(cable.get("z", 0)), order.size(), _cable, ""])


## Every picture onto its joint, in the body's pixels.
func _sync() -> void:
	for entry: Array in _flat:
		var to_body := Transform2D.IDENTITY
		var walk: Node = _joints[entry[1]]
		while walk != null and walk != _body:
			to_body = (walk as Node2D).transform * to_body
			walk = walk.get_parent()
		(entry[0] as Node2D).transform = to_body.scaled_local(entry[2] as Vector2)


## The cable hangs between its two ends as a parabola `sag` part pixels deep.
func _update_cable() -> void:
	_sync()
	if _cable == null:
		return
	var cable: Dictionary = _data.get("cable", {})
	var from: Array = cable["from"]
	var to: Array = cable["to"]
	var a := _part_point(String(from[0]), Vector2(float(from[1]), float(from[2])))
	var b := _part_point(String(to[0]), Vector2(float(to[1]), float(to[2])))
	var sag := float(cable.get("sag", 0.0))
	var count := int(cable.get("points", 2))
	var points := PackedVector2Array()
	for i in count:
		var k := float(i) / float(count - 1)
		points.append(a.lerp(b, k) + Vector2(0, sag * 4.0 * k * (1.0 - k)))
	_cable.points = points


## A point of a part's picture (sheet pixels) in the body's pixels, before
## scale and facing.
func _part_point(part: String, pixel: Vector2) -> Vector2:
	var to_body := Transform2D.IDENTITY
	var walk: Node = _joints[part]
	while walk != null and walk != _body:
		to_body = (walk as Node2D).transform * to_body
		walk = walk.get_parent()
	var pivot := _vec((_data["parts"][part] as Dictionary).get("pivot"))
	return to_body * (pixel - pivot)


func _parts_dir(data: Dictionary) -> String:
	var dir := String(data.get("parts_dir", ""))
	return dir + "/full" if _full else dir


static func _vec(value: Variant) -> Vector2:
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.ZERO
