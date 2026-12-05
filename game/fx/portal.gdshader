shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Swirling disc for the return portal. Drawn additively on a quad.

uniform vec4 color_a : source_color = vec4(0.5, 0.3, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.35, 0.95, 1.0, 1.0);
uniform float intensity = 1.4;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = sin(a * 4.0 + r * 9.0 - TIME * 3.5) * 0.5 + 0.5;
	float sparks = pow(sin(a * 11.0 - r * 16.0 + TIME * 5.0) * 0.5 + 0.5, 6.0);
	float mask = 1.0 - smoothstep(0.82, 1.0, r);
	vec3 col = mix(color_a.rgb, color_b.rgb, swirl) * (0.35 + 0.9 * (1.0 - r)) + color_b.rgb * sparks * 0.5;
	ALBEDO = col * mask * intensity;
}
