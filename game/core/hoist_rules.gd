class_name HoistRules
extends RefCounted
## The rules of the crane of level 10 «Partner» v3 «Пуск» (card
## docs/levels/05_new.md, D244; С8 session 4), plain data for `HoistCrane`:
## one tick of the hook in the shaft between the stations UP (the store, y 0)
## and DOWN (the cradle over the hopper, y `travel`).
##
## - Lever T sends the hook to the other station; it works only while the hook
##   stands at a station.
## - The prologue's run is a rule, not an event of the prelude (a branch at
##   τ ≤ 3 would cut an event away): while `auto` holds, the hook sets off down
##   on world tick `auto_tick` by itself. T takes it over.
## - Leaving a station the hook takes the cart standing there (the caller
##   names it); it lets it go where it arrives.
## - The crane is hydraulic: every tick of the way takes pressure from tank C,
##   one division a trip empty or with an empty cart, two with a heavy one
##   (`cost(heavy)` a tick). Without the pressure for a tick the hook stops
##   where it is and drops what it carries; it goes on once there is pressure
##   again.
## - A hook with a cart never comes into a station where another cart stands:
##   it waits `stand_off` px above it, spending nothing.
##
## State: { "y": float px down from UP, "to": int (0 UP, 1 DOWN), "cart":
## String (the cart on the hook, empty for none), "auto": bool }.

const UP := 0
const DOWN := 1

var travel := 1024.0
## Px a world tick.
var speed := 4.0
## Pressure (units of `PlantRules.DIVISION`) a tick of a trip empty.
var unit := 30
var auto_tick := 375
var stand_off := 80.0


## The numbers from `objects.hoist` of data/objects.json merged with a level's
## settings; seconds of the world clock (D96). `travel` is the shaft in px.
static func from_data(data: Dictionary, time_data: Dictionary, shaft_px: float) -> HoistRules:
	var rules := HoistRules.new()
	var ticks := Content.world_ticks_per_second(time_data)
	var trip := maxi(int(round(float(data.get("trip_seconds", 4)) * ticks)), 1)
	rules.travel = shaft_px
	rules.speed = shaft_px / float(trip)
	rules.unit = int(floor(float(PlantRules.DIVISION) * float(data.get("trip_divisions", 1)) / float(trip)))
	rules.auto_tick = int(round(float(data.get("auto_seconds", 5)) * ticks))
	rules.stand_off = float(data.get("stand_off_px", 80))
	return rules


## The hook at UP, the prologue's run still to come.
static func start_state() -> Dictionary:
	return {"y": 0.0, "to": UP, "cart": "", "auto": true}


## Pressure a tick of a trip: one division a trip, two with a heavy cart.
func cost(heavy: bool) -> int:
	return unit * (2 if heavy else 1)


## Where the hook is going, px.
func target_y(state: Dictionary) -> float:
	return travel if int(state["to"]) == DOWN else 0.0


## The hook stands where it was sent: T works.
func stands(state: Dictionary) -> bool:
	return is_equal_approx(float(state["y"]), target_y(state))


## The station the hook stands at, or -1 between them.
func station_at(y: float) -> int:
	if is_zero_approx(y):
		return UP
	if is_equal_approx(y, travel):
		return DOWN
	return -1


## What lever T changes.
static func call_change(state: Dictionary) -> Dictionary:
	return {"to": DOWN if int(state["to"]) == UP else UP, "auto": false}


## One tick at the head. `inputs`: tick (the world tick), here (the cart
## standing at the station the hook stands at, "" for none), heavy (the cart on
## the hook, or the one it would take, is heavy), pressure (units in tank C),
## busy (a cart stands at the station the hook goes to). Returns the new state
## plus what the tick did: spend (pressure taken), picked (the cart taken
## onto the hook), landed (the cart let go at a station), dropped (the cart
## that fell off).
func step(state: Dictionary, inputs: Dictionary) -> Dictionary:
	var s := state.duplicate()
	s["spend"] = 0
	s["picked"] = ""
	s["landed"] = ""
	s["dropped"] = ""
	if bool(s["auto"]) and int(inputs.get("tick", 0)) >= auto_tick:
		s["auto"] = false
		s["to"] = DOWN
	var y := float(s["y"])
	var target := target_y(s)
	if is_equal_approx(y, target):
		s["y"] = target
		return s
	if str(s["cart"]) == "" and station_at(y) >= 0 and str(inputs.get("here", "")) != "":
		s["cart"] = str(inputs["here"])
		s["picked"] = s["cart"]
	var carrying := str(s["cart"]) != ""
	var next := move_toward(y, target, speed)
	if carrying and bool(inputs.get("busy", false)):
		var short := target - stand_off if target > y else target + stand_off
		next = minf(next, short) if target > y else maxf(next, short)
		if (target > y and next <= y) or (target < y and next >= y):
			return s
	var price := cost(carrying and bool(inputs.get("heavy", false)))
	if int(inputs.get("pressure", 0)) < price:
		if carrying:
			s["dropped"] = s["cart"]
			s["cart"] = ""
		return s
	s["spend"] = price
	s["y"] = next
	if is_equal_approx(next, target):
		s["y"] = target
		if carrying:
			s["landed"] = s["cart"]
			s["cart"] = ""
	return s
