class_name PlantRules
extends RefCounted
## The rules of the shop's current and water in level 10 «Partner» v3
## «Пуск» (card docs/levels/05_new.md, D244), plain data for `Plant`: one
## tick of furnace F, the current, pump M, the standpipe, tank C and the
## fork Y at the head of history. No nodes: the plant hands in what it read
## from its neighbours (plate D1, stone K, the flood) and pours what comes out.
##
## - The furnace burns while it has fuel, no flood stands over its grate and
##   the jet from a broken standpipe has not soaked it for `soak_ticks`.
## - Current only from the burning furnace. Switch S (`s_door`) sends it to
##   the pump (off) or to door E (on).
## - The pump runs with current and S on the pump. Water goes up the standpipe
##   only while the pipe is whole and the valve under plate D1 is open; a
##   broken pipe throws it as a jet into the furnace.
## - Fork Y (`y_z`) sends the water into tank C (off) or into fire pipe Z
##   (on). C fills one division in `division_ticks` and takes the same water
##   from the sump; Z rains and drains back into the sump with the city's
##   main behind it, so the lower water rises (the card: «Z переполняет
##   сборник»).
## - The lamps follow the current over `light_ticks`.
## - Door E opens over `door_ticks` while current goes to it and shuts again
##   without (С8 session 4).
## - The crane takes its pressure out of C (`spend`) and the wood of W2 set
##   down at DOWN goes into the hopper (`load_wood`): `Plant` applies both.
##
## State (all of it recorded by `Plant`): fire (bool), fuel (ticks of fire
## left), soak (ticks of jet in the furnace, back down 1 a tick without it),
## pipe (bool, whole), c (0 … c_max), run (ticks the pump ran), light
## (0 … LIGHT_MAX), s_door (bool), y_z (bool), door (0 … DOOR_MAX).

const LIGHT_MAX := 1000
const DOOR_MAX := 1000
## One division of tank C in units of `c`: fine, so a division fills in its
## seconds to within a few percent (`c` is on the scale of a water level).
const DIVISION := 10000
## A full tank of lower water (the sump or the flood), as `LOWER_MAX`.
const LOWER_MAX := 10000

var fuel_ticks := 1440
var soak_ticks := 48
var divisions := 3
var start_divisions := 2
## Units of `c` one tick of pumping adds.
var c_step := 3
## Units of the lower water (Water levels, 0 … LOWER_MAX a tank) one
## tick of pumping into C takes from the sump.
var take_step := 4
## Units Z brings into the lower water a tick.
var z_step := 20
var light_step := 21
var door_step := 7
## Ticks of fire the wood of one cart gives the hopper.
var wood_ticks := 45000
## The flood's level from which the furnace is under water.
var drown_level := 3000


## The numbers from `objects.plant` of data/objects.json, merged with a
## level's settings; seconds of the world clock (D96).
static func from_data(data: Dictionary, time_data: Dictionary) -> PlantRules:
	var rules := PlantRules.new()
	var ticks := Content.world_ticks_per_second(time_data)
	rules.fuel_ticks = maxi(int(round(float(data.get("fuel_seconds", 30)) * ticks)), 1)
	rules.soak_ticks = maxi(int(round(float(data.get("jet_seconds", 1)) * ticks)), 1)
	rules.divisions = maxi(int(data.get("c_divisions", 3)), 1)
	rules.start_divisions = clampi(int(data.get("c_start_divisions", 2)), 0, rules.divisions)
	var division_ticks := maxf(float(data.get("division_seconds", 8)) * ticks, 1.0)
	rules.c_step = maxi(int(round(float(DIVISION) / division_ticks)), 1)
	rules.take_step = maxi(int(round(float(data.get("division_sump", 0.15)) * float(LOWER_MAX) / division_ticks)), 1)
	rules.z_step = maxi(int(round(float(LOWER_MAX) / maxf(float(data.get("z_rise_seconds", 10)) * ticks, 1.0))), 1)
	rules.light_step = maxi(int(ceil(float(LIGHT_MAX) / maxf(float(data.get("light_seconds", 1)) * ticks, 1.0))), 1)
	rules.door_step = maxi(int(ceil(float(DOOR_MAX) / maxf(float(data.get("door_seconds", 2)) * ticks, 1.0))), 1)
	rules.wood_ticks = maxi(int(round(float(data.get("wood_seconds", 600)) * ticks)), 1)
	rules.drown_level = clampi(int(round(float(data.get("drown_fraction", 0.3)) * float(LOWER_MAX))), 1, LOWER_MAX)
	return rules


