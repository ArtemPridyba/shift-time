class_name Plant
extends Node2D
## The shop's current and water in level 10 «Partner» v3 «Пуск» (card
## docs/levels/05.md, D244), one recorded object for what works as one
## circle: furnace F with its hopper, the current along the cable to the lamps
## and switch S, pump M, the standpipe (whole or broken at the joint), the
## valve under plate D1 and tank C with its three divisions (D278: fork Y and
## fire pipe Z are gone). The rules are `PlantRules` (core/); this node reads
## its neighbours at the head (plate D1, stone K on the joint, the sump and
## the flood), pours the water of the sump and the flood and draws the
## blockout look: the furnace and its glow, the pump, the pipes with water
## running in them, the cable with sparks running while it carries current,
## tank C with its gauge, the jet from the broken joint; once C is full and
## the pump still pushes, the needles of the gauges on C and on the riser go
## into the red and the standpipe shakes, ever harder, until it bursts at
## `burst_at` and the water floods the boiler room.
##
## Lever S sets `s_door` (`Lever.power_key`). A burning
## torch carried past the furnace's mouth lights it (group `torch_lightable`,
## left of the head that is interference); the burning furnace lights a torch
## in the hands again (group `torch_fire`). The lamps of the room (`WorldLight`)
## follow `light` (group `lamp_fault`).
##
## It must stand after the sump and the flood in the room (their own tick
## starts their flow at 0, then the plant pours).
##
## Positions are room pixels from the builder; the node stays at the origin.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const IRON := Color("#2e3034")
const IRON_EDGE := Color("#4a4e55")
const PIPE := Color("#5a6068")
const WATER := Color(0.62, 0.74, 0.84, 0.9)
const COPPER := Color("#8a5a2e")
const SPARK := Color("#ffd36b")
const FIRE := Color("#ff8a3d")
const FIRE_CORE := Color("#ffd27a")
const WOOD := Color("#6b4a2a")
const GAUGE := Color("#d8d2c0")
const RED_ZONE := Color("#b8322a")
const NEEDLE := Color("#a02a20")
## How far the pipes shake just before they burst, px.
const SHAKE_PX := 5.0
## The part of a gauge's arc that is the red zone (over the full tank).
const RED_ARC := 0.25
## Dashes of water and sparks: their length, gap and speed (px, px per world second).
const DASH_PX := 14.0
const GAP_PX := 26.0
const DASH_SPEED := 160.0

@export var object_id := "plant"
@export var plate_id := "D1"
@export var stone_id := "K"
@export var sump_id := "A"
@export var flood_id := "flood"
@export var furnace_rect := Rect2()
@export var pump_rect := Rect2()
@export var tank_rect := Rect2()
@export var joint_rect := Rect2()
@export var standpipe := PackedVector2Array()
@export var pipe_to_c := PackedVector2Array()
## The pressure gauge on the riser in the hall, seen from lever U.
@export var gauge_at := Vector2.ZERO
## Where the riser bursts in the boiler room.
@export var burst_at := Vector2.ZERO
@export var cable := PackedVector2Array()
## Where the wood of a cart set down at DOWN starts to pour from (its tub).
@export var pour_from := Vector2.ZERO

var rules := PlantRules.new()
var fire := true
var fuel := 0
var soak := 0
var pipe := true
var c := 0
var run := 0
var light := PlantRules.LIGHT_MAX
var s_door := false
## Ticks the pump has pushed into the full tank C (the pressure), and
## whether the pipe burst of it.
var over := 0
var burst := false
## Door E, 0 shut … `PlantRules.DOOR_MAX` open.
var door := 0
## What the last tick at the head did, recorded for the look.
var to_c := false
var jet := false
## The world tick of the last load of wood, -1 before one: the logs fall into
## the hopper for `pour_seconds` after it, drawn from the world clock, so under
## Shift they fly back up into the cart. Only this tick is recorded (it changes
## with `fuel`), never a counter: a field that changes every tick would keep
## the history from folding still stretches (`Timeline.hold`).
var wood_at := -1

var _world_tick := 0
var _seconds_per_tick := 1.0 / 48.0
var _glow: PointLight2D
var _pour_ticks := 1
## The world tick being simulated (the crane pours after the plant's own tick).
var _sim_tick := 0


func _init() -> void:
	_seconds_per_tick = 1.0 / Content.world_ticks_per_second(Content.time())
	var look := Content.objects().get("partner_look", {}) as Dictionary
	_pour_ticks = maxi(int(round(float(look.get("pour_seconds", 1.2)) / _seconds_per_tick)), 1)
	_configure({})


