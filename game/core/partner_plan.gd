class_name PartnerPlan
extends RefCounted
## The crane of level 10 «Partner» (card docs/levels/05_new.md, scheme v2,
## D233): pure numbers, no nodes. `PartnerCrane` (objects/) records one state
## and asks this plan for the next one at the head of history; under Shift it
## only restores frames, so her work at the levers and on the plate replays by
## itself (rule «A»).
##
## The parts, all in room pixels (y down):
## - the hook and its yellow beam under the trolley, driven by lever H down in
##   the pump room (`hook`: up or down); the lever counts only while the
##   trolley is at the start, over the slot in the hall's floor (`aim` takes it
##   there). The tank by the slot is the hook's hydraulics: its level follows
##   the hook (`tank_share`), full with the hook down, empty with it up;
## - the trolley on the rail under the roof, driven by lever T up on the
##   gallery (`powered`): right towards the spring stop by the exit, left back
##   to the start;
## - the gate Z on the rail, held by plate P (`target` 0 open, 1000 closed, as
##   for a `Shutter`); while it is not fully open the trolley stops at it;
## - stone K on its console: when it lies on the hall's floor the exit door
##   opens (`door_fraction`).
##
## The strike: the first hard stop of the trolley starts the collapse
## (`struck` counts ticks from it) and throws her off the beam (the crane does
## that). Hard stops are the closed gate, and the chain against the edge of
## the gallery when the trolley is driven while the beam is still below it
## (that jams the trolley for good). The two ends of the rail are soft stops
## with springs: no strike.
##
## After the strike K creaks for `k_at` ticks, then falls faster and faster
## for `k_fall` ticks onto the floor. The door's wheel turns as K falls (the
## rod pulls it) up to `door_wheel_share`; once K lies on the floor the leaf
## comes off and slides open in `door_ticks` (`dt` counts them). Those ticks
## are recorded, so under Shift the door shuts first and then K rises.
## A loose K (after the strike) lies on the beam when it falls onto it, or when
## the beam comes in under it all its width while K is still above it: it
## slides down onto the beam and the trolley stalls under its weight. Where K
## and the beam share their rows, the trolley waits until K has gone by.
##
## State: {"hook": bool, "aim": bool (the hook's way: up), "powered": bool,
##   "target": int, "gate": int 0…1000, "tx": trolley centre x, "hy": beam top
##   y, "struck": int (-1 before), "jam": bool, "ky": K's top y, "kon": bool K
##   lies on the beam, "dt": int ticks of the door since K lay (-1 before)}.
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
## The beam's bottom must be above this to ride (the gallery's top).
var clear_y := 0
## K: its size, its top left on the console, its top on the hall's floor.
var k_size := Vector2(128, 80)
var k_at_console := Vector2.ZERO
var k_bottom := 0

## Pixels per tick of the trolley and the hook; gate steps per tick.
var trolley_step := 9
var hook_step := 9
var gate_step := 40
## Ticks from the strike until K falls, and of its fall.
var k_at := 180
var k_fall := 150
## Ticks of the door's leaf once K lies; the wheel's share of the opening.
var door_ticks := 150
var door_wheel_share := 0.5
## Pixels per tick a K that lies on the beam slides down onto it.
var slide_step := 8
## The throw off the beam at the strike: px/s sideways (+ along the
## trolley's way) and up, and how long the keys are ignored.
var shove := Vector2(700, -260)
var shove_seconds := 0.45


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
	plan.k_at = maxi(int(round(float(d.get("creak_seconds", 3.0)) * ticks_per_second)), 1)
	plan.k_fall = maxi(int(round(float(d.get("k_fall_seconds", 2.5)) * ticks_per_second)), 1)
	plan.door_ticks = maxi(int(round(float(d.get("door_seconds", 2.5)) * ticks_per_second)), 1)
	plan.door_wheel_share = float(d.get("door_wheel_share", 0.5))
	plan.slide_step = maxi(int(round(float(d.get("slide_cells_per_second", 7.5)) * cell / ticks_per_second)), 1)
	plan.shove = Vector2(float(d.get("shove_px_per_second", 700)), -float(d.get("shove_up_px_per_second", 260)))
	plan.shove_seconds = float(d.get("shove_seconds", 0.45))
	return plan