## The full tank C.
func c_max() -> int:
	return divisions * DIVISION


## The plant at the start of the level: the shop alive, C at its start.
func start_state() -> Dictionary:
	return {"fire": true, "fuel": fuel_ticks, "soak": 0, "pipe": true,
		"c": start_divisions * DIVISION, "run": 0, "light": LIGHT_MAX,
		"s_door": false, "y_z": false, "door": 0}


## How many whole divisions tank C shows.
static func shown_divisions(c: int) -> int:
	return int(floor(float(c) / float(DIVISION)))


## One tick at the head. `inputs`: valve (bool, plate D1 pressed), joint_hit
## (bool, stone K lies on the joint), flooded (bool, the flood over the grate),
## lower (int, the water in the sump and the flood). Returns the new state
## plus what the tick did: pour (units into the lower water, negative to
## take), z (Z rains), jet (the broken pipe throws water), up (water goes up
## the standpipe).
func step(state: Dictionary, inputs: Dictionary) -> Dictionary:
	var s := state.duplicate()
	if bool(inputs.get("joint_hit", false)):
		s["pipe"] = false
	if bool(s["fire"]) and (int(s["fuel"]) <= 0 or bool(inputs.get("flooded", false)) or int(s["soak"]) >= soak_ticks):
		s["fire"] = false
	var power := bool(s["fire"])
	if power:
		s["fuel"] = int(s["fuel"]) - 1
	var pump := power and not bool(s["s_door"])
	var jet := pump and not bool(s["pipe"])
	s["soak"] = int(s["soak"]) + 1 if jet else maxi(int(s["soak"]) - 1, 0)
	var up := pump and bool(s["pipe"]) and bool(inputs.get("valve", false))
	var pour := 0
	var z := false
	if up and bool(s["y_z"]):
		z = true
		pour = z_step
	elif up and int(s["c"]) < c_max() and int(inputs.get("lower", 0)) >= take_step:
		s["c"] = mini(int(s["c"]) + c_step, c_max())
		pour = -take_step
	else:
		up = false
	if pump:
		s["run"] = int(s["run"]) + 1
	var light := int(s["light"])
	s["light"] = mini(light + light_step, LIGHT_MAX) if power else maxi(light - light_step, 0)
	var door := int(s.get("door", 0))
	s["door"] = mini(door + door_step, DOOR_MAX) if door_powered(s) else maxi(door - door_step, 0)
	s["pour"] = pour
	s["z"] = z
	s["jet"] = jet
	s["up"] = up
	return s


## Whether the furnace can be lit by a torch now: out, with fuel, no flood
## and dry again (the jet's water steams off 1 tick a tick).
func can_light(state: Dictionary, flooded: bool) -> bool:
	return not bool(state["fire"]) and int(state["fuel"]) > 0 and not flooded and int(state["soak"]) == 0


## Tank C after the crane took `units` of pressure (never below empty).
static func spend(state: Dictionary, units: int) -> Dictionary:
	var s := state.duplicate()
	s["c"] = maxi(int(s["c"]) - units, 0)
	return s


## The hopper after the wood of one cart came down into it.
func load_wood(state: Dictionary) -> Dictionary:
	var s := state.duplicate()
	s["fuel"] = int(s["fuel"]) + wood_ticks
	return s


## Current to door E: the furnace burns and S is on the door.
static func door_powered(state: Dictionary) -> bool:
	return bool(state["fire"]) and bool(state["s_door"])
