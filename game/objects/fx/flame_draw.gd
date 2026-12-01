class_name FlameDraw
extends RefCounted
## A live flame drawn by code (D258): the torch's, the gas burner's and a
## burning rope's. Several tongues that sway and lick up at their own pace,
## each in three layers (deep orange edge, orange body, pale core), a soft
## glow round the root, sparks that rise and fade and a thin smoke over the
## tip. Everything follows the clock `t` it is given: a torch's own live clock
## (fire is never recorded), a rope's world clock, so under Shift the rope's
## sparks and smoke sink back into it. Numbers and colours: `kit_objects.flame`
## of look.json. Only presentation: nothing here is recorded.


## A soft light of its own for a flame (D258): the room's darkness does not
## swallow the fire, and it lights the heroine and the things beside it. A
## child of `parent`, off until `shine` turns it on.
static func new_light(parent: Node) -> PointLight2D:
	var look := ObjectLook.of("flame")
	var light := PointLight2D.new()
	light.name = "FlameLight"
	light.texture = KitTextures.soft_disc()
	light.color = ObjectLook.color(look, "light", Color("#ffb060"))
	light.texture_scale = ObjectLook.number(look, "light_radius_px", 120.0) * 2.0 / float(KitTextures.DISC_SIZE)
	light.energy = 0.0
	parent.add_child(light)
	return light


## The flame's light at `at` (its parent's pixels), flickering by clock `t`;
## dark when `on` is false.
static func shine(light: PointLight2D, at: Vector2, t: float, on: bool) -> void:
	if light == null:
		return
	light.position = at
	var energy := ObjectLook.number(ObjectLook.of("flame"), "light_energy", 0.7)
	light.energy = energy * (0.85 + 0.1 * sin(t * 11.0) + 0.05 * sin(t * 23.0)) if on else 0.0
	# A light at zero energy still costs a pass over everything it reaches
	# in the web build (Compatibility): off while there is no flame (1.12).
	light.enabled = on


## A flame on `canvas` standing on `root` (canvas pixels), `height` px tall
## and `width` px wide at its widest, at clock `t` in seconds. `gas`: a blue
## root, as a burner's.
static func draw(canvas: CanvasItem, root: Vector2, height: float, width: float, t: float, gas := false) -> void:
	var look := ObjectLook.of("flame")
	var outer := ObjectLook.color(look, "outer", Color("#d8461a"))
	var middle := ObjectLook.color(look, "middle", Color("#ff9a3a"))
	var core := ObjectLook.color(look, "core", Color("#fff0b8"))
	var glow := ObjectLook.color(look, "glow", Color(1.0, 0.6, 0.25, 0.12))
	var sway := ObjectLook.number(look, "sway_hz", 1.6)
	# The glow first, under everything: soft rings fading out (the wide halo is
	# the flame's light, `new_light`).
	for k in 4:
		var f := float(k + 1) / 4.0
		canvas.draw_circle(root + Vector2(0.0, -height * 0.35), height * (0.25 + 0.35 * f), Color(glow, glow.a * 0.5))
	# Smoke over the tip, rising and spreading.
	var smoke := ObjectLook.color(look, "smoke_color", Color(0.2, 0.18, 0.17, 0.35))
	for k in int(ObjectLook.number(look, "smoke", 3.0)):
		var age := fposmod(t * 0.55 + float(k) * 0.37, 1.0)
		var at := root + Vector2(sin(t * 1.3 + float(k) * 2.1) * width * 0.4 + age * width * 0.6, -height * (1.0 + age * 1.6))
		canvas.draw_circle(at, width * (0.3 + age * 0.7), Color(smoke, smoke.a * (1.0 - age) * smoothstep(0.0, 0.15, age)))
	# The tongues: the tallest in the middle, smaller ones to the sides; all
	# their edges first, then their bodies, then their cores, so they merge.
	var tongues := int(ObjectLook.number(look, "tongues", 4.0))
	var layers := [[1.0, 1.0, 0.0, outer], [0.8, 0.72, 0.4, middle], [0.48, 0.4, 0.8, core]]
	for layer: Array in layers:
		for k in tongues:
			var side := 0.0 if k == 0 else (floorf(float(k + 1) / 2.0) * (1.0 if k % 2 == 1 else -1.0))
			var lick := 0.5 + 0.5 * sin(t * sway * TAU * (1.0 + 0.37 * float(k)) + float(k) * 1.7)
			var h := height * (1.0 - 0.22 * absf(side)) * (0.78 + 0.32 * lick)
			var base := root + Vector2(side * width * 0.28, -h * 0.05 * float(layer[2]))
			var w := width * (0.62 - 0.12 * absf(side))
			var phase := t * sway * TAU * 1.3 + float(k) * 2.3 + float(layer[2])
			_tongue(canvas, base, h * float(layer[0]), w * float(layer[1]), phase, layer[3] as Color)
	if gas:
		var blue := ObjectLook.color(look, "gas", Color("#5a8cff"))
		canvas.draw_colored_polygon(PackedVector2Array([root + Vector2(-width * 0.45, 0.0),
			root + Vector2(0.0, -height * 0.18), root + Vector2(width * 0.45, 0.0)]), blue)
	# Sparks: up and out, fading.
	for k in int(ObjectLook.number(look, "sparks", 5.0)):
		var age := fposmod(t * 0.8 + float(k) * 0.29, 1.0)
		var drift := sin(float(k) * 12.9 + t * 2.0) * width * 0.9
		var at := root + Vector2(drift * age, -height * (0.4 + 1.5 * age))
		canvas.draw_circle(at, 1.6 * (1.0 - age) + 0.6, Color(core, 1.0 - age))


## One tongue: a teardrop up from `base`, its middle line bent by a wave
## that runs up it, so the flame licks rather than wobbles as a whole.
static func _tongue(canvas: CanvasItem, base: Vector2, h: float, w: float, phase: float, colour: Color) -> void:
	const STEPS := 7
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in STEPS + 1:
		var s := float(i) / float(STEPS)
		var bend := sin(phase - s * 3.0) * w * 0.35 * s
		var half := w * 0.5 * sin(PI * (0.15 + 0.85 * s))
		var mid := base + Vector2(bend, -h * s)
		if i == STEPS:
			left.append(mid)
			break
		left.append(mid + Vector2(-half, 0.0))
		right.append(mid + Vector2(half, 0.0))
	right.reverse()
	left.append_array(right)
	canvas.draw_colored_polygon(left, colour)
