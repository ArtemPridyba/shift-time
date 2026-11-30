class_name PanRules
extends RefCounted
## The rules of the counterweight of level 10 «Partner» v3 «Пуск» (card
## docs/levels/05_new.md, D244; С8 session 4), plain data for `PanLift`: pan P
## in the hall and cage L in the boiler room hang on one rope over a pulley
## under the roof. `pos` is how far the pan has gone down (0 up … `travel`
## down); the cage has risen as far.
##
## - Plate D3 is the pan's lock: while weight stands on it the lock is open,
##   and the pan goes down with a heavy cart on it (the cage comes up to the
##   door's platform), up with a light one or none. Without weight on D3 both
##   stand.
## - The emergency grate of the cage opens at the end of the prologue, current
##   or not (the card's τ 12): its opening follows the world tick, so under
##   Shift it shuts again and the replay opens it.
##
## State: { "pos": float px, "grate": int ticks of opening, 0 shut …
## `grate_ticks` open }.

var travel := 1024.0
## Px a world tick.
var speed := 8.0
var grate_tick := 690
var grate_ticks := 30


## The numbers from `objects.pan_lift` of data/objects.json merged with a
## level's settings; seconds of the world clock (D96).
static func from_data(data: Dictionary, time_data: Dictionary, travel_px: float) -> PanRules:
	var rules := PanRules.new()
	var ticks := Content.world_ticks_per_second(time_data)
	rules.travel = travel_px
	rules.speed = travel_px / maxf(float(data.get("ride_seconds", 2)) * ticks, 1.0)
	rules.grate_tick = int(round(float(data.get("grate_open_seconds", 11.5)) * ticks))
	rules.grate_ticks = maxi(int(round(float(data.get("grate_seconds", 0.5)) * ticks)), 1)
	return rules


static func start_state() -> Dictionary:
	return {"pos": 0.0, "grate": 0}


## One tick at the head: `lock_open` (weight on D3), `heavy` (a heavy cart on
## the pan), `tick` (the world tick).
func step(state: Dictionary, lock_open: bool, heavy: bool, tick: int) -> Dictionary:
	var s := state.duplicate()
	if lock_open:
		s["pos"] = move_toward(float(s["pos"]), travel if heavy else 0.0, speed)
	s["grate"] = clampi(tick - grate_tick, 0, grate_ticks)
	return s


## 0 shut … 1 open.
func grate_open(state: Dictionary) -> float:
	return float(state["grate"]) / float(grate_ticks)
