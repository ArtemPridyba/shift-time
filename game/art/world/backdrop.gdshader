shader_type canvas_item;
// The painted room (D131): the dark picture everywhere, the lit one through a
// soft cone under every lamp, as bright as the lamp is now. Both pictures are
// the same room at the same size; TEXTURE is the lit one.

#include "res://art/world/picture_light.gdshaderinc"

uniform sampler2D dark_picture : filter_linear_mipmap, repeat_disable;
// The near plane (D258): 1 on floors, walls and what stands on them, 0 in the
// hall's air; a cone lights the far plane only `far_light` as much.
uniform sampler2D near_mask : hint_default_white, filter_linear, repeat_disable;
uniform vec2 mask_size_px = vec2(1.0);
uniform float far_light = 1.0;

varying vec2 room;

void vertex() {
	room = VERTEX;
}

void fragment() {
	vec4 lit = texture(TEXTURE, UV);
	vec4 dark = texture(dark_picture, UV);
	float near = texture(near_mask, room / mask_size_px).r;
	COLOR = mix(dark, lit, picture_light(room) * mix(far_light, 1.0, near));
}
