class_name TimePlate
extends Node2D
## A pressure plate that takes the direction of time (level 04, D118). The
## player presses it by stepping onto it, never with a key. Stepped on in
## normal time, it closes its shutters; stepped on with Shift held, it sends
## the closing into the past: once time runs forward, they open.
##
## The wheels of a minecart press it the same way (level 04, D168).
##
## Only the step counts: standing on the plate and pressing Shift does nothing,
## the plate works again after the player steps off. A step left of the head
## of history is interference (`RoomTime.apply_change` branches the room); at
## the head it is ordinary recording.
##
## The flag beside the plate shows what the last step did: down, the shutters
## close; up, they open. It is recorded, so it rewinds with the world.
##
## State recorded: { "mark": int } — 0 never stepped on, +1 closes, -1 opens.
##
## Temporal object contract: docs/architecture.md, section 4.1.

const MARK_NONE := 0
const MARK_CLOSE := 1
const MARK_OPEN := -1
const BODY_COLOR := Color("#d9b400")
const EDGE_COLOR := Color("#5a4a10")
const FLAG_COLOR := Color("#e8e2d0")
const POST_COLOR := Color("#3c4148")

@export var object_id := "plate"
## The shutters or rail switches this plate drives: any recorded object with a
## `target` of 0 (open, up) or 1000 (closed, down).
@export var target_ids := PackedStringArray()
## Width of the plate in pixels; its top is at the node's position.
@export var width := 192.0
## The letter shared with its shutters (blockout look).
@export var label := ""

## The plate and indicator pictures of a painted room (level 04), or null: drawn by code.
var _kit: Texture2D
var _box_kit: Texture2D
var _arrow_kit: Texture2D
var _post_kit: Texture2D
var _link_color := Color.TRANSPARENT

var mark := MARK_NONE

## Whether the player stood on the plate last tick. Not recorded: the step is
## the player's, and the player is never in history.
var _touching := false
var _tolerance := 6.0


func _init() -> void:
	_tolerance = float(Content.objects().get("time_plate", {}).get("contact_px", 6))


func _ready() -> void:
	add_to_group("temporal")
	add_to_group("plate")
	_kit = ObjectLook.painted_picture(self, "time_plate")
	if _kit != null:
		z_index = -1
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_box_kit = ObjectLook.painted_picture(self, "switch_box")
		_arrow_kit = ObjectLook.painted_picture(self, "flow_arrow")
		_post_kit = ObjectLook.painted_picture(self, "column")
		if not target_ids.is_empty():
			var links := ObjectLook.of("plate_links")
			if links.has(target_ids[0]):
				_link_color = ObjectLook.color(links, target_ids[0], Color.TRANSPARENT)


func capture_state() -> Dictionary:
	return {"mark": mark}


func restore_state(state: Dictionary) -> void:
	mark = int(state["mark"])
	queue_redraw()


func simulate_tick(_tick: int) -> void:
	pass  # The plate changes only by a step.


func on_time_direction_changed(_direction: int) -> void:
	pass


func blocks_player_at(_state: Dictionary, _player_rect: Rect2) -> bool:
	return false


## True when the player's feet (a rect in the parent's coordinates) stand on
## the plate.
func touches(player_rect: Rect2) -> bool:
	if not player_rect.has_area():
		return false
	var feet := player_rect.end.y
	var left := position.x - width / 2.0
	var right := position.x + width / 2.0
	return absf(feet - position.y) <= _tolerance and player_rect.end.x > left and player_rect.position.x < right


## The state changes of a step in `direction`: the plate's flag and every
## shutter's target. `[{id, state}]`, partial states.
func step_changes(direction: int) -> Array:
	var closes := direction >= 0
	var changes: Array = [{"id": object_id, "state": {"mark": MARK_CLOSE if closes else MARK_OPEN}}]
	for id in target_ids:
		changes.append({"id": id, "state": {"target": Shutter.CLOSED_MAX if closes else 0}})
	return changes


