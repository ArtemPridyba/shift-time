extends SceneTree
## Plays level_12 (task С8, «Напарница» v3) by the steps of its card
## (docs/levels/05_new.md, «Решение по шагам») watching the state of the world,
## and writes the keys it pressed, tick by tick, as a solution file of
## `game/tests/solutions/`. The test runner then only replays that file.
##
##   godot --headless --fixed-fps 60 --path game --script $PWD/tools/solve_level_12.gd -- [plan] [--write]
##
## `plan` is `solution` (default) or the name of a wrong attempt (see PLANS);
## without `--write` it only plays and prints the steps.

const LEVEL := "level_12"
const SETTLE_TICKS := 2
const CELL := 64.0
const OUT_DIR := "res://tests/solutions"

var room: Node
var room_time: RoomTime
var player: CharacterBody2D
var plant: Plant
var crane: HoistCrane
var pan: PanLift
var torch: Torch
var v: RailCart
var w2: RailCart
var stone: HangingStone
var barrier: WoodZone
## The cab by UP (D277): its floor one cell over the hall's, T, H and D2 in it.
const CAB_FLOOR_Y := 13.9 * CELL
## On the cradle UP, right of the cab: from here she jumps up into it.
const CAB_STEP_X := 12.5 * CELL
const T_X := 11.3 * CELL
const H_X := 10.2 * CELL
const D2_X := 9.0 * CELL
const U_X := 25.3 * CELL
const B_X := 31.4 * CELL
const D3_X := 36.9 * CELL
const OFF_D3_X := 38.5 * CELL
const S_X := 43.6 * CELL
const CAGE_X := 47.0 * CELL
const EXIT_X := 50.1 * CELL
var _keys: Array[String] = []
var _held: Array = []
var _tick := 0
var _plan := "solution"
var _failed := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if not a.begins_with("--"):
			_plan = a
	_run.call_deferred(args.has("--write"))


func _run(write: bool) -> void:
	var manager := root.get_node_or_null("TimeManager")
	if manager != null:
		manager.call("reset")
	room = (load("res://levels/%s.tscn" % LEVEL) as PackedScene).instantiate()
	root.add_child(room)
	for i in SETTLE_TICKS:
		await physics_frame
	room_time = room.get_node("RoomTime")
	player = room.get_node("Player")
	plant = room.get_node("Plant")
	crane = room.get_node("Crane")
	pan = room.get_node("PanLift")
	torch = room.get_node("Torch")
	v = room.get_node("CartV")
	w2 = room.get_node("CartW2")
	stone = room.get_node("StoneK")
	barrier = room.get_node("BarrierB")
	await call("plan_" + _plan)
	var done := bool(room.get("is_completed"))
	print("END %s: exit=%s ticks=%d failed=%s" % [_plan, done, _tick, _failed])
	if write:
		_write(done)
	quit(0)


# --- plans --------------------------------------------------------------------

func plan_solution() -> void:
	await step_torch()
	await step_v_in_prologue()
	await step_up_on_w2()
	await step_store()
	await step_pan_down()
	await step_s()
	await step_final()


## No Shift: torch, V's brake, S on the door.
func plan_no_shift() -> void:
	await step_torch()
	await walk_to(v.position.x)
	await press()
	await idle(120)
	await walk_to(S_X)
	await press()
	await idle(120)
	log_state("no shift")


## «Зажечь печь факелом сейчас»: the jet from the broken standpipe puts it out.
func plan_relight_now() -> void:
	await step_torch()
	await to_furnace()
	await wait_until(func() -> bool: return plant.fire, 300)
	log_state("relit")
	await jump_to(w2.position.x)
	await wait_until(func() -> bool: return not plant.fire, 600)
	await idle(60)
	log_state("out again")


## «S на дверь сейчас»: no current, the door stays shut; up there anyway.
func plan_door_now() -> void:
	await walk_to(S_X)
	await press()
	await idle(150)
	log_state("S on door")


## «Отпустить V после τ 3»: K has broken the standpipe already.
func plan_v_late() -> void:
	await step_torch()
	await hold_until(["rewind"], func() -> bool: return tau() <= 4.2 and absf(player.position.x - v.position.x) < 30.0, 3000, v.position.x)
	await press(["rewind"])
	await wait_until(func() -> bool: return stone.on_joint() and not v.is_rolling(), 900)
	await idle(60)
	log_state("too late")


