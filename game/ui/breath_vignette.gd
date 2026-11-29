class_name BreathVignette
extends CanvasLayer
## Darkness closes in from the screen edges while the player runs out of air
## under water: the clear circle around her shrinks as the hidden breath
## gauge fills, and just before drowning the screen is almost black. The
## circle is centred on her, wherever the camera puts her on the screen, and
## it shows at once when the water closes over her head: it starts at
## `breath_vignette_onset`, not at nothing (D231, Boris's playtest of level 02:
## «the water is over her head and she does not start to choke»). In fire
## the same closing-in comes in a deep ember colour (`fire_vignette_color`) as
## the heat grows (task 2.7). A child of the player; it reads the parent's
## `breath_fraction()` and `heat_fraction()` every frame.
## Presentation only.

const SHADER := """
shader_type canvas_item;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float max_alpha : hint_range(0.0, 1.0) = 0.97;
uniform float start_radius = 0.9;
uniform float softness = 0.35;
uniform vec2 aspect = vec2(1.777, 1.0);
uniform vec3 tint = vec3(0.0);
// Where she is on the screen, 0..1 both ways.
uniform vec2 centre = vec2(0.5);

void fragment() {
	// Distance from her, 1.0 at a corner's distance from the middle whatever
	// the screen shape.
	vec2 p = (UV - centre) * aspect;
	float d = length(p) / length(aspect * 0.5);
	// The clear radius shrinks from start_radius to below zero: at the end
	// even the centre is dark.
	float clear = mix(start_radius, -softness, amount);
	float dark = smoothstep(clear, clear + softness, d);
	// The darkness itself also deepens: faint at first, nearly black at the end.
	COLOR = vec4(tint, dark * max_alpha * pow(amount, 0.6));
}
"""

var max_alpha := 0.97
var start_radius := 0.9
## How dark it is the moment the water closes over her head, 0..1 of the way
## to drowned (`breath_vignette_onset`).
var onset := 0.45
## The colour of the edges while the heat, not the lack of air, is the danger.
var fire_color := Color("#5c1800")
## The width of the soft edge between clear and dark, as in the shader.
const SOFTNESS := 0.35

var _rect: ColorRect
var _material: ShaderMaterial


func _ready() -> void:
	layer = 5
	var data := Content.player()
	max_alpha = clampf(float(data.get("breath_vignette_alpha", 0.97)), 0.0, 1.0)
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("max_alpha", max_alpha)
	start_radius = float(data.get("breath_vignette_radius", 0.9))
	onset = clampf(float(data.get("breath_vignette_onset", 0.45)), 0.0, 1.0)
	fire_color = Color.from_string(str(data.get("fire_vignette_color", "#5c1800")), fire_color)
	_material.set_shader_parameter("start_radius", start_radius)
	_material.set_shader_parameter("softness", SOFTNESS)
	_rect = ColorRect.new()
	_rect.material = _material
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_update()


func _process(_delta: float) -> void:
	_update()


## How close the player is to the end: the larger of the air gone (0 with full
## lungs, 1 out of air) and the heat taken in fire (0 cool, 1 burned).
func amount() -> float:
	return maxf(_air_gone(), _heat())


## True while the heat is the larger danger: the edges take the ember colour.
func is_fire() -> bool:
	return _heat() > _air_gone()


## The air gone, 0..1; while her head is under water it starts at `onset`, so
## the dark shows the moment she goes under and deepens to the end.
func _air_gone() -> float:
	var parent := get_parent()
	var fraction := 1.0
	if parent != null and parent.has_method("breath_fraction"):
		fraction = float(parent.call("breath_fraction"))
	var gone := 1.0 - clampf(fraction, 0.0, 1.0)
	if parent != null and parent.has_method("is_head_under_water") and bool(parent.call("is_head_under_water")):
		return lerpf(onset, 1.0, gone)
	return gone


## Where she is on the screen, 0..1 both ways: the middle of her body; the
## middle of the screen without her.
func centre() -> Vector2:
	var parent := get_parent() as Node2D
	var size := _rect.get_viewport_rect().size if _rect != null else Vector2.ZERO
	if parent == null or not parent.is_inside_tree() or size.x <= 0.0 or size.y <= 0.0:
		return Vector2(0.5, 0.5)
	var middle := parent.global_position + Vector2(0.0, -_half_height(parent))
	var on_screen := parent.get_canvas_transform() * middle
	return Vector2(clampf(on_screen.x / size.x, 0.0, 1.0), clampf(on_screen.y / size.y, 0.0, 1.0))


## Half her height in room pixels: her feet are at her origin.
func _half_height(parent: Node2D) -> float:
	var shape := parent.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null and shape.shape is RectangleShape2D:
		return (shape.shape as RectangleShape2D).size.y / 2.0
	return 46.0


func _heat() -> float:
	var parent := get_parent()
	if parent != null and parent.has_method("heat_fraction"):
		return clampf(float(parent.call("heat_fraction")), 0.0, 1.0)
	return 0.0


## The darkness at the screen edges: 0 with full lungs, `max_alpha` out of air.
func strength() -> float:
	return max_alpha * amount()


## The radius of the clear middle, as a share of the distance to a corner:
## `breath_vignette_radius` with full lungs, below 0 (all dark) out of air.
func clear_radius() -> float:
	return start_radius * (1.0 - amount()) - SOFTNESS * amount()


func _update() -> void:
	var a := amount()
	_material.set_shader_parameter("amount", a)
	var c := fire_color if is_fire() else Color.BLACK
	_material.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	var size := _rect.get_viewport_rect().size
	if size.y > 0.0:
		_material.set_shader_parameter("aspect", Vector2(size.x / size.y, 1.0))
	_material.set_shader_parameter("centre", centre())
	_rect.visible = a > 0.001
