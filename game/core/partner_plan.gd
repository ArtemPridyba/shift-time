class_name PartnerPlan
extends RefCounted
## The crane of level 10 «Partner» (card docs/levels/05_new.md, D230): pure
## numbers, no nodes. `PartnerCrane` (objects/) records one state and asks
## this plan for the next one at the head of history; under Shift it only
## restores frames, so her work at the levers replays by itself (rule «A»).
##
## The parts, all in room pixels (y down):
## - the trolley on the rail under the roof, driven by lever T (`powered`):
##   right towards the spring stop by the exit door, left back to the start;
## - the hook and its yellow beam under the trolley, driven by lever H
##   (`hook`: up or down); the lever counts only while the trolley is at the
##   start, over the slot in the shop's ceiling (`aim` takes it there), and
##   the hook goes on to its aim wherever the trolley is;
## - the gate Z on the rail, held by plate P (`target` 0 open, 1000 closed,
##   as for a `Shutter`); while it is not fully open the trolley stops at it;
## - stone K on its console: it holds the exit door (the door follows K's
##   fall); stone S on the ledge over the door.
##
## The strike: the first hard stop of the trolley starts the collapse
## (`struck` counts ticks from it). Hard stops are the closed gate, and the
## chain against the edge of the slot when the trolley is driven while the
## beam is still below the ceiling (that jams the trolley for good). The two
## ends of the rail are soft stops with springs: no strike.
##
## After the strike K creaks for `k_at` ticks, then falls faster and faster
## for `k_fall` ticks into the pool. When it hits the bottom, S falls off its
## ledge (`since` counts its ticks): it lies on the beam if the beam stands
## under it all its width as it reaches the beam, otherwise it falls on down
## the drain and is lost.
## A loose K (after the strike) lies on the beam when the beam comes in under
## it all its width while K is still above it: it slides down onto the beam
## and the trolley stalls under its weight. Where a stone and the beam share
## their rows, the trolley waits until the stone has gone by.
##
## State: {"hook": bool, "aim": bool (the hook's way: up), "powered": bool,
##   "target": int, "gate": int 0…1000,
##   "tx": trolley centre x, "hy": beam top y, "struck": int (-1 before),
##   "jam": bool, "ky": K's top y, "kon": bool K lies on the beam,
##   "since": int ticks of S's fall (-1 before), "sx", "sy": S's top left,
##   "son": bool S lies on the beam, "lost": bool S has gone down the drain}.
## Pixels are whole numbers, so frames compare exactly.

const GATE_MAX := 1000

## Trolley centre at the start, against the gate from the left and from the
## right, and at the spring stop by the door.
var x_start := 0
var x_gate := 0
var x_gate_right := 0
var x_end := 0
var trolley_half := 64
## The gate's span on the rail (for the trolley under it).
var gate_left := 0.0
var gate_right := 0.0
## The beam: width, height, top when the hook is up and when it is down.
var beam_size := Vector2(256, 32)
var hy_up := 0
var hy_down := 0
## The top of the shop's ceiling: the beam must be above it to ride.
var slot_top := 0
## K: its size, its top left on the console, its top on the pool's bottom.
var k_size := Vector2(160, 96)
var k_at_console := Vector2.ZERO
var k_bottom := 0
## S: its size, its top left on the ledge, and the y below which it is lost.
var s_size := Vector2(96, 80)
var s_at_ledge := Vector2.ZERO
var s_lost_y := 0

## Pixels per tick of the trolley and the hook; gate steps per tick.
var trolley_step := 9
var hook_step := 9
var gate_step := 40
## Ticks from the strike until K falls, and of its fall.
var k_at := 150
var k_fall := 270
## Ticks of S's fall down to the beam by the door (it speeds up evenly).
var s_level_ticks := 132
## Pixels per tick a K that lies on the beam slides down onto it.
var slide_step := 8
## Share of K's fall from which the exit door counts as open.
var door_open_share := 0.9
var _s_accel := 0.01


## The plan from the `partner` section of the level's entry (seconds are real:
## ticks of recording, `ticks_per_second`) and the geometry of the scene.
static func from_data(data: Variant, ticks_per_second: float, geometry: Dictionary) -> PartnerPlan:
	var plan := PartnerPlan.new()
	var d: Dictionary = data if data is Dictionary else {}
	var cell := WorldData.CELL
	for key: String in geometry:
		plan.set(key, geometry[key])
	plan.trolley_step = maxi(int(round(float(d.get("trolley_cells_per_second", 8.4)) * cell / ticks_per_second)), 1)
	plan.hook_step = maxi(int(round(float(d.get("hook_cells_per_second", 8.4)) * cell / ticks_per_second)), 1)
	plan.gate_step = maxi(int(ceil(float(GATE_MAX) / maxf(float(d.get("gate_seconds", 0.45)) * ticks_per_second, 1.0))), 1)
	plan.k_at = maxi(int(round(float(d.get("creak_seconds", 2.5)) * ticks_per_second)), 1)
	plan.k_fall = maxi(int(round(float(d.get("k_fall_seconds", 4.5)) * ticks_per_second)), 1)
	plan.s_level_ticks = maxi(int(round(float(d.get("s_to_beam_seconds", 2.2)) * ticks_per_second)), 1)
	plan.slide_step = maxi(int(round(float(d.get("slide_cells_per_second", 7.5)) * cell / ticks_per_second)), 1)
	plan.door_open_share = float(d.get("door_open_share", 0.9))
	plan.aim()
	return plan


