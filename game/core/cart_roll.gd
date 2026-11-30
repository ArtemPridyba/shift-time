class_name CartRoll
extends RefCounted
## The rules of the recorded carts of level 10 «Partner» v3 (card
## docs/levels/05_new.md, D244; session 3 of С8). Unlike the minecart of level
## 04 (`CartRide`, out of time) these carts are recorded like a crate: the
## rules run only at the head, and under Shift the frames take them back.
##
## A cart is a point on the rails of a `RailTrack`: its middle `d` pixels
## along a segment. Every segment is laid downhill from its start, so a cart
## only ever rolls forward: on a slope it speeds up by `accel` a tick up to
## `max`, on the flat it slows by `friction`. It stops dead at the nearest
## limit ahead (a closed stop, a whole barrier, another cart: the caller works
## them out as limits for the cart's middle) and at the end of its segment,
## the buffer. A braked cart never moves.
##
## A fork is where two segments start at one point (the cradle UP, tilted by
## switch H): a cart standing at the very start of either takes the segment
## the switch picks.
##
## State: { "seg": String, "d": float px, "v": float px a world tick,
##          "braked": bool }. The speed is kept a tick, not a second, so a
## stop never jumps more than `max_state_step`.

## A segment is downhill where it drops more than this per pixel along it.
const SLOPE_EPS := 0.001
## A limit this close behind the middle still holds the cart (it stands at it).
const HOLD_EPS := 0.5


## The cart's next state at the head. `limit` is the farthest its middle may
## go along its segment this tick (INF for none).
static func step(track: RailTrack, state: Dictionary, accel: float, max_speed: float, friction: float, limit: float) -> Dictionary:
	var out := state.duplicate()
	if bool(state.get("braked", false)) or track == null or not track.has(str(state.get("seg", ""))):
		out["v"] = 0.0
		return out
	var seg := str(state["seg"])
	var d := float(state["d"])
	var v := float(state["v"])
	if track.direction_at(seg, d).y > SLOPE_EPS:
		v = minf(v + accel, max_speed)
	else:
		v = maxf(v - friction, 0.0)
	var stop_at := minf(track.length(seg), limit)
	var next := d + v
	if next >= stop_at:
		next = maxf(d, stop_at)
		v = 0.0
	out["d"] = next
	out["v"] = v
	return out


## The nearest of `limits` (middle positions along the cart's segment) that
## is ahead of `d` or holds it; INF if none.
static func nearest_limit(d: float, limits: Array) -> float:
	var best := INF
	for one: Variant in limits:
		var at := float(one)
		if at >= d - HOLD_EPS and at < best:
			best = at
	return best


## The segment a cart standing at the start of a fork takes: `side` while the
## switch is thrown, else `main`; any other place keeps its segment.
static func at_fork(state: Dictionary, main: String, side: String, thrown: bool) -> Dictionary:
	var seg := str(state.get("seg", ""))
	if float(state.get("d", 0.0)) > HOLD_EPS or not seg in [main, side]:
		return state
	var out := state.duplicate()
	out["seg"] = side if thrown else main
	return out


## A cart rolling at `v` px a world tick: whether it is moving (for the look).
static func is_rolling(state: Dictionary) -> bool:
	return float(state.get("v", 0.0)) > 0.0
