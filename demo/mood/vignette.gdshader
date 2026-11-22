shader_type canvas_item;
// Screen-edge darkening, stronger at night.

uniform float strength = 0.2;

void fragment() {
	vec2 v = (UV - 0.5) * 2.0;
	float d = dot(v, v);
	float a = clamp(strength * d - 0.04, 0.0, 0.7);
	a = floor(a * 24.0) / 24.0;
	COLOR = vec4(0.02, 0.02, 0.04, a);
}
