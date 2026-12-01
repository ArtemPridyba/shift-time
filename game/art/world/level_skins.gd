class_name LevelSkins
extends Node2D
## A kit picture laid over an object's code-drawn body (1.12, level 05): the
## level's `world.skins` in levels.json lists {node, child?, picture, rect,
## repeat?}; the picture is drawn in `rect` (px, in the node's own space, so it
## moves with the node) and covers the placeholder the object draws itself.
## Only presentation: it keeps no state and changes nothing in the room.

var _picture: Texture2D
var _rect := Rect2()
var _repeat := 1


## Adds one skin per entry of `entries` to the nodes of `room`.
static func apply(room: Node, entries: Array) -> void:
	for entry: Variant in entries:
		if not entry is Dictionary:
			continue
		var target := room.get_node_or_null(str(entry.get("node", "")))
		if target != null and entry.has("child"):
			var i := int(entry["child"])
			target = target.get_child(i) if i < target.get_child_count() else null
		var picture := KitTextures.piece(str(entry.get("picture", "")))
		if target == null or picture == null:
			push_error("skin: no node or picture for %s" % entry)
			continue
		var skin := LevelSkins.new()
		skin.name = "Skin"
		skin._picture = picture
		var r: Array = entry.get("rect", [0, 0, 0, 0])
		skin._rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		skin._repeat = maxi(1, int(entry.get("repeat", 1)))
		if entry.has("z_index"):
			skin.z_index = int(entry["z_index"])
		target.add_child(skin)


func _draw() -> void:
	var w := _rect.size.x / float(_repeat)
	for i in _repeat:
		draw_texture_rect(_picture, Rect2(_rect.position + Vector2(w * i, 0.0), Vector2(w, _rect.size.y)), false)
