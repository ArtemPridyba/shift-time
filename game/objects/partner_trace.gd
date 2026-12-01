class_name PartnerTrace
extends Node2D
## Her silhouette in level 10 v3 (card docs/levels/05_new.md, «Напарница
## видна»; D244). While the room shows a world tick earlier than her latest (a
## replay, Shift held, also over still ticks at the head) a half-clear figure in the time colour
## walks her old path there; it fades out when she comes close to it.
##
## It keeps its own track of how she stood at each world tick at the head
## (where her feet were, which way she faced, in the air or not, how far she
## had walked), not a part of the room's frames: a recorded part that changes
## while she walks would stop the history from folding still stretches into
## one frame (`Timeline.hold`), and Shift would then rewind less world time.
## An action of hers or of a live source (`RoomTime.acted`) makes the track
## drop what lies from its world tick on, and a reset all of it, so the
## silhouette forgets the work the branch erased; it keeps no more than the
## room's history. Before the first pose of the track she stands at `home`
## (the start in the cage, where she spent the prelude); a pose taken at the
## head is where she really is, in the prelude's time too, once she has come
## back there under Shift (D276).
##
## Where she comes back to the head after a replay or a branch, her old self
## had left for the past there (she held Shift): the track marks a join, and
## the silhouette fades out before it and in after it over `ghost_join_seconds`
## instead of jumping from her old place to her new one (D276).
##
## Under Shift `echo_count` echoes trail the live heroine, one taken every
## `echo_seconds`: a figure of her, ever fainter (D86 left them for after the
## jam; the card takes them). Only the look: nothing reads this node.

## Her size, as the hitbox (D72).
const BODY := Vector2(44, 92)

@export var player_path := NodePath("../Player")
@export var room_time_path := NodePath("../RoomTime")
## Her feet at the start.
@export var home := Vector2.ZERO

## How she stands in the silhouette now.
var feet := Vector2.ZERO
var face := 1
var air := false
var walk := 0.0

var _ticks := PackedInt32Array()
var _feet := PackedVector2Array()
## Bit 0: facing right, bit 1: in the air.
var _flags := PackedByteArray()
var _walks := PackedFloat32Array()
## The world ticks of the joins, growing.
var _joins := PackedInt32Array()
## Whether the room left the head since the last pose: the next is a join.
var _left_head := false
var _join_ticks := 18
var _ghost_alpha := 0.4
var _near_px := 60.0
var _echo_count := 5
var _echo_seconds := 0.12
var _echo_alpha := 0.35
var _colour := Color.WHITE
## Echoes now: [{"feet", "face", "air", "walk"}], the newest first.
var _echoes: Array = []
var _echo_wait := 0.0
var _walked := 0.0
var _last_feet := Vector2.INF
## The room clock whose actions and resets cut the track.
var _watched: RoomTime = null
## When she touches the past, her old self there scatters into sparks (D281):
## {"feet", "face", "air", "walk", "left"} while it lasts, else empty.
var _scatter := {}
var _scatter_seconds := 0.9


func _ready() -> void:
	feet = home
	var data := Content.objects().get("partner_look", {}) as Dictionary
	_ghost_alpha = float(data.get("ghost_alpha", 0.4))
	_near_px = float(data.get("ghost_near_px", 60.0))
	_echo_count = int(data.get("echo_count", 5))
	_echo_seconds = float(data.get("echo_seconds", 0.12))
	_echo_alpha = float(data.get("echo_alpha", 0.35))
	_join_ticks = maxi(int(round(float(data.get("ghost_join_seconds", 0.3)) * Content.world_ticks_per_second(Content.time()))), 1)
	_colour = Content.time_colour()
	_scatter_seconds = float(data.get("scatter_seconds", 0.9))
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	z_index = 4


## How many world ticks the track holds (tests).
func track_size() -> int:
	return _ticks.size()


## The last world tick in the track, -1 while empty (tests).
func track_end() -> int:
	return _ticks[_ticks.size() - 1] if not _ticks.is_empty() else -1


