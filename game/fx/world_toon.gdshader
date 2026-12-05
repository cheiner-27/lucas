shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// Cel-shaded greybox material for level geometry.
// - Toon diffuse: hard light/shadow terminator (softness = toon_softness).
// - World-space grid so you can read speed and distance while moving.
// - Ink lines along every face border (CSG boxes give each face 0..1 UVs).
// - Optional glowing rune band that marks walls meant for wall running.

uniform vec4 albedo : source_color = vec4(0.82, 0.76, 0.66, 1.0);
uniform vec4 top_albedo : source_color = vec4(0.86, 0.8, 0.7, 1.0);
uniform float top_blend : hint_range(0.0, 1.0) = 0.0;
uniform float toon_softness : hint_range(0.01, 1.0) = 0.05;

uniform vec4 grid_color : source_color = vec4(0.1, 0.08, 0.16, 1.0);
uniform float grid_minor = 1.0;
uniform float grid_major = 4.0;
uniform float grid_minor_strength : hint_range(0.0, 1.0) = 0.07;
uniform float grid_major_strength : hint_range(0.0, 1.0) = 0.16;

uniform vec4 ink_color : source_color = vec4(0.12, 0.1, 0.2, 1.0);
uniform float ink_width : hint_range(0.0, 6.0) = 1.4;

uniform vec4 rune_color : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float rune_strength : hint_range(0.0, 8.0) = 0.0;
uniform float rune_spacing = 2.5;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Anti-aliased grid lines, width in pixels; fades out where cells get tiny.
float grid_lines(vec2 p, float size, float width_px) {
	vec2 q = p / size;
	vec2 fw = max(fwidth(q), vec2(1e-5));
	vec2 dist = abs(fract(q - 0.5) - 0.5) / fw;
	float line = 1.0 - clamp(min(dist.x, dist.y) - width_px * 0.5 + 0.5, 0.0, 1.0);
	float fade = 1.0 - smoothstep(0.12, 0.35, max(fw.x, fw.y));
	return line * fade;
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 plane;
	if (n.y >= n.x && n.y >= n.z) {
		plane = world_pos.xz;
	} else if (n.x >= n.z) {
		plane = world_pos.zy;
	} else {
		plane = world_pos.xy;
	}

	vec3 base = mix(albedo.rgb, top_albedo.rgb, top_blend * smoothstep(0.6, 0.9, world_normal.y));
	float minor = grid_lines(plane, grid_minor, 1.0) * grid_minor_strength;
	float major = grid_lines(plane, grid_major, 1.6) * grid_major_strength;
	base = mix(base, grid_color.rgb, max(minor, major));

	vec2 uv_fw = max(fwidth(UV), vec2(1e-5));
	vec2 edge_px = min(UV, 1.0 - UV) / uv_fw;
	float ink = 1.0 - clamp(min(edge_px.x, edge_px.y) - ink_width + 0.5, 0.0, 1.0);
	base = mix(base, ink_color.rgb, ink);

	ALBEDO = base;
	ROUGHNESS = toon_softness;

	if (rune_strength > 0.0) {
		// Dashed glowing bands repeat up the whole face: "this wall is runnable".
		float d = abs(fract(world_pos.y / rune_spacing) - 0.5) * rune_spacing;
		float band = 1.0 - smoothstep(0.05, 0.09, d);
		float vertical = 1.0 - step(0.5, n.y);
		float dash = step(0.35, fract(plane.x * 0.4));
		EMISSION = rune_color.rgb * rune_strength * band * vertical * dash * (1.0 - ink);
	}
}
