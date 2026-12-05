shader_type canvas_item;

// Full-screen speed and blink effects. The node running this is hidden when
// both amounts are zero, so it costs nothing while you stand still.
//  - Blink: radial blur with chromatic split, tinted toward the edges.
//  - Speed: thin streaks flowing out from the center, plus a vignette.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float speed_amount : hint_range(0.0, 1.0) = 0.0;
uniform float blink_amount : hint_range(0.0, 1.0) = 0.0;
uniform float lines_enabled = 1.0;
uniform vec4 line_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform vec4 blink_tint : source_color = vec4(0.55, 0.85, 1.0, 1.0);

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 cp = vec2(c.x * aspect, c.y);
	float r = length(cp);

	vec3 col;
	float b = blink_amount * blink_amount;
	if (b > 0.002) {
		vec2 dir = c * 0.075 * b;
		vec3 acc = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			float t = float(i) / 5.0;
			acc.r += texture(screen_tex, uv - dir * t * 1.35).r;
			acc.g += texture(screen_tex, uv - dir * t).g;
			acc.b += texture(screen_tex, uv - dir * t * 0.7).b;
		}
		col = acc / 6.0;
		float edge = smoothstep(0.25, 0.75, r);
		col = mix(col, col * blink_tint.rgb * 1.2 + blink_tint.rgb * 0.12, b * 0.6 * edge);
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	if (lines_enabled > 0.5 && speed_amount > 0.01) {
		float a = atan(cp.y, cp.x) / 6.2831853 + 0.5;
		float cells = 110.0;
		float id = floor(a * cells);
		float f = fract(a * cells);
		float live = step(0.55, hash(id + 3.0));
		float phase = hash(id * 1.7);
		float spd = 1.4 + 2.2 * hash(id * 3.3);
		float seg = fract(r * 1.4 - TIME * spd + phase);
		float dash = smoothstep(0.0, 0.2, seg) * (1.0 - smoothstep(0.35, 0.6, seg));
		float thin = 1.0 - smoothstep(0.0, 0.09 + 0.05 * hash(id * 5.1), abs(f - 0.5));
		float reach = smoothstep(0.62 - 0.22 * speed_amount, 0.95, r);
		float s = live * dash * thin * reach * speed_amount;
		col = mix(col, line_color.rgb, clamp(s * 0.55, 0.0, 1.0));
	}

	float vignette = smoothstep(0.42, 1.05, r) * (0.12 + 0.3 * max(speed_amount, b));
	col *= 1.0 - vignette;
	COLOR = vec4(col, 1.0);
}