## «Перелил бак»: she waits by U and lets C stay full with V on D1: the
## pressure rises, the riser bursts and the water floods the boiler room.
func plan_overflow() -> void:
	await step_torch()
	await step_v_in_prologue()
	await step_up_on_w2()
	await store_w2_away()
	await walk_to(U_X)
	await wait_until(func() -> bool: return plant.c >= 3 * PlantRules.DIVISION, 6000)
	log_state("C full")
	await wait_until(func() -> bool: return plant.burst, 3000)
	log_state("burst")
	await wait_until(func() -> bool: return not plant.fire, 3000)
	await idle(240)
	log_state("flooded")


## «Наверх без факела»: she takes the torch and puts it back on its stand
## (walking through it); B stays, V stops before it, the pan stays empty.
func plan_no_torch() -> void:
	await step_torch()
	await walk_to(torch.home.x + 150.0)
	await walk_to(v.position.x)
	log_state("torch back")
	await step_v_in_prologue()
	await step_up_on_w2()
	await store_w2_away()
	await burn_b()
	await pull_u_when_full()
	await v_up()
	await v_to_pan()
	await idle(60)
	log_state("B whole")


## «U раньше, чем C полон»: the hook stops in the shaft with heavy V and
## drops it.
func plan_u_early() -> void:
	await step_torch()
	await step_v_in_prologue()
	await step_up_on_w2()
	await t_w2_up()
	await walk_to(U_X)
	await press()
	log_state("U early")
	await to_cab(H_X)
	await press()
	await walk_to(D2_X)
	await wait_until(func() -> bool: return w2.segment == "hall_dead_end" and not w2.is_rolling(), 1000)
	await walk_to(T_X)
	await press()
	await wait_until(func() -> bool: return v.stands_at_end("boiler") and crane.stands(), 2000)
	log_state("V on DOWN")
	await press()
	await wait_until(func() -> bool: return crane.cart == "" and v.stands_at_end("boiler") and v.lift == "", 900)
	await idle(60)
	log_state("V dropped")


## «H к чаше, когда на UP пустая W2»: the light cart takes the pan, D3 does
## nothing.
func plan_empty_on_pan() -> void:
	await step_torch()
	await step_v_in_prologue()
	await step_up_on_w2()
	await t_w2_up()
	await walk_to(D2_X)
	await wait_until(func() -> bool: return w2.segment == "hall_to_pan" and w2.distance > 0.0 and not w2.is_rolling(), 1000)
	await burn_b()
	await wait_until(func() -> bool: return barrier.burn.phase == WoodBurn.Phase.BURNT and not w2.is_rolling() and w2.distance > 1500.0, 900)
	await walk_to(D3_X)
	await idle(240)
	log_state("W2 on pan")


## «Встать на D3 и ждать клеть»: the cage goes up empty.
func plan_d3_alone() -> void:
	await to_d3_with_v_on_pan()
	await idle(240)
	log_state("waits on D3")


## «Шагнуть в шахту»: off D3 into the open shaft of the pan.
func plan_fall() -> void:
	await to_d3_with_v_on_pan()
	await walk_to(41.0 * CELL, [], 300)
	await idle(240)
	log_state("fell")


## «S до работы наверху»: S on the door at the head before the ride up; T
## at τ 9 is a touch earlier in the world than S and erases it. S is not
## thrown again.
func plan_s_first() -> void:
	await step_torch()
	await step_v_in_prologue()
	await walk_to(S_X)
	await press()
	log_state("S first")
	await step_up_on_w2()
	await step_store()
	await step_pan_down()
	await walk_to(S_X)
	await step_final_until_cage_up()
	await idle(240)
	log_state("door shut")


## «S на дверь, пока C не полон»: S at τ ~5, the pump stops, C runs dry.
func plan_s_before_full() -> void:
	await step_torch()
	await step_v_in_prologue_released()
	await walk_to(S_X)
	await press()
	log_state("S early")
	await step_up_on_w2()
	await t_w2_up()
	await walk_to(H_X)
	await press()
	await walk_to(D2_X)
	await wait_until(func() -> bool: return w2.segment == "hall_dead_end" and not w2.is_rolling(), 1000)
	await walk_to(T_X)
	await press()
	await idle(600)
	log_state("no pressure")


## 1. The torch by the cage.
func step_torch() -> void:
	await idle(40)
	await walk_to(torch.position.x)
	await press()
	log_state("torch")


## 2. Under Shift back to τ ≤ 3 (K still on its rope), V's brake off.
func step_v_in_prologue() -> void:
	await step_v_in_prologue_released()
	await wait_until(func() -> bool: return stone.in_catcher("V") and not v.is_rolling() and crane.stands(), 2000)
	log_state("K in V")


func step_v_in_prologue_released() -> void:
	await hold_until(["rewind"], func() -> bool: return tau() <= 2.5 and absf(player.position.x - v.position.x) < 30.0, 3000, v.position.x)
	await press(["rewind"])
	log_state("V let go")
	await idle(30)


