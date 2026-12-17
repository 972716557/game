shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.62, 0.91, 0.93, 0.92);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 1.0, 0.96);
uniform float flow_speed : hint_range(0.5, 5.0) = 2.4;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * flow_speed;

	// Vertical rushing foam streaks
	float streaks = vnoise(vec2(uv.x * 18.0, uv.y * 5.0 - t));
	float fine = vnoise(vec2(uv.x * 34.0 + 4.2, uv.y * 9.0 - t * 1.35));
	float crest = smoothstep(0.45, 0.78, streaks * 0.65 + fine * 0.35);

	// Soft side feathering + bright splash foam at top lip and bottom plunge pool
	float edge_alpha = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x);
	float top_lip = smoothstep(0.18, 0.0, uv.y);
	float bottom_splash = smoothstep(0.75, 1.0, uv.y);

	vec3 col = mix(top_color.rgb, foam_color.rgb, clamp(crest * 0.72 + top_lip * 0.65 + bottom_splash * 0.85, 0.0, 1.0));
	float alpha = edge_alpha * (0.86 + 0.14 * bottom_splash);
	COLOR = vec4(col, alpha);
}