## Problems of the `partner` section; an empty list means it is fine.
static func validate(data: Variant, where: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data is Dictionary:
		errors.append("%s: 'partner' must be an object" % where)
		return errors
	for key: String in ["trolley_cells_per_second", "hook_cells_per_second", "gate_seconds", "creak_seconds",
			"k_fall_seconds", "door_seconds", "slide_cells_per_second", "shove_px_per_second",
			"shove_up_px_per_second", "shove_seconds"]:
		var value: Variant = (data as Dictionary).get(key)
		if not Content._is_number(value) or float(value) <= 0.0:
			errors.append("%s: partner.%s must be a number above 0" % [where, key])
	var share: Variant = (data as Dictionary).get("door_wheel_share")
	if not Content._is_number(share) or float(share) < 0.0 or float(share) >= 1.0:
		errors.append("%s: partner.door_wheel_share must be a number in [0, 1)" % where)
	return errors


## The state of the room as built: hook down, trolley at the start, gate shut,
## K on its console.
func initial(gate_closed := true) -> Dictionary:
	return {"hook": false, "aim": false, "powered": false, "target": GATE_MAX if gate_closed else 0,
		"gate": GATE_MAX if gate_closed else 0, "tx": x_start, "hy": hy_down, "struck": -1, "jam": false,
		"ky": int(k_at_console.y), "kon": false, "dt": -1}


## The beam's rect for a trolley at `tx` and a beam top at `hy`.
func beam_rect(tx: int, hy: int) -> Rect2:
	return Rect2(Vector2(float(tx) - beam_size.x / 2.0, float(hy)), beam_size)


func k_rect(state: Dictionary) -> Rect2:
	return Rect2(Vector2(k_at_console.x, float(state["ky"])), k_size)


## K's top on its own fall `struck` ticks after the strike.
func k_fall_y(struck: int) -> int:
	if struck <= k_at:
		return int(k_at_console.y)
	var u := minf(float(struck - k_at) / float(k_fall), 1.0)
	return int(k_at_console.y + round((float(k_bottom) - k_at_console.y) * u * u))


## How far K has fallen, 0 on its console … 1 on the floor.
func k_share(state: Dictionary) -> float:
	var whole := float(k_bottom) - k_at_console.y
	return clampf((float(state["ky"]) - k_at_console.y) / maxf(whole, 1.0), 0.0, 1.0)


## How far the exit door has opened, 0 shut … 1 open: the wheel turns with
## K's fall, the leaf slides once K lies on the floor.
func door_fraction(state: Dictionary) -> float:
	var dt := int(state["dt"])
	if dt < 0:
		return door_wheel_share * k_share(state)
	return door_wheel_share + (1.0 - door_wheel_share) * float(dt) / float(door_ticks)


func door_open(state: Dictionary) -> bool:
	return int(state["dt"]) >= door_ticks


## The tank by the slot follows the hook: 1 full (hook down) … 0 empty (up).
func tank_share(state: Dictionary) -> float:
	return clampf(float(int(state["hy"]) - hy_up) / maxf(float(hy_down - hy_up), 1.0), 0.0, 1.0)


## The last tick of `struck` that changes anything: K's fall is over.
func struck_end() -> int:
	return k_at + k_fall


## The last world tick after the strike that changes anything when nothing
## else moves: the door is fully open. After it the head stands (D56).
func settled_after_strike() -> int:
	return struck_end() + door_ticks


func at_start(state: Dictionary) -> bool:
	return int(state["tx"]) == x_start


## True when the trolley stopped hard between `before` and `after`: the tick
## of the strike (the crane throws her off the beam).
static func struck_now(before: Dictionary, after: Dictionary) -> bool:
	return int(before.get("struck", -1)) < 0 and int(after.get("struck", -1)) >= 0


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
	var dt := int(s["dt"])
	if dt >= 0:
		s["dt"] = mini(dt + 1, door_ticks)
	elif int(s["ky"]) >= k_bottom and not bool(s["kon"]):
		s["dt"] = 0
	# Lever H counts only over the slot; the hook stands while K lies on it.
	if tx == x_start:
		s["aim"] = bool(s["hook"])
	if not bool(s["kon"]):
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
	s["ky"] = mini(next, k_bottom)


func _step_trolley(s: Dictionary) -> void:
	if bool(s["jam"]) or bool(s["kon"]):
		return
	var tx := int(s["tx"])
	var hy := int(s["hy"])
	var way := 1 if bool(s["powered"]) else -1
	if (way > 0 and tx >= x_end) or (way < 0 and tx <= x_start):
		return
	if float(hy) + beam_size.y > float(clear_y):
		# The chain against the edge of the gallery: a hard stop, jammed for good.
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
	if next != tx and _blocked_by_k(s, next, hy):
		return
	if hard and next == tx:
		# Pressing against the shut gate: the strike already happened, or
		# happens now if it stood there from the start.
		_strike(s)
		return
	s["tx"] = next
	if hard:
		_strike(s)


func _strike(s: Dictionary) -> void:
	if int(s["struck"]) < 0:
		s["struck"] = 0


## True when the beam at `tx` would share its rows with K beside or under it
## (a K lying on it does not count).
func _blocked_by_k(s: Dictionary, tx: int, hy: int) -> bool:
	var beam := beam_rect(tx, hy)
	return not bool(s["kon"]) and _spans(beam, k_rect(s)) and _rows_meet(beam, k_rect(s))


## True when `a` and `b` overlap along x.
static func _spans(a: Rect2, b: Rect2) -> bool:
	return a.position.x < b.end.x and a.end.x > b.position.x


## True when `a` covers all of `b`'s width.
static func _covers(a: Rect2, b: Rect2) -> bool:
	return a.position.x <= b.position.x and a.end.x >= b.end.x


static func _rows_meet(a: Rect2, b: Rect2) -> bool:
	return a.position.y < b.end.y and a.end.y > b.position.y