func _physics_process(_delta: float) -> void:
	var room_time := get_node_or_null(room_time_path) as RoomTime
	var player := get_node_or_null(player_path)
	if room_time == null or room_time.world == null or room_time.world.timeline.is_empty():
		return
	var timeline := room_time.world.timeline
	var tick := timeline.world_tick()
	if room_time != _watched:
		_watched = room_time
		room_time.acted.connect(_cut_from)
		room_time.was_reset.connect(_cut_from.bind(-1))
	if not timeline.at_head() or tick <= track_end():
		_left_head = _left_head or not timeline.at_head()
		_show_at(tick)
		return
	var at := home
	var flag := 1
	if player != null:
		var rect: Rect2 = player.call("body_rect")
		at = Vector2(rect.get_center().x, rect.end.y)
		var body := player as CharacterBody2D
		var flying := body != null and not body.is_on_floor()
		if not flying and _last_feet != Vector2.INF:
			_walked = fposmod(_walked + absf(at.x - _last_feet.x), 1000.0)
		flag = (1 if float(player.call("facing")) >= 0.0 else 0) | (2 if flying else 0)
	_last_feet = at
	# Her old self left for the past here and she goes on from another place.
	var before := _feet[_feet.size() - 1] if not _feet.is_empty() else home
	if _left_head and before.distance_to(at) > _near_px:
		_joins.append(tick)
	_left_head = false
	_ticks.append(tick)
	_feet.append(at)
	_flags.append(flag)
	_walks.append(_walked)
	# Keep no more than the room's history.
	var cut := _index_after(timeline.tick_of(timeline.first()) - 1)
	if cut > 1024:
		_ticks = _ticks.slice(cut)
		_feet = _feet.slice(cut)
		_flags = _flags.slice(cut)
		_walks = _walks.slice(cut)
		_joins = _joins.slice(_joins.bsearch(_ticks[0]))
	_show_at(tick)


## How many joins the track holds (tests).
func join_count() -> int:
	return _joins.size()


## An action at world tick `tick` (`RoomTime.acted`): the track forgets that
## tick and all after it, so the pose she takes there in the new branch is
## written again; a reset (-1) forgets everything.
func _cut_from(tick: int) -> void:
	# In the past her old self was there and walks on no more: it scatters.
	if tick >= 0 and track_end() > tick:
		_show_at(tick)
		_scatter = {"feet": feet, "face": face, "air": air, "walk": walk, "left": _scatter_seconds}
	_cut_after(tick - 1 if tick >= 0 else -1)


## Seconds the scatter of her erased old self still shows, 0 without (tests).
func scatter_left() -> float:
	return float(_scatter.get("left", 0.0))


## Forgets the track after world tick `tick`.
func _cut_after(tick: int) -> void:
	_ticks.resize(_index_after(tick))
	_feet.resize(_ticks.size())
	_flags.resize(_ticks.size())
	_walks.resize(_ticks.size())
	_joins.resize(_joins.bsearch(tick + 1))
	_left_head = true


## Index of the first kept tick after `tick`.
func _index_after(tick: int) -> int:
	return _ticks.bsearch(tick + 1)


## The silhouette as she stood at world tick `tick` (the last kept at or before it).
func _show_at(tick: int) -> void:
	var i := _index_after(tick) - 1
	if i < 0:
		feet = home
		face = 1
		air = false
		return
	feet = _feet[i]
	face = 1 if (_flags[i] & 1) != 0 else -1
	air = (_flags[i] & 2) != 0
	walk = _walks[i]


## Whether the silhouette shows now, and how bright (0 hidden).
func ghost_alpha() -> float:
	var room_time := get_node_or_null(room_time_path) as RoomTime
	if room_time == null or room_time.world == null or room_time.world.timeline.world_tick() >= track_end():
		return 0.0
	var player := get_node_or_null(player_path)
	if player == null:
		return _ghost_alpha
	var rect: Rect2 = player.call("body_rect")
	var gap := Vector2(rect.get_center().x, rect.end.y).distance_to(feet)
	return _ghost_alpha * clampf(gap / _near_px - 0.5, 0.0, 1.0) * join_fade(room_time.world.timeline.world_tick())


## 1 away from joins, down to 0 on a join's world tick: the silhouette fades
## out where her old self left for the past and in where she went on.
func join_fade(tick: int) -> float:
	if _joins.is_empty():
		return 1.0
	var i := _joins.bsearch(tick)
	var near := _join_ticks
	if i < _joins.size():
		near = mini(near, _joins[i] - tick)
	if i > 0:
		near = mini(near, tick - _joins[i - 1])
	return clampf(float(near) / float(_join_ticks), 0.0, 1.0)


## How many echoes trail her now (tests).
func echo_count() -> int:
	return _echoes.size()


