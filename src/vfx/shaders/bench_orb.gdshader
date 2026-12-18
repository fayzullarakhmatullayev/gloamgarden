shader_type canvas_item;
render_mode unshaded, blend_add;

// Additive glowing orb used by the M0 rendering benchmark to exercise HDR bloom.

uniform vec3 tint : source_color = vec3(0.45, 0.95, 0.75);
uniform float intensity = 1.8;
uniform float phase = 0.0;

void fragment() {
	vec2 c = UV - vec2(0.5);
	float d = length(c) * 2.0;
	float core = 1.0 - smoothstep(0.0, 0.55, d);
	float halo = 1.0 - smoothstep(0.1, 1.0, d);
	float twinkle = 0.65 + 0.35 * sin(TIME * 2.2 + phase + UV.x * 9.0);
	float alpha = clamp(core * core + halo * halo * 0.28, 0.0, 1.0) * twinkle;
	COLOR = vec4(tint * intensity, alpha);
}