## 3. Into the empty W2 on DOWN; under Shift up the shaft to UP; off at UP.
func step_up_on_w2() -> void:
	await into_w2()
	await ride_up()
	await walk_to(CAB_STEP_X)
	log_state("at UP")


func into_w2() -> void:
	await walk_to(16.6 * CELL)
	await jump_to(w2.position.x)
	log_state("in W2")


func ride_up() -> void:
	await hold_until(["rewind"], func() -> bool: return is_zero_approx(crane.y), 2000)
	log_state("top")


## Over the pit of DOWN to the furnace.
func to_furnace() -> void:
	await walk_to(16.6 * CELL)
	await jump_to(w2.position.x)
	await jump_to(10.0 * CELL)


## 4. At the head: W2 up, into the dead end, the empty hook down, B burnt,
## U once C is full, heavy V up, to the pan.
func step_store() -> void:
	await store_w2_away()
	await burn_b()
	await pull_u_when_full()
	await v_up()
	await v_to_pan()


func t_w2_up() -> void:
	await to_cab(T_X)
	await wait_until(func() -> bool: return crane.stands() and crane.y > 0.0 and not w2.wood, 3000)
	log_state("at T")
	await press()
	await walk_to(H_X)
	await wait_until(func() -> bool: return crane.stands() and is_zero_approx(crane.y), 2000)
	log_state("W2 at UP")


func store_w2_away() -> void:
	await t_w2_up()
	await press()
	await walk_to(D2_X)
	await wait_until(func() -> bool: return w2.segment == "hall_dead_end" and not w2.is_rolling(), 1000)
	log_state("W2 in dead end")
	await walk_to(T_X)
	await press()
	log_state("hook down")


func burn_b() -> void:
	await walk_to(B_X - 70.0)
	await wait_until(func() -> bool: return barrier.burn.phase == WoodBurn.Phase.BURNING, 120)
	log_state("B burning")


func pull_u_when_full() -> void:
	await walk_to(U_X)
	await wait_until(func() -> bool: return plant.c >= 3 * PlantRules.DIVISION and crane.stands(), 6000)
	log_state("C full")
	await press()


func v_up() -> void:
	await to_cab(T_X)
	await wait_until(func() -> bool: return v.stands_at_end("boiler") and crane.stands(), 2000)
	log_state("V on DOWN")
	await press()
	await walk_to(H_X)
	await wait_until(func() -> bool: return crane.stands() and is_zero_approx(crane.y), 2000)
	log_state("V at UP")


func v_to_pan() -> void:
	await press()
	await walk_to(D2_X)
	await wait_until(func() -> bool: return v.segment == "hall_to_pan" and v.distance > 0.0 and not v.is_rolling(), 1000)
	log_state("V on pan")


## The solution up to her standing on D3 with the cage gone up.
func to_d3_with_v_on_pan() -> void:
	await step_torch()
	await step_v_in_prologue()
	await step_up_on_w2()
	await step_store()
	await walk_to(D3_X)
	await wait_until(func() -> bool: return pan.cage_up(), 600)
	log_state("D3: cage up")


## 5. On D3 the pan goes down with V, the cage up — empty. Off D3 to the
## right (between D3 and the shaft), under Shift back until the pan is up, onto
## V on the pan; let go: the partner on D3 takes her down.
func step_pan_down() -> void:
	await walk_to(D3_X)
	await wait_until(func() -> bool: return pan.cage_up(), 600)
	log_state("D3: cage up")
	await walk_to(OFF_D3_X)
	await hold_until(["rewind"], func() -> bool: return is_zero_approx(pan.pos), 1200)
	log_state("pan up again")
	await jump_to(v.position.x, ["rewind"])
	log_state("on V")
	await wait_until(func() -> bool: return pan.cage_up(), 900)
	await idle(10)
	log_state("pan down")


## 6. Down below: S to the door.
func step_s() -> void:
	await walk_to(S_X)
	await press()
	log_state("S")


## 7. Under Shift back until the pan is up and the cage down, into the cage; let
## go: the partner on D3 sends the cage up, the partner at S opens the door.
func step_final() -> void:
	await step_final_until_cage_up()
	await wait_until(func() -> bool: return plant.door_fraction() >= 1.0, 900)
	log_state("door open")
	await walk_to(EXIT_X, [], 400)
	await idle(30)


func step_final_until_cage_up() -> void:
	await hold_until(["rewind"], func() -> bool: return is_zero_approx(pan.pos), 1500)
	await walk_to(CAGE_X, ["rewind"])
	log_state("in cage")
	await wait_until(func() -> bool: return pan.cage_up(), 900)
	log_state("cage up")