func _configure(settings: Dictionary) -> void:
	var data: Dictionary = (Content.objects().get("plant", {}) as Dictionary).duplicate()
	data.merge(settings, true)
	rules = PlantRules.from_data(data, Content.time())
	restore_state(rules.start_state().merged({"to_c": false, "jet": false}))


## Per-level settings: any number of `objects.plant` in data/objects.json.
func apply_settings(settings: Dictionary) -> void:
	_configure(settings)


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("world_clock")
	add_to_group("torch_lightable")
	add_to_group("torch_fire")
	add_to_group("lamp_fault")
	_glow = PointLight2D.new()
	_glow.name = "FurnaceGlow"
	_glow.texture = _glow_texture()
	_glow.color = FIRE
	_glow.texture_scale = 3.0
	_glow.position = _mouth().get_center()
	add_child(_glow)
	_show()


func capture_state() -> Dictionary:
	return {"fire": fire, "fuel": fuel, "soak": soak, "pipe": pipe, "c": c,
		"run": run, "light": light, "s_door": s_door, "over": over, "burst": burst,
		"to_c": to_c, "jet": jet, "door": door, "wood_at": wood_at}


func restore_state(state: Dictionary) -> void:
	fire = bool(state["fire"])
	fuel = int(state["fuel"])
	soak = int(state["soak"])
	pipe = bool(state["pipe"])
	c = int(state["c"])
	run = int(state["run"])
	light = int(state["light"])
	s_door = bool(state["s_door"])
	over = int(state.get("over", 0))
	burst = bool(state.get("burst", false))
	to_c = bool(state.get("to_c", false))
	jet = bool(state.get("jet", false))
	door = int(state.get("door", 0))
	wood_at = int(state.get("wood_at", -1))
	_show()


func simulate_tick(tick: int) -> void:
	_sim_tick = tick
	var sump := _find(sump_id) as Water
	var flood := _find(flood_id) as Water
	var lower := (sump.level if sump != null else 0) + (flood.level if flood != null else 0)
	var plate := _find(plate_id)
	var stone := _find(stone_id)
	var out := rules.step(capture_state(), {
		"valve": plate != null and bool(plate.get("pressed")),
		"joint_hit": stone != null and stone.has_method("on_joint") and bool(stone.call("on_joint")),
		"flooded": is_flooded(),
		"lower": lower,
	})
	restore_state({"fire": out["fire"], "fuel": out["fuel"], "soak": out["soak"],
		"pipe": out["pipe"], "c": out["c"], "run": out["run"], "light": out["light"],
		"s_door": out["s_door"], "over": out["over"], "burst": out["burst"],
		"to_c": out["up"], "jet": out["jet"],
		"door": out["door"], "wood_at": wood_at})
	_pour(int(out["pour"]), sump, flood)


func on_time_direction_changed(_direction: int) -> void:
	pass


func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


func on_world_tick(tick: int, _recorded: bool) -> void:
	if tick != _world_tick:
		_world_tick = tick
		queue_redraw()


## Current comes from the burning furnace.
func has_power() -> bool:
	return fire


## The pump runs: current and S on the pump.
func pump_runs() -> bool:
	return fire and not s_door


## Current to door E.
func door_powered() -> bool:
	return PlantRules.door_powered(capture_state())


## Door E opens as far as this, 0 … 1 (`ExitDoor.follow_path`).
func door_fraction() -> float:
	return float(door) / float(PlantRules.DOOR_MAX)


## The crane takes `units` of pressure from tank C, if C holds them.
func spend_c(units: int) -> bool:
	if c < units:
		return false
	c = int(PlantRules.spend(capture_state(), units)["c"])
	queue_redraw()
	return true


## The wood of a cart pours into the hopper (W2 set down at DOWN).
func load_wood() -> void:
	fuel = int(rules.load_wood(capture_state())["fuel"])
	wood_at = _sim_tick
	queue_redraw()


## How far the pressure in the full tank has risen towards the burst, 0 … 1.
func pressure() -> float:
	return rules.pressure(capture_state())


## Whole divisions tank C shows.
func divisions() -> int:
	return PlantRules.shown_divisions(c)


## The flood stands over the furnace's grate.
func is_flooded() -> bool:
	var flood := _find(flood_id) as Water
	return flood != null and flood.level >= rules.drown_level


## The lamps of the room follow the current (`WorldLight`, group `lamp_fault`).
func lamp_factor(_i: int) -> float:
	return float(light) / float(PlantRules.LIGHT_MAX)


## Where a torch lights the furnace: its mouth.
func light_rect() -> Rect2:
	return _mouth() if is_inside_tree() else Rect2()


