class_name RailSwitch
extends Node2D
## A recorded rail switch of level 04 (card docs/levels/04.md, D168), thrown by
## a time plate on the walkway above it, like a shutter: a step in normal time
## sets it down (▼), a step with Shift held sends the throw into the past, so
## it goes up (▲) once time runs forward. Its blade moves between the two over
## `rail_switch.move_seconds` and rewinds with the world, so a cart that passes
## while Shift is held meets the switch as it was in the past.
##
## Which way leads to the main line is the level's choice: `main_when`. The
## cart takes the main segment while the blade is past half way to it.
##
## State recorded: { "blade": int 0…1000 (1000 down), "target": int 0 or 1000 }.
## A level picks the start in `objects` of its entry in data/levels.json:
## `"start": "down"` or `"up"` (the default is down).
##
## Temporal object contract: docs/architecture.md, section 4.1.

const DOWN := 1000
const START_DOWN := "down"
const START_UP := "up"
const RAIL_COLOR := Color("#8a8f96")
const BLADE_COLOR := Color("#d9b400")
## The tie rod in a dull signal yellow (D65), outlined, so the link from a
## plate to its switch reads against the brick even when it is long (plate B).
const ROD_COLOR := Color("#a8861a")
const ROD_OUTLINE := Color("#1c1c20")
const ROD_PX := 5.0
const BASE_COLOR := Color("#3c4148")

@export var object_id := "switch"
## The way to the main line: "down" or "up".
@export var main_when := START_DOWN
## The direction of the main and of the side segment from the switch point,
## for the blade's look.
@export var main_direction := Vector2.LEFT
@export var side_direction := Vector2(-0.7, 0.7)
## Where the tie rod meets the plate on the walkway, relative to the switch.
@export var rod_top := Vector2(0, -384)
@export var label := ""

## The box, blade and linkage parts of a painted room (level 04), or null: drawn by code.
var _box_kit: Texture2D
var _blade_kit: Texture2D
var _chain_kit: Texture2D
var _pulley_kit: Texture2D
var _link_color := Color.TRANSPARENT

var blade := DOWN
var target := DOWN

var _step := 40


func _init() -> void:
	configure(Content.objects().get("rail_switch", {}), Content.time())


## Seconds of a full throw into a step per world tick (D96).
func configure(switch_data: Dictionary, time_data: Dictionary) -> void:
	var ticks := Content.world_ticks_per_second(time_data)
	var seconds := float(switch_data.get("move_seconds", 0.6))
	_step = maxi(int(ceil(float(DOWN) / maxf(seconds * ticks, 1.0))), 1)


func apply_settings(settings: Dictionary) -> void:
	var start := 0 if str(settings.get("start", START_DOWN)) == START_UP else DOWN
	blade = start
	target = start
	queue_redraw()


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("rail_switch")
	_box_kit = ObjectLook.painted_picture(self, "switch_box")
	_blade_kit = ObjectLook.painted_picture(self, "switch_blade")
	if _box_kit != null:
		z_index = -1
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_chain_kit = ObjectLook.painted_picture(self, "hoist_chain")
		_pulley_kit = ObjectLook.painted_picture(self, "pulley_wheel")
		var links := ObjectLook.of("plate_links")
		if links.has(object_id):
			_link_color = ObjectLook.color(links, object_id, Color.TRANSPARENT)


func capture_state() -> Dictionary:
	return {"blade": blade, "target": target}


func restore_state(state: Dictionary) -> void:
	blade = int(state["blade"])
	target = int(state["target"])
	queue_redraw()


func simulate_tick(_tick: int) -> void:
	if blade < target:
		blade = mini(blade + _step, target)
	elif blade > target:
		blade = maxi(blade - _step, target)
	queue_redraw()


func on_time_direction_changed(_direction: int) -> void:
	pass


func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## True while the blade is past half way to the main line.
func leads_main() -> bool:
	return (blade >= DOWN / 2) == (main_when == START_DOWN)


## How far the blade is down, 0…1, for mechanisms on it.
func mech_fraction() -> float:
	return float(blade) / float(DOWN)


func _draw() -> void:
	if _box_kit != null:
		_draw_kit()
		return
	# The tie rod from the plate above: a pull rod that rides up and down with
	# the blade, so the link between plate and switch reads by motion.
	var down := mech_fraction()
	var rod_bottom := Vector2(rod_top.x, -40.0)
	var slider := rod_bottom.lerp(rod_top, 0.12) + Vector2(0.0, 24.0 * down)
	_rod(rod_top, rod_bottom)
	_rod(Vector2(20, -26), slider + Vector2(0, 6))
	draw_circle(rod_top, ROD_PX + 1.0, ROD_OUTLINE)
	draw_circle(rod_top, ROD_PX - 1.0, BLADE_COLOR)
	draw_rect(Rect2(slider - Vector2(12, 8), Vector2(24, 16)), ROD_OUTLINE)
	draw_rect(Rect2(slider - Vector2(10, 6), Vector2(20, 12)), BLADE_COLOR)
	# The lever box beside the rails and the blade: it points along the main
	# or the side segment.
	draw_rect(Rect2(Vector2(6, -40), Vector2(28, 28)), BASE_COLOR)
	var main_dir := main_direction.normalized()
	var side_dir := side_direction.normalized()
	var to_main := down if main_when == START_DOWN else 1.0 - down
	var dir := side_dir.slerp(main_dir, to_main)
	draw_line(Vector2.ZERO, dir * 80.0, BLADE_COLOR, 6.0)
	draw_circle(Vector2.ZERO, 7.0, BASE_COLOR)
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(10, -48), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, BLADE_COLOR)


