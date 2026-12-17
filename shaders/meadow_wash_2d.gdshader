shader_type canvas_item;

// Continuous world-space gouache meadow wash (eliminates 64x64 discrete tile variant squares)
// + matching smooth curved shoreline clip over flowing WaterTileMapLayer!
uniform sampler2D blend_mask_tex : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(4608.0, 3072.0);
varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 wuv = clamp(v_world_pos / max(world_size, vec2(1.0)), vec2(0.001), vec2(0.999));
	vec3 m = texture(blend_mask_tex, wuv).rgb;

	float rigid = smoothstep(0.35, 0.65, m.b);
	float wobble = (vnoise(v_world_pos * 0.032) - 0.5) * 0.11 + (vnoise(v_world_pos * 0.085) - 0.5) * 0.05;
	float shore_val = m.r + wobble * (1.0 - rigid);
	float water_edge_alpha = mix(smoothstep(0.46, 0.54, shore_val), 1.0, rigid);

	float n1 = vnoise(v_world_pos * 0.0028);
	float n2 = vnoise(v_world_pos * 0.0085 + vec2(17.3, 9.1));
	float wash = n1 * 0.68 + n2 * 0.32;

	vec3 sunlit = vec3(1.032, 1.024, 0.968);
	vec3 shaded = vec3(0.950, 0.982, 1.008);
	vec3 tint = mix(shaded, sunlit, smoothstep(0.22, 0.78, wash));

	COLOR = vec4(base.rgb * tint, base.a * water_edge_alpha);
}