# --- driving ------------------------------------------------------------------

func tau() -> float:
	return float(room_time.world.timeline.world_tick()) / Content.world_ticks_per_second(Content.time())


## One tick with these keys held.
func tick(keys: Array) -> void:
	for k: String in ["move_left", "move_right", "jump", "interact", "rewind"]:
		if k in keys:
			Input.action_press(k)
		else:
			Input.action_release(k)
	_keys.append(",".join(keys))
	_tick += 1
	await physics_frame


func idle(count: int) -> void:
	await idle_keys([], count)


func idle_keys(keys: Array, count: int) -> void:
	for i in count:
		await tick(keys)


func press(extra: Array = []) -> void:
	await idle_keys(extra + ["interact"], 2)
	await idle_keys(extra, 2)


## Into the cab by UP: from the cradle she jumps up to x on its floor; in
## it she walks.
func to_cab(x: float, extra: Array = []) -> void:
	if player.position.y > CAB_FLOOR_Y + 8.0:
		await walk_to(CAB_STEP_X, extra)
		await jump_to(x, extra)
	else:
		await walk_to(x, extra)


## Walks to x (within 6 px), holding `extra` too.
func walk_to(x: float, extra: Array = [], limit := 2000) -> void:
	for i in limit:
		var dx := x - player.position.x
		if absf(dx) < 6.0:
			break
		await tick(extra + (["move_right"] if dx > 0.0 else ["move_left"]))
	await tick(extra)


## Jumps toward x and steers onto it in the air; lands and stands.
func jump_to(x: float, extra: Array = []) -> void:
	var dir := "move_right" if x > player.position.x else "move_left"
	await idle_keys(extra + ["jump", dir], 6)
	for i in 120:
		var dx := x - player.position.x
		var k := extra.duplicate()
		if absf(dx) >= 6.0:
			k.append("move_right" if dx > 0.0 else "move_left")
		await tick(k)
		if i > 4 and player.is_on_floor() and absf(dx) < 6.0:
			break
	await idle_keys(extra, 4)


## Holds `keys` until `done` is true; walks toward `x` meanwhile when given.
func hold_until(keys: Array, done: Callable, limit: int, x := NAN) -> void:
	for i in limit:
		if done.call():
			return
		var k := keys.duplicate()
		if not is_nan(x) and absf(x - player.position.x) >= 6.0:
			k.append("move_right" if x > player.position.x else "move_left")
		await tick(k)
	_fail("hold_until: limit %d" % limit)


func wait_until(done: Callable, limit: int) -> void:
	await hold_until([], done, limit)


func _fail(why: String) -> void:
	if _failed == "":
		_failed = "tick %d: %s" % [_tick, why]
	print("FAIL ", _failed)


func log_state(label: String) -> void:
	print("[%5d] %-12s τ %5.2f her %s floor=%s torch held=%s lit=%s | C %.2f fire=%s pipe=%s | crane y %.0f cart '%s' | V %s %.0f heavy=%s lift '%s' | W2 %s %.0f lift '%s' | pan %.0f | W2 at %s" % [
		_tick, label, tau(), player.position.round(), player.is_on_floor(), torch.held, torch.lit,
		float(plant.c) / PlantRules.DIVISION, plant.fire, plant.pipe, crane.y, crane.cart,
		v.segment, v.distance, v.is_heavy(), v.lift, w2.segment, w2.distance, w2.lift, pan.pos, w2.position.round()])


func _write(done: bool) -> void:
	var segments: Array = []
	for k in _keys:
		var actions: Array = [] if k == "" else Array(k.split(","))
		if not segments.is_empty() and segments[-1]["actions"] == actions:
			segments[-1]["ticks"] += 1
		else:
			segments.append({"actions": actions, "ticks": 1})
	var name := LEVEL if _plan == "solution" else "%s_%s" % [LEVEL, _plan]
	var lines: Array[String] = []
	for s: Dictionary in segments:
		lines.append("\t\t{ \"actions\": %s, \"ticks\": %d }" % [JSON.stringify(s["actions"]).replace(",", ", "), s["ticks"]])
	var text := "{\n\t\"level\": \"%s\",\n\t\"expect\": \"%s\",\n\t\"segments\": [\n%s\n\t]\n}\n" % [LEVEL, "exit" if _plan == "solution" else "no_exit", ",\n".join(lines)]
	var f := FileAccess.open("%s/%s.json" % [OUT_DIR, name], FileAccess.WRITE)
	f.store_string(text)
	print("wrote %s.json (%d segments, exit=%s)" % [name, segments.size(), done])
