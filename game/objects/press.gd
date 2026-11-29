class_name Press
extends Door
## The drop press under the roof of level 04 (D219): a door on its own loop
## dressed as a machine of the hall, so its pounding reads as the shop at work,
## not as a door hanging in the air. The ram (this body) rises into a riveted
## housing fixed under the roof and falls onto an anvil held by two guide
## rods; a flywheel on the housing turns by the recorded `open`, so under Shift
## it turns back with the ram. Out of reach: the anvil hangs above the
## heroine's jump. Only the look differs from Door; numbers:
## `kit_objects.press` of `data/look.json`.


func _draw() -> void:
	var look := ObjectLook.of("press")
	var mech := ObjectLook.mech()
	var iron := Color(str(mech.get("iron", "#4c4c53")))
	var light := Color(str(mech.get("iron_light", "#6c6c72")))
	var shadow := Color(str(mech.get("iron_shadow", "#35353a")))
	var dark := Color(str(mech.get("iron_dark", "#2a2a30")))
	var outline := Color(str(mech.get("outline", "#1c1c20")))
	var rust := Color(str(mech.get("rust", "#7a3a22")))
	var size := _size()
	# What stays still is drawn shifted back by the travel of the ram.
	var still := Vector2(0.0, mech_travel())
	var top := -size.y / 2.0
	var bottom := size.y / 2.0

	var housing_h := ObjectLook.number(look, "housing_px", 36.0)
	var housing_w := ObjectLook.number(look, "housing_width_px", 120.0)
	var guide_x := ObjectLook.number(look, "guide_x_px", 40.0)
	var guide_w := ObjectLook.number(look, "guide_px", 6.0)
	var anvil := Rect2(still + Vector2(-ObjectLook.number(look, "anvil_width_px", 96.0) / 2.0, bottom + 2.0),
			Vector2(ObjectLook.number(look, "anvil_width_px", 96.0), ObjectLook.number(look, "anvil_px", 16.0)))
	var box := Rect2(still + Vector2(-housing_w / 2.0, top), Vector2(housing_w, housing_h))

	# Guide rods from the housing down to the anvil, behind the ram.
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(Vector2(side * guide_x - guide_w / 2.0, box.end.y), Vector2(guide_w, anvil.position.y - box.end.y)), shadow)
	# The ram: a rod into the housing and a heavy head at its foot.
	var head_h := ObjectLook.number(look, "head_px", 30.0)
	var head_w := ObjectLook.number(look, "head_width_px", 60.0)
	var rod_w := ObjectLook.number(look, "rod_px", 16.0)
	var head := Rect2(Vector2(-head_w / 2.0, bottom - head_h), Vector2(head_w, head_h))
	var rod_top := box.position.y   # never over the roof above the housing
	draw_rect(Rect2(Vector2(-rod_w / 2.0, rod_top), Vector2(rod_w, maxf(head.position.y - rod_top, 0.0))), iron)
	draw_rect(Rect2(Vector2(-rod_w / 2.0, rod_top), Vector2(3.0, maxf(head.position.y - rod_top, 0.0))), light)
	draw_rect(head.grow(2.0), outline)
	draw_rect(head, iron)
	draw_rect(Rect2(head.position, Vector2(head.size.x, 4.0)), light)
	draw_rect(Rect2(Vector2(head.position.x, head.end.y - 6.0), Vector2(head.size.x, 6.0)), dark)
	draw_rect(Rect2(head.position + Vector2(6.0, 8.0), Vector2(head.size.x * 0.3, 6.0)), rust)
	# The anvil it strikes.
	draw_rect(anvil.grow(2.0), outline)
	draw_rect(anvil, shadow)
	draw_rect(Rect2(anvil.position, Vector2(anvil.size.x, 4.0)), light)
	# The housing under the roof hides the top of the rod.
	draw_rect(box, dark)
	ObjectLook.draw_riveted_frame(self, box, ObjectLook.number(look, "frame_px", 6.0), shadow, light,
			ObjectLook.number(look, "rivet_px", 2.5), ObjectLook.number(look, "rivet_step_px", 14.0))
	draw_rect(Rect2(box.position, Vector2(box.size.x, 4.0)), shadow)
	# The flywheel on the housing's side turns with the ram.
	var wheel_r := ObjectLook.number(look, "wheel_px", 30.0) / 2.0
	var hub := Vector2(box.end.x + wheel_r - 6.0, box.get_center().y)
	var angle := TAU * ObjectLook.number(look, "wheel_turns", 1.0) * mech_fraction()
	draw_circle(hub, wheel_r + 2.0, outline)
	draw_circle(hub, wheel_r, shadow)
	draw_circle(hub, wheel_r - 5.0, dark)
	for i in 4:
		var dir := Vector2.from_angle(angle + i * PI / 2.0)
		draw_line(hub, hub + dir * (wheel_r - 3.0), light, 3.0)
	draw_circle(hub, 4.0, light)
