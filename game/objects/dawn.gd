class_name Dawn
extends Node2D
## The end of level 10 v3 (card docs/levels/05_new.md: «в дверь: цех оживает
## на обоих этажах — и рассвет»). When the room is completed (the parent's
## `completed`), for `dawn_seconds` of `partner_look`: the camera pulls back
## to the whole shop, the night's dark of the room (`WorldLight`'s
## CanvasModulate) warms to the light of morning, and a warm glow rises from
## the open door `glow_at` and spreads over the hall. `LevelRoom` waits for it
## (`seconds()`) before the next level. Only the look; nothing recorded.

const MORNING := Color("#f3dcc0")
const GLOW := Color("#ffb46b")

## Where the morning comes in: the door, room px.
@export var glow_at := Vector2.ZERO
## How far the glow spreads at the end, px.
@export var reach_px := 1600.0

var _seconds := 4.0
var _left := -1.0
var _night := Color.WHITE
var _dark: CanvasModulate


func _ready() -> void:
	_seconds = float((Content.objects().get("partner_look", {}) as Dictionary).get("dawn_seconds", 4.0))
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow
	z_index = 30
	var room := get_parent()
	if room != null and room.has_signal("completed"):
		room.connect("completed", _begin)


## How long the dawn plays.
func seconds() -> float:
	return _seconds


## How far the dawn has come, 0 … 1 (-1 before the exit).
func progress() -> float:
	if _left < 0.0:
		return -1.0
	return 1.0 - _left / _seconds


func _begin() -> void:
	_left = _seconds
	_dark = get_node_or_null("../WorldLight/Darkness") as CanvasModulate
	if _dark != null:
		_night = _dark.color
	var player := get_node_or_null("../Player")
	if player != null and player.has_method("show_overview"):
		player.call("show_overview", _seconds + 1.0)


func _process(delta: float) -> void:
	if _left < 0.0:
		return
	_left = maxf(_left - delta, 0.0)
	var f := smoothstep(0.0, 1.0, progress())
	if _dark != null:
		_dark.color = _night.lerp(MORNING, f)
	queue_redraw()


func _draw() -> void:
	var f := progress()
	if f <= 0.0:
		return
	var reach := reach_px * (0.2 + 0.8 * f)
	for i in 6:
		var k := float(i) / 6.0
		draw_circle(glow_at, reach * (1.0 - k), Color(GLOW, 0.05 * f))
