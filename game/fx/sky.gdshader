shader_type sky;

// Stylized golden-hour sky: banded gradient, toon clouds, hard-edged sun.
// Static on purpose (no TIME), so the sky is only rendered once.

uniform vec4 zenith : source_color = vec4(0.24, 0.42, 0.78, 1.0);
uniform vec4 horizon : source_color = vec4(0.99, 0.78, 0.6, 1.0);
uniform vec4 below : source_color = vec4(0.42, 0.38, 0.55, 1.0);
uniform vec4 sun_tint : source_color = vec4(1.0, 0.93, 0.76, 1.0);
uniform float sun_size = 0.045;
uniform vec4 cloud_lit : source_color = vec4(1.0, 0.96, 0.92, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.82, 0.76, 0.9, 1.0);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon.rgb, zenith.rgb, smoothstep(0.0, 0.5, h));
	col = mix(col, below.rgb, smoothstep(0.0, -0.12, h));

	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.18) * 1.3;
		float c = fbm(uv);
		float threshold = mix(0.7, 0.45, cloud_cover);
		float mask = smoothstep(threshold, threshold + 0.02, c) * smoothstep(0.0, 0.1, h);
		float lit = smoothstep(threshold + 0.06, threshold + 0.08, fbm(uv + vec2(0.06, 0.04)));
		col = mix(col, mix(cloud_shade.rgb, cloud_lit.rgb, lit), mask);
	}

	if (LIGHT0_ENABLED) {
		float sd = distance(d, LIGHT0_DIRECTION);
		col += sun_tint.rgb * 0.35 * exp(-sd * 5.0);
		col = mix(col, sun_tint.rgb * 2.5, 1.0 - smoothstep(sun_size, sun_size + 0.004, sd));
	}
	COLOR = col;
}