## The change a burning torch makes: the dry furnace burns again.
func torch_change() -> Dictionary:
	if not rules.can_light(capture_state(), is_flooded()):
		return {}
	return {"fire": true}


## The fire a torch in the hands lights from (group `torch_fire`); empty while out.
func fire_rect() -> Rect2:
	return _mouth() if fire else Rect2()


## Lower water into the sump first and then over the floor; taken from the
## flood first.
func _pour(units: int, sump: Water, flood: Water) -> void:
	if units > 0:
		var left := units
		if sump != null:
			left -= sump.pour(left)
		if flood != null and left > 0:
			flood.pour(left)
	elif units < 0:
		var left := -units
		if flood != null:
			left += flood.pour(-left)
		if sump != null and left > 0:
			sump.pour(-left)


func _mouth() -> Rect2:
	var h := furnace_rect.size.y * 0.32
	return Rect2(furnace_rect.position + Vector2(furnace_rect.size.x * 0.25, furnace_rect.size.y - h - 10.0), Vector2(furnace_rect.size.x * 0.5, h))


func _find(id: String) -> Node:
	var room := get_parent()
	if room == null or id == "":
		return null
	for child in room.get_children():
		if str(child.get("object_id")) == id:
			return child
	return null


func _show() -> void:
	if _glow != null:
		_glow.enabled = fire
		_glow.energy = 1.2
	queue_redraw()


func _glow_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture


func _seconds() -> float:
	return float(_world_tick) * _seconds_per_tick


func _draw() -> void:
	var t := _seconds()
	_draw_path(cable, COPPER, 4.0)
	if fire:
		_draw_dashes(cable, SPARK, t, 3.0)
	# Under pressure the pipes shake, ever harder towards the burst.
	var shake := Vector2(sin(t * 47.0), cos(t * 39.0)) * SHAKE_PX * pressure() if not burst else Vector2.ZERO
	draw_set_transform(shake)
	_draw_path(standpipe, PIPE, 10.0)
	_draw_path(pipe_to_c, PIPE, 8.0)
	if to_c:
		_draw_dashes(standpipe, WATER, t, 4.0)
		_draw_dashes(pipe_to_c, WATER, t, 4.0)
	draw_set_transform(Vector2.ZERO)
	_draw_burst(t)
	if gauge_at != Vector2.ZERO:
		_draw_dial(gauge_at, 24.0)
	_draw_valve()
	_draw_joint(t)
	_draw_pump()
	_draw_furnace(t)
	_draw_pour()
	_draw_tank()


func _draw_path(points: PackedVector2Array, colour: Color, width: float) -> void:
	if points.size() >= 2:
		draw_polyline(points, colour, width)


## Dashes running along `points` by world time: back under Shift. All of
## them in one command (one draw call, not one a dash; Artem 1.12, fps).
func _draw_dashes(points: PackedVector2Array, colour: Color, t: float, width: float) -> void:
	var period := DASH_PX + GAP_PX
	var offset := fposmod(t * DASH_SPEED, period)
	var walked := 0.0
	var pieces := PackedVector2Array()
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		if length <= 0.0:
			continue
		var d := fposmod(offset - walked, period)
		while d < length:
			pieces.append(a.lerp(b, d / length))
			pieces.append(a.lerp(b, minf(d + DASH_PX, length) / length))
			d += period
		walked += length
	if not pieces.is_empty():
		draw_multiline(pieces, colour, width)


## The valve on the standpipe after the joint: open while plate D1 is pressed.
func _draw_valve() -> void:
	if standpipe.size() < 3:
		return
	var at := standpipe[1].lerp(standpipe[2], 0.5)
	var plate := _find(plate_id)
	var open := plate != null and bool(plate.get("pressed"))
	draw_circle(at, 14.0, IRON_EDGE)
	var bar := Vector2(0, 12) if open else Vector2(12, 0)
	draw_line(at - bar, at + bar, GAUGE, 4.0)


func _draw_joint(t: float) -> void:
	if not joint_rect.has_area():
		return
	var colour := IRON_EDGE if pipe else Color("#6a3a2a")
	draw_rect(joint_rect, colour)
	if pipe:
		return
	# Broken: torn ends, and while the pump runs a jet arcs into the furnace.
	var top := joint_rect.get_center() - Vector2(0, joint_rect.size.y * 0.5)
	draw_line(top + Vector2(-10, 0), top + Vector2(-4, -10), PIPE, 4.0)
	draw_line(top + Vector2(10, 0), top + Vector2(4, -12), PIPE, 4.0)
	if not jet:
		return
	var target := _mouth().get_center()
	for i in 9:
		var f := fposmod(float(i) / 9.0 + t * 1.6, 1.0)
		var p := top.lerp(target, f) + Vector2(0, -sin(f * PI) * 120.0)
		draw_circle(p, 5.0, WATER)


