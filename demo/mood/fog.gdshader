shader_type canvas_item;
// Drifting low fog, sampled on a 2px grid so it stays pixel-art.
// Thicker off the roof edge (the street far below), thinner over the roof.

uniform sampler2D noise_a : repeat_enable, filter_linear;
uniform sampler2D noise_b : repeat_enable, filter_linear;
uniform vec4 fog_color : source_color = vec4(0.7, 0.72, 0.7, 1.0);
uniform float density = 0.2;
uniform vec4 roof_rect = vec4(24.0, 40.0, 616.0, 344.0);   // in screen pixels
uniform vec2 screen_px = vec2(640.0, 360.0);
uniform float time_s = 0.0;

void fragment() {
	vec2 p = floor(UV * screen_px / 2.0) * 2.0;
	vec2 uv = p / screen_px;
	float a = texture(noise_a, uv * vec2(1.2, 0.8) + vec2(time_s * 0.012, time_s * 0.003)).r;
	float b = texture(noise_b, uv * vec2(2.3, 1.6) + vec2(time_s * 0.025, -time_s * 0.006)).r;
	float n = smoothstep(0.35, 0.85, a * 0.65 + b * 0.45);
	float on_roof = step(roof_rect.x, p.x) * step(p.x, roof_rect.z) * step(roof_rect.y, p.y) * step(p.y, roof_rect.w);
	float k = mix(1.0, 0.45, on_roof);
	float alpha = clamp(n * density * k + 0.03 * density * 4.0, 0.0, 0.5);
	alpha = floor(alpha * 25.0) / 25.0;   // banded like the mockup
	COLOR = vec4(fog_color.rgb, alpha);
}
