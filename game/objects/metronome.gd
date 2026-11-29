class_name Metronome
extends Door
## The unseen metronome of level 04 (D219, D234): a door on its own loop, hidden
## in the roof, with no picture, no sound and no collision. It keeps the room's
## history moving: a still stretch of history is one frame and Shift would skip
## it at once, back past her steps on the plates. Locked until the launch of
## the cart starts it by the same pull, so before the launch the world stands
## and the standing heroine keeps the start of the history. What the player
## sees of time instead is the factory clock on the wall (`WallClock`), whose
## hands run back under Shift.


func _ready() -> void:
	super._ready()
	visible = false
	collision_layer = 0
	collision_mask = 0


func _draw() -> void:
	pass