## Called by RoomTime after every tick with the player's rect and the rects of
## minecart wheels (D168). A new step (nothing pressed it last tick) applies
## the plate's changes through `room.apply_change`; the room is an argument,
## never kept.
func sense(room: Object, direction: int, player_rect: Rect2, wheels: Array = []) -> void:
	var now := touches(player_rect)
	for wheel: Variant in wheels:
		if wheel is Rect2 and touches(wheel):
			now = true
	if now and not _touching:
		for change: Variant in step_changes(direction):
			var c := change as Dictionary
			room.call("apply_change", str(c["id"]), c["state"])
	_touching = now


## Back to the room as loaded: no step in progress.
func forget_step() -> void:
	_touching = false


func _draw() -> void:
	if _kit != null:
		_draw_kit()
		return
	var rect := Rect2(Vector2(-width / 2.0, -6.0), Vector2(width, 6.0))
	draw_rect(rect, BODY_COLOR)
	draw_rect(rect, EDGE_COLOR, false, 2.0)
	for i in range(1, 6):
		var x := -width / 2.0 + width * i / 6.0
		draw_line(Vector2(x, -6.0), Vector2(x, 0.0), EDGE_COLOR, 2.0)
	# The flag on a post at the plate's left end: down closes, up opens.
	var post := Vector2(-width / 2.0 - 10.0, 0.0)
	draw_line(post, post + Vector2(0.0, -48.0), POST_COLOR, 3.0)
	if mark != MARK_NONE:
		var tip := post + Vector2(0.0, -16.0 if mark == MARK_CLOSE else -48.0)
		var dir := 1.0 if mark == MARK_CLOSE else -1.0
		var arrow := PackedVector2Array([tip + Vector2(2.0, 0.0), tip + Vector2(18.0, -dir * 14.0), tip + Vector2(-14.0, -dir * 14.0)])
		draw_colored_polygon(arrow, FLAG_COLOR)
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-6.0, 22.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, BODY_COLOR)


## Painted room look (level 04): recessed worn plate flush with the floor top
## so her boots walk over it cleanly, a Night Shop indicator panel with a
## turned arrow plate from the kit, and a muted factory paint band pairing the
## plate with its target mechanism (no blockout letters).
func _draw_kit() -> void:
	var half := width / 2.0
	# Dark recessed slot + slim weathered plate sitting flush with the walking line.
	draw_rect(Rect2(-half - 2.0, -1.0, width + 4.0, 10.5), Color(0.05, 0.04, 0.04, 0.85))
	draw_texture_rect(_kit, Rect2(-half, -2.0, width, 10.0), false, Color(0.68, 0.64, 0.58))
	if _link_color.a > 0.0:
		draw_rect(Rect2(-half + 4.0, 4.5, width - 8.0, 3.0), _link_color.darkened(0.1))
	# Industrial indicator panel on a short iron post beside the plate.
	var px := -half - 16.0
	var post_r := Rect2(px - 2.5, -32.0, 5.0, 32.0)
	if _post_kit != null:
		KitTextures.draw_down(self, _post_kit, post_r, Color(0.75, 0.72, 0.7))
	else:
		draw_rect(post_r, POST_COLOR)
	var box_at := Vector2(px, -42.0)
	var box_r := Rect2(box_at - Vector2(15.0, 15.0), Vector2(30.0, 30.0))
	if _box_kit != null:
		draw_texture_rect(_box_kit, box_r, false, Color(0.85, 0.82, 0.78))
	else:
		draw_rect(box_r, POST_COLOR)
	# Dark recessed display face so the directional arrow reads clearly from afar.
	draw_rect(Rect2(box_at + Vector2(-10.0, -7.0), Vector2(20.0, 18.0)), Color(0.08, 0.07, 0.07, 0.92))
	if _link_color.a > 0.0:
		draw_rect(Rect2(box_r.position + Vector2(3.0, 2.0), Vector2(box_r.size.x - 6.0, 4.0)), _link_color)
	if mark != MARK_NONE and _arrow_kit != null:
		var angle := PI / 2.0 if mark == MARK_CLOSE else -PI / 2.0
		var arrow_tint := Color(1.0, 0.96, 0.88)
		ObjectLook.draw_turned(self, _arrow_kit, box_at + Vector2(0.0, 2.0), Vector2(18.0, 14.0), angle, arrow_tint)