func _draw_pump() -> void:
	if not pump_rect.has_area():
		return
	var casing := Color("#1f2226")
	# Mounting feet anchored to the floor.
	draw_rect(Rect2(pump_rect.position.x - 6.0, pump_rect.end.y - 8.0, 18.0, 8.0), IRON_EDGE)
	draw_rect(Rect2(pump_rect.end.x - 12.0, pump_rect.end.y - 8.0, 18.0, 8.0), IRON_EDGE)
	draw_rect(pump_rect, casing)
	draw_rect(pump_rect, IRON_EDGE, false, 3.0)
	var centre := pump_rect.get_center()
	var angle := float(run) * 0.25
	var r := minf(pump_rect.size.x, pump_rect.size.y) * 0.32
	draw_circle(centre, r + 4.0, IRON)
	for i in 3:
		var a := angle + TAU * float(i) / 3.0
		draw_line(centre, centre + Vector2(cos(a), sin(a)) * r, GAUGE, 4.0)
	draw_circle(centre, 6.0, IRON_EDGE)


func _draw_furnace(t: float) -> void:
	if not furnace_rect.has_area():
		return
	# The hopper over it, logs inside while it has fuel.
	var hopper := Rect2(furnace_rect.position + Vector2(furnace_rect.size.x * 0.15, 0), Vector2(furnace_rect.size.x * 0.7, furnace_rect.size.y * 0.3))
	draw_rect(hopper, IRON_EDGE, false, 4.0)
	if fuel > 0:
		for i in 3:
			var log_rect := Rect2(hopper.position + Vector2(8.0 + i * hopper.size.x * 0.3, hopper.size.y * 0.45), Vector2(hopper.size.x * 0.26, hopper.size.y * 0.4))
			draw_rect(log_rect, WOOD)
	var body := Rect2(furnace_rect.position + Vector2(0, furnace_rect.size.y * 0.3), Vector2(furnace_rect.size.x, furnace_rect.size.y * 0.7))
	var picture := KitTextures.piece("furnace")
	if picture != null:
		# The painted furnace (1.12), its aspect kept, standing on the floor;
		# the hopper above and the mouth with its fire stay the code's.
		var h := body.size.y * 1.15
		var w := h * picture.get_size().x / picture.get_size().y
		draw_texture_rect(picture, Rect2(Vector2(body.get_center().x - w / 2.0, body.end.y - h), Vector2(w, h)), false)
	else:
		draw_rect(body, IRON)
		draw_rect(body, IRON_EDGE, false, 4.0)
	var mouth := _mouth()
	draw_rect(mouth, Color("#120c0a"))
	if fire:
		for i in 5:
			var x := mouth.position.x + mouth.size.x * (0.1 + 0.2 * float(i))
			var h := mouth.size.y * (0.5 + 0.3 * sin(t * 7.0 + float(i) * 1.7))
			draw_rect(Rect2(x - 8.0, mouth.end.y - h, 16.0, h), FIRE)
			draw_rect(Rect2(x - 4.0, mouth.end.y - h * 0.6, 8.0, h * 0.6), FIRE_CORE)
	elif soak > 0:
		# Wet: steam rises from the dead coals until they are dry.
		for i in 3:
			var f := fposmod(t * 0.5 + float(i) / 3.0, 1.0)
			draw_circle(mouth.get_center() + Vector2(float(i - 1) * 18.0, -f * 60.0), 6.0 + f * 8.0, Color(0.8, 0.8, 0.8, 0.35 * (1.0 - f)))


## The wood of a load on its way from the cart into the hopper: four logs
## leave the tipped tub one after another and arc in, by the world clock since
## `wood_at`.
func _draw_pour() -> void:
	if wood_at < 0 or not furnace_rect.has_area():
		return
	var done := float(_world_tick - wood_at) / float(_pour_ticks)
	if done < 0.0 or done >= 1.0:
		return
	var into := furnace_rect.position + Vector2(furnace_rect.size.x * 0.5, furnace_rect.size.y * 0.15)
	for k in 4:
		var p := clampf((done - float(k) * 0.15) / 0.55, 0.0, 1.0)
		if p >= 1.0:
			continue
		# The tub at DOWN tips: the logs go up over the hopper's lip and down in.
		var lip := Vector2((pour_from.x + into.x) / 2.0, minf(pour_from.y, into.y) - 120.0)
		var side := (float(k) - 1.5) * 10.0
		var at := pour_from.lerp(lip, p).lerp(lip.lerp(into, p), p) + Vector2(side * (1.0 - p), 0.0)
		var turn := p * 2.5 + float(k)
		var half := Vector2(cos(turn), sin(turn)) * 16.0
		draw_line(at - half, at + half, WOOD, 10.0)