## Painted room look (level 04): rusted iron chain linkage running cleanly
## from under the walkway slab (or via an under-girder pulley from plate B) to
## the switch box seated directly on the rail, colour-coded to its plate with
## worn factory paint and no blockout numbers.
func _draw_kit() -> void:
	var down := mech_fraction()
	var chain_tint := Color(0.76, 0.72, 0.68)
	var box_anchor := Vector2(18.0, -14.0)
	if rod_top.y < -100.0:
		# Overhead plate (switches 1 and 2): chain emerges cleanly under the
		# walkway concrete slab and hoist beam instead of cutting across concrete.
		var emerge := Vector2(rod_top.x, rod_top.y + 72.0)
		var link_end := Vector2(rod_top.x, -14.0)
		_draw_chain(emerge, link_end, chain_tint)
		_draw_chain(link_end, box_anchor, chain_tint)
		# Cast-iron wall bracket where the chain comes out from under the walkway.
		draw_texture_rect(_box_kit, Rect2(emerge - Vector2(9.0, 6.0), Vector2(18.0, 12.0)), false, chain_tint)
		if _link_color.a > 0.0:
			draw_rect(Rect2(emerge - Vector2(7.0, 2.0), Vector2(14.0, 4.0)), _link_color)
		# Small moving cast-iron coupling riding up and down with the throw.
		var slider := link_end.lerp(emerge, 0.14) + Vector2(0.0, 20.0 * down)
		draw_texture_rect(_box_kit, Rect2(slider - Vector2(8.0, 6.0), Vector2(16.0, 12.0)), false, chain_tint)
		if _link_color.a > 0.0:
			draw_rect(Rect2(slider - Vector2(6.0, 2.0), Vector2(12.0, 3.5)), _link_color)
	else:
		# Lower plate (switch 3 <- plate B): vertical chain up to a pulley under
		# the main rail girder, then horizontally along the girder to the box.
		var corner := Vector2(rod_top.x, 12.0)
		_draw_chain(rod_top, corner, chain_tint)
		_draw_chain(corner, Vector2(box_anchor.x, 12.0), chain_tint)
		_draw_chain(Vector2(box_anchor.x, 12.0), box_anchor, chain_tint)
		if _pulley_kit != null:
			ObjectLook.draw_turned(self, _pulley_kit, corner, Vector2(18.0, 18.0), down * PI, chain_tint)
		if _link_color.a > 0.0:
			draw_circle(corner, 3.5, _link_color)
	# Switch box seated directly onto the rail girder (no floating air gap).
	var box_r := Rect2(Vector2(4.0, -26.0), Vector2(28.0, 28.0))
	draw_texture_rect(_box_kit, box_r, false)
	if _link_color.a > 0.0:
		draw_rect(Rect2(box_r.position + Vector2(4.0, 4.0), Vector2(box_r.size.x - 8.0, 4.5)), _link_color)
	var main_dir := main_direction.normalized()
	var side_dir := side_direction.normalized()
	var to_main := down if main_when == START_DOWN else 1.0 - down
	var dir := side_dir.slerp(main_dir, to_main)
	if _blade_kit != null:
		var h := 88.0 * float(_blade_kit.get_height()) / float(_blade_kit.get_width())
		var blade_tint := Color.WHITE if _link_color.a <= 0.0 else _link_color.lerp(Color.WHITE, 0.45)
		draw_set_transform(Vector2.ZERO, dir.angle(), Vector2.ONE)
		draw_texture_rect(_blade_kit, Rect2(-8.0, -h / 2.0, 88.0, h), false, blade_tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_line(Vector2.ZERO, dir * 80.0, BLADE_COLOR, 6.0)
		draw_circle(Vector2.ZERO, 7.0, BASE_COLOR)


func _draw_chain(from: Vector2, to: Vector2, tint: Color) -> void:
	var delta := to - from
	var length := delta.length()
	if length < 0.5:
		return
	if _chain_kit != null:
		var w := 6.0
		draw_set_transform(from, delta.angle() - PI / 2.0, Vector2.ONE)
		ObjectLook.draw_region_down(self, _chain_kit, Rect2(Vector2.ZERO, _chain_kit.get_size()), Rect2(-w / 2.0, 0.0, w, length), tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_line(from, to, Color("#35353a"), 4.0)


func _rod(from: Vector2, to: Vector2) -> void:
	draw_line(from, to, ROD_OUTLINE, ROD_PX + 3.0)
	draw_line(from, to, ROD_COLOR, ROD_PX)
