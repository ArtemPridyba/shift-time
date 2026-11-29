class_name FallGuard
extends RefCounted
## Death from a fall (level 10 «Partner», D233): a flight that ends more than
## `limit_px` below its top kills her and the room starts again, so that no
## chance way down from a height is left in a tall level. The top is the
## highest point of the flight, so a jump counts from where it peaked. Water
## breaks a fall: she lands softly in it. A level turns the rule on with
## `fatal_fall_cells` of its entry in `data/levels.json`; without it falls
## never kill. Pure rules, no nodes: the player feeds it her feet each tick.

## The longest fall she lives through, px; 0 or less: falls never kill.
var limit_px := 0.0

var _top := 0.0
var _flying := false


func _init(limit := 0.0) -> void:
	limit_px = limit


## One tick: the y of her feet (down is +) and whether something holds her
## (a floor, a body she stands on, water, a cart). Returns true on the tick
## she lands from a fall longer than the limit.
func step(feet_y: float, held: bool) -> bool:
	if not held:
		_top = minf(_top, feet_y) if _flying else feet_y
		_flying = true
		return false
	var fatal := _flying and limit_px > 0.0 and feet_y - _top > limit_px
	_flying = false
	return fatal


## How far below the top of the flight she is now; 0 while held.
func drop(feet_y: float) -> float:
	return maxf(feet_y - _top, 0.0) if _flying else 0.0


func reset() -> void:
	_flying = false