## Tank C on the hall's wall: riveted iron shell mounted to the wall, a sight
## glass showing water to its level with three marks, and its gauge dial.
func _draw_tank() -> void:
	if not tank_rect.has_area():
		return
	var shell := Color("#1e2126")
	var band := Color("#343940")
	# Wall brackets anchoring the tank to the left wall.
	for y_frac: float in [0.2, 0.8]:
		var by := tank_rect.position.y + tank_rect.size.y * y_frac
		draw_rect(Rect2(tank_rect.position.x - 16.0, by - 6.0, 18.0, 12.0), IRON_EDGE)
	draw_rect(tank_rect, shell)
	# Riveted horizontal bands across the tank body.
	for y_frac: float in [0.06, 0.5, 0.94]:
		var by := tank_rect.position.y + tank_rect.size.y * y_frac
		draw_rect(Rect2(tank_rect.position.x, by - 4.0, tank_rect.size.x, 8.0), band)
	# Sight glass in the middle: dark backing, water column, division marks.
	var glass_w := clampf(tank_rect.size.x * 0.26, 24.0, 40.0)
	var glass := Rect2(tank_rect.get_center().x - glass_w * 0.5, tank_rect.position.y + 18.0, glass_w, tank_rect.size.y - 36.0)
	draw_rect(glass, Color("#101418"))
	var full := float(c) / float(maxi(rules.c_max(), 1))
	var h := glass.size.y * full
	if h > 0.0:
		draw_rect(Rect2(glass.position.x + 2.0, glass.end.y - h, glass.size.x - 4.0, h), Color(0.45, 0.64, 0.78, 0.85))
	for i in range(1, rules.divisions):
		var y := glass.end.y - glass.size.y * float(i) / float(rules.divisions)
		draw_line(Vector2(glass.position.x - 6.0, y), Vector2(glass.end.x + 6.0, y), GAUGE, 2.0)
	draw_rect(glass, IRON_EDGE, false, 2.0)
	draw_rect(tank_rect, IRON_EDGE, false, 3.0)
	_draw_dial(Vector2(tank_rect.end.x + 26.0, tank_rect.position.y + 26.0), 20.0)


## A gauge of tank C: the divisions on the first part of the arc, the red
## zone after them; the needle stands on the water in C and goes into the red
## as the pressure rises over the full tank.
func _draw_dial(dial: Vector2, radius: float) -> void:
	var from := PI * 0.75
	var sweep := PI * 1.5
	var full := float(c) / float(maxi(rules.c_max(), 1))
	draw_circle(dial, radius + 3.0, IRON_EDGE)
	draw_circle(dial, radius, GAUGE)
	draw_arc(dial, radius * 0.78, from + sweep * (1.0 - RED_ARC), from + sweep, 12, RED_ZONE, radius * 0.3)
	for i in rules.divisions + 1:
		var a := from + sweep * (1.0 - RED_ARC) * float(i) / float(rules.divisions)
		draw_line(dial + Vector2(cos(a), sin(a)) * radius * 0.65, dial + Vector2(cos(a), sin(a)) * radius * 0.9, IRON, 2.0)
	var at := (1.0 - RED_ARC) * full + RED_ARC * (1.0 if burst else pressure())
	var needle := from + sweep * at
	draw_line(dial, dial + Vector2(cos(needle), sin(needle)) * radius * 0.8, NEEDLE, 3.0)
	draw_circle(dial, 3.0, IRON)


## The riser burst of the pressure: torn ends and water spraying out of it
## into the boiler room, falling back down to the floor by the world clock.
func _draw_burst(t: float) -> void:
	if not burst or burst_at == Vector2.ZERO:
		return
	draw_line(burst_at + Vector2(-8, -14), burst_at + Vector2(-14, -2), PIPE, 5.0)
	draw_line(burst_at + Vector2(8, 14), burst_at + Vector2(14, 2), PIPE, 5.0)
	for i in 14:
		var f := fposmod(float(i) / 14.0 + t * 1.3, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := burst_at + Vector2(side * f * (90.0 + float(i % 5) * 24.0), -sin(f * PI) * 70.0 + f * f * 260.0)
		draw_circle(p, 5.0 + float(i % 3), WATER)
