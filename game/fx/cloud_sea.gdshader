shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

// Toon cloud layer far below the islands. Fades into the horizon color with
// distance itself (fog is off) so it blends with the sky.

uniform vec4 shade : source_color = vec4(0.74, 0.68, 0.88, 1.0);
uniform vec4 lit : source_color = vec4(0.99, 0.92, 0.9, 1.0);
uniform vec4 far_color : source_color = vec4(0.97, 0.8, 0.7, 1.0);
uniform float scale = 0.01;
uniform float drift = 0.006;
uniform float fade_start = 120.0;
uniform float fade_end = 1100.0;

varying vec3 world_pos;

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
		p = p * 2.07 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * scale + vec2(TIME * drift, TIME * drift * 0.6);
	float n = fbm(p);
	float detail = fbm(p * 3.0 + 4.0);
	float tone = smoothstep(0.5, 0.52, n + detail * 0.12);
	float rim = smoothstep(0.43, 0.45, n + detail * 0.12) - tone;
	vec3 col = mix(shade.rgb, lit.rgb, tone);
	col = mix(col, lit.rgb * 0.92 + shade.rgb * 0.08, rim * 0.5);
	float dist = length(world_pos.xz - CAMERA_POSITION_WORLD.xz);
	col = mix(col, far_color.rgb, smoothstep(fade_start, fade_end, dist));
	ALBEDO = col;
}