func _process(delta: float) -> void:
	if not _scatter.is_empty():
		_scatter["left"] = float(_scatter["left"]) - delta
		if float(_scatter["left"]) <= 0.0:
			_scatter = {}
	var manager := get_node_or_null("/root/TimeManager")
	var rewinding := manager != null and int(manager.get("direction")) < 0
	var player := get_node_or_null(player_path)
	_echo_wait -= delta
	if _echo_wait <= 0.0:
		_echo_wait = _echo_seconds
		if rewinding and player != null:
			var rect: Rect2 = player.call("body_rect")
			var body := player as CharacterBody2D
			_echoes.push_front({"feet": Vector2(rect.get_center().x, rect.end.y),
				"face": 1 if float(player.call("facing")) >= 0.0 else -1,
				"air": body != null and not body.is_on_floor(), "walk": _walked})
			_echoes.resize(mini(_echoes.size(), _echo_count))
		elif not _echoes.is_empty():
			_echoes.pop_back()
	queue_redraw()


func _draw() -> void:
	# An echo where she stands now is hidden by her: the trail starts behind her.
	var player := get_node_or_null(player_path)
	var her := Vector2.INF
	if player != null:
		var rect: Rect2 = player.call("body_rect")
		her = Vector2(rect.get_center().x, rect.end.y)
	for i in _echoes.size():
		var echo: Dictionary = _echoes[i]
		if (echo["feet"] as Vector2).distance_to(her) < BODY.x:
			continue
		var fade := _echo_alpha * (1.0 - float(i) / float(maxi(_echo_count, 1)))
		draw_figure(self, echo["feet"], int(echo["face"]), bool(echo["air"]), float(echo["walk"]), Color(_colour, fade))
	var alpha := ghost_alpha()
	if alpha > 0.0:
		draw_figure(self, feet, face, air, walk, Color(_colour, alpha))
	_draw_scatter()


## Her erased old self: the figure fades while sparks fly off it and fall.
func _draw_scatter() -> void:
	if _scatter.is_empty():
		return
	var f := clampf(float(_scatter["left"]) / maxf(_scatter_seconds, 0.01), 0.0, 1.0)
	var at: Vector2 = _scatter["feet"]
	draw_figure(self, at, int(_scatter["face"]), bool(_scatter["air"]), float(_scatter["walk"]), Color(_colour, _ghost_alpha * f * f))
	var gone := 1.0 - f
	for i in 18:
		var dir := Vector2.from_angle(float(i) * TAU / 18.0 + 0.3 * float(i % 3))
		var start := at + Vector2(0.0, -BODY.y * (0.15 + 0.7 * float((i * 7) % 18) / 18.0))
		var speed := 70.0 + float((i * 5) % 7) * 18.0
		var p := start + dir * speed * gone + Vector2(0.0, 160.0 * gone * gone)
		draw_circle(p, 2.0 + 3.0 * f, Color(_colour, f))


## A figure of her drawn on `item` with its feet at `at`: the hard-hat head
## with its bun, the body, arms and legs that swing by `walk` (pixels walked),
## tucked in the air. One colour, a silhouette.
static func draw_figure(item: CanvasItem, at: Vector2, facing: int, in_air: bool, walked: float, colour: Color) -> void:
	var f := float(facing)
	var swing := 0.0 if in_air else sin(walked / 18.0) * 0.5
	var hip := at + Vector2(0.0, -BODY.y * 0.47)
	var shoulder := at + Vector2(f * 2.0, -BODY.y * 0.8)
	var head := at + Vector2(f * 3.0, -BODY.y * 0.9)
	var leg := BODY.y * 0.47
	for side in [-1.0, 1.0]:
		var a: float = swing * side
		var knee := hip + Vector2(sin(a) * leg * 0.5, leg * 0.5)
		var foot := knee + Vector2(sin(a * 0.6 + (0.5 if in_air else 0.0)) * leg * 0.5 * f, leg * (0.35 if in_air else 0.5))
		item.draw_polyline(PackedVector2Array([hip, knee, foot]), colour, 9.0)
		var elbow := shoulder + Vector2(-sin(a) * 16.0, 16.0)
		item.draw_polyline(PackedVector2Array([shoulder, elbow, elbow + Vector2(-sin(a) * 6.0 + f * 6.0, 14.0)]), colour, 7.0)
	item.draw_line(hip, shoulder, colour, 18.0)
	item.draw_circle(head, 9.0, colour)
	item.draw_circle(head + Vector2(-f * 9.0, -2.0), 4.0, colour)