## Problems of the `partner` section; an empty list means it is fine.
static func validate(data: Variant, where: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data is Dictionary:
		errors.append("%s: 'partner' must be an object" % where)
		return errors
	for key: String in ["trolley_cells_per_second", "hook_cells_per_second", "gate_seconds", "creak_seconds",
			"k_fall_seconds", "s_to_beam_seconds", "slide_cells_per_second"]:
		var value: Variant = (data as Dictionary).get(key)
		if not Content._is_number(value) or float(value) <= 0.0:
			errors.append("%s: partner.%s must be a number above 0" % [where, key])
	var share: Variant = (data as Dictionary).get("door_open_share")
	if not Content._is_number(share) or float(share) <= 0.0 or float(share) > 1.0:
		errors.append("%s: partner.door_open_share must be a number in (0, 1]" % where)
	return errors


## Derived numbers once the geometry is set.
func aim() -> void:
	var drop := float(hy_up) - (s_at_ledge.y + s_size.y)
	_s_accel = maxf(drop, 1.0) / float(s_level_ticks * s_level_ticks)


## The state of the room as built: hook down, trolley at the start, gate shut,
## the stones in their places.
func initial(gate_closed := true) -> Dictionary:
	return {"hook": false, "aim": false, "powered": false, "target": GATE_MAX if gate_closed else 0,
		"gate": GATE_MAX if gate_closed else 0, "tx": x_start, "hy": hy_down, "struck": -1, "jam": false,
		"ky": int(k_at_console.y), "kon": false, "since": -1,
		"sx": int(s_at_ledge.x), "sy": int(s_at_ledge.y), "son": false, "lost": false}


## The beam's rect for a trolley at `tx` and a beam top at `hy`.
func beam_rect(tx: int, hy: int) -> Rect2:
	return Rect2(Vector2(float(tx) - beam_size.x / 2.0, float(hy)), beam_size)


func k_rect(state: Dictionary) -> Rect2:
	return Rect2(Vector2(k_at_console.x, float(state["ky"])), k_size)


func s_rect(state: Dictionary) -> Rect2:
	return Rect2(Vector2(float(state["sx"]), float(state["sy"])), s_size)


## K's top on its own fall `struck` ticks after the strike.
func k_fall_y(struck: int) -> int:
	if struck <= k_at:
		return int(k_at_console.y)
	var u := minf(float(struck - k_at) / float(k_fall), 1.0)
	return int(k_at_console.y + round((float(k_bottom) - k_at_console.y) * u * u))


## S's top on its fall `since` ticks after it left the ledge.
func s_fall_y(since: int) -> int:
	return int(s_at_ledge.y + round(_s_accel * float(since * since)))


## How far K has fallen, 0 on its console … 1 on the pool's bottom: the exit
## door and the height gauge follow it.
func k_share(state: Dictionary) -> float:
	var whole := float(k_bottom) - k_at_console.y
	return clampf((float(state["ky"]) - k_at_console.y) / maxf(whole, 1.0), 0.0, 1.0)


func door_open(state: Dictionary) -> bool:
	return k_share(state) >= door_open_share


## The share of K's fall at which its top passes the beam's bottom by the
## gate: the mark on the height gauge.
func mark_share() -> float:
	var whole := float(k_bottom) - k_at_console.y
	return clampf((float(hy_up) + beam_size.y - k_at_console.y) / maxf(whole, 1.0), 0.0, 1.0)


## The last tick of `struck` that changes anything: K's fall is over.
func struck_end() -> int:
	return k_at + k_fall


func at_start(state: Dictionary) -> bool:
	return int(state["tx"]) == x_start


## The next state at the head of history.
func step(state: Dictionary) -> Dictionary:
	var s := state.duplicate()
	var tx := int(s["tx"])
	var hy := int(s["hy"])
	# The gate moves towards its target; it never comes down onto the trolley.
	var gate := int(s["gate"])
	var target := int(s["target"])
	if target > gate and not _under_gate(tx):
		gate = mini(gate + gate_step, target)
	elif target < gate:
		gate = maxi(gate - gate_step, target)
	s["gate"] = gate
	# The collapse's clock.
	var struck := int(s["struck"])
	if struck >= 0 and struck < struck_end():
		struck += 1
	s["struck"] = struck
	_step_k(s)
	_step_s(s)
	# Lever H counts only over the slot; the hook stands while something
	# lies on the beam.
	if tx == x_start:
		s["aim"] = bool(s["hook"])
	if not bool(s["kon"]) and not bool(s["son"]):
		var aim_y := hy_up if bool(s["aim"]) else hy_down
		hy = mini(hy + hook_step, aim_y) if aim_y > hy else maxi(hy - hook_step, aim_y)
		s["hy"] = hy
	_step_trolley(s)
	return s


func _under_gate(tx: int) -> bool:
	return float(tx + trolley_half) > gate_left and float(tx - trolley_half) < gate_right


func _step_k(s: Dictionary) -> void:
	var ky := int(s["ky"])
	if bool(s["kon"]):
		# Sliding down onto the beam it lies on.
		var rest := int(s["hy"]) - int(k_size.y)
		s["ky"] = mini(ky + slide_step, rest)
		return
	if ky >= k_bottom:
		return
	var struck := int(s["struck"])
	if struck < 0:
		return
	var beam := beam_rect(int(s["tx"]), int(s["hy"]))
	var k := k_rect(s)
	var next := k_fall_y(struck)
	if _spans(beam, k) and k.end.y <= beam.position.y:
		if next + k_size.y >= beam.position.y or _covers(beam, k):
			# It lies on the beam: it falls onto it or slides down to it.
			s["kon"] = true
			s["ky"] = mini(next, int(beam.position.y - k_size.y))
			return
	s["ky"] = next
	if next >= k_bottom:
		s["ky"] = k_bottom
		if int(s["since"]) < 0:
			s["since"] = 0


func _step_s(s: Dictionary) -> void:
	var since := int(s["since"])
	if since < 0 or bool(s["son"]) or bool(s["lost"]):
		if bool(s["son"]):
			s["sy"] = int(s["hy"]) - int(s_size.y)
		return
	since += 1
	s["since"] = since
	var beam := beam_rect(int(s["tx"]), int(s["hy"]))
	var rect := s_rect(s)
	var next := s_fall_y(since)
	if _covers(beam, rect) and rect.end.y <= beam.position.y and next + s_size.y >= beam.position.y:
		s["son"] = true
		s["sy"] = int(beam.position.y - s_size.y)
		return
	if next >= s_lost_y:
		s["lost"] = true
		next = s_lost_y
	s["sy"] = next


func _step_trolley(s: Dictionary) -> void:
	if bool(s["jam"]) or bool(s["kon"]):
		return
	var tx := int(s["tx"])
	var hy := int(s["hy"])
	var way := 1 if bool(s["powered"]) else -1
	if (way > 0 and tx >= x_end) or (way < 0 and tx <= x_start):
		return
	if float(hy) + beam_size.y > float(slot_top):
		# The chain against the edge of the slot: a hard stop, jammed for good.
		if way > 0:
			s["jam"] = true
			_strike(s)
		return
	var next := clampi(tx + way * trolley_step, x_start, x_end)
	var hard := false
	if int(s["gate"]) > 0:
		if way > 0 and tx <= x_gate and next > x_gate:
			next = x_gate
			hard = true
		elif way < 0 and tx >= x_gate_right and next < x_gate_right:
			next = x_gate_right
			hard = true
	if next != tx and _blocked_by_stone(s, next, hy):
		return
	if hard and next == tx:
		# Pressing against the shut gate: the strike already happened, or
		# happens now if it stood there from the start.
		_strike(s)
		return
	var moved := next - tx
	s["tx"] = next
	if bool(s["son"]):
		s["sx"] = int(s["sx"]) + moved
	if hard:
		_strike(s)


func _strike(s: Dictionary) -> void:
	if int(s["struck"]) < 0:
		s["struck"] = 0


## True when the beam at `tx` would share its rows with a stone it is under or
## beside (a stone lying on it does not count).
func _blocked_by_stone(s: Dictionary, tx: int, hy: int) -> bool:
	var beam := beam_rect(tx, hy)
	if not bool(s["kon"]) and _spans(beam, k_rect(s)) and _rows_meet(beam, k_rect(s)):
		return true
	if not bool(s["son"]) and int(s["since"]) >= 0 and not bool(s["lost"]) \
			and _spans(beam, s_rect(s)) and _rows_meet(beam, s_rect(s)):
		return true
	return false


## True when `a` and `b` overlap along x.
static func _spans(a: Rect2, b: Rect2) -> bool:
	return a.position.x < b.end.x and a.end.x > b.position.x


## True when `a` covers all of `b`'s width.
static func _covers(a: Rect2, b: Rect2) -> bool:
	return a.position.x <= b.position.x and a.end.x >= b.end.x


static func _rows_meet(a: Rect2, b: Rect2) -> bool:
	return a.position.y < b.end.y and a.end.y > b.position.y
