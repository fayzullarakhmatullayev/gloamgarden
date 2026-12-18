shader_type canvas_item;
render_mode unshaded;

// M0 title-screen backdrop: a dusk gradient with garden silhouettes and drifting fireflies.
// Final art will replace this, but it keeps the project's mood visible from the first boot.

uniform vec4 sky_top : source_color = vec4(0.035, 0.047, 0.11, 1.0);
uniform vec4 sky_horizon : source_color = vec4(0.22, 0.16, 0.33, 1.0);
uniform vec4 horizon_glow : source_color = vec4(0.93, 0.55, 0.30, 1.0);
uniform vec4 mote_color : source_color = vec4(0.56, 0.94, 0.78, 1.0);
uniform float drift_speed = 0.008;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = UV;

	float horizon = smoothstep(0.05, 0.82, uv.y);
	vec3 col = mix(sky_top.rgb, sky_horizon.rgb, horizon);

	// Warm sunset band hugging the horizon.
	float band_x = (uv.y - 0.80) * 4.2;
	float band = exp(-band_x * band_x);
	col = mix(col, horizon_glow.rgb, band * 0.42);

	// Layered garden silhouettes.
	float ridge_a = 0.86 + 0.035 * sin(uv.x * 7.0 + 0.8) + 0.015 * sin(uv.x * 19.0);
	float ridge_b = 0.90 + 0.025 * sin(uv.x * 11.0 + 2.1);
	if (uv.y > ridge_a) {
		col = mix(col, vec3(0.035, 0.045, 0.085), 0.78);
	}
	if (uv.y > ridge_b) {
		col = vec3(0.02, 0.026, 0.055);
	}

	// Lantern light pooling in the lower-left garden.
	vec2 g = vec2((uv.x - 0.30) * 1.6, uv.y - 0.97);
	float glow = exp(-dot(g, g) * 16.0);
	col += vec3(1.0, 0.66, 0.32) * glow * 0.55;

	// Drifting fireflies / lumen motes.
	for (int i = 0; i < 28; i++) {
		float fi = float(i);
		float dir = 0.35 + hash11(fi + 3.0) * 0.9;
		float px = fract(hash11(fi * 1.37 + 2.0) + TIME * drift_speed * dir);
		float py = mix(0.28, 0.93, hash11(fi * 2.11 + 7.0)) + 0.025 * sin(TIME * (0.3 + hash11(fi) * 0.5) + fi * 2.3);
		vec2 p = vec2(px * 1.7778, py);
		float dd = distance(vec2(uv.x * 1.7778, uv.y), p);
		float r = 0.006 + 0.010 * hash11(fi * 5.3);
		float twinkle = 0.55 + 0.45 * sin(TIME * (0.8 + hash11(fi * 7.7) * 1.8) + fi * 1.7);
		float halo = exp(-dd * dd / (r * r * 3.5));
		float core = 1.0 - smoothstep(0.0, r, dd);
		col += mote_color.rgb * (core * 0.9 + halo * 0.22) * twinkle;
	}

	// Soft vignette.
	float vig = 1.0 - smoothstep(0.35, 0.95, distance(uv, vec2(0.5, 0.52)) * 0.95);
	col *= mix(0.58, 1.0, vig);

	// Fine animated grain.
	float grain = fract(sin(dot(uv * vec2(1280.0, 720.0) + TIME * 60.0, vec2(12.9898, 78.233))) * 43758.5453);
	col += (grain - 0.5) * 0.018;

	COLOR = vec4(col, 1.0);
}
