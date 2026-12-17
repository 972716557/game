shader_type canvas_item;

// Biomechanical S-Curve Body-Wave & Seawater Submersion Shader for Top-Down Swimming Fish:
// Assumes canonical fish texture faces RIGHT (+X: snout near UV.x ~ 0.88, tail fin near UV.x ~ 0.12)
// with transparent margin top & bottom so tail undulation never clips!

uniform float swim_speed : hint_range(2.0, 24.0) = 9.5;
uniform float swim_amp : hint_range(0.0, 0.18) = 0.075;
uniform float phase = 0.0;
uniform float depth : hint_range(0.0, 1.0) = 0.32;
uniform vec4 water_tint : source_color = vec4(0.11, 0.25, 0.28, 1.0);

void fragment() {
	// Distance from snout (UV.x=1) toward tail fin (UV.x=0)
	float tail_t = clamp((0.88 - UV.x) / 0.78, 0.0, 1.0);
	float flex = 0.06 + 0.94 * pow(tail_t, 1.65);

	// Travelling S-wave from head to tail fin + subtle water-ripple refraction
	float body_wave = sin(TIME * swim_speed - tail_t * 5.2 + phase) * swim_amp * flex;
	float ripple_x = sin(UV.y * 16.0 + TIME * 2.4 + phase) * 0.006;

	vec2 warped_uv = vec2(UV.x + ripple_x, UV.y + body_wave);
	vec4 tex = vec4(0.0);
	if (warped_uv.x >= 0.0 && warped_uv.x <= 1.0 && warped_uv.y >= 0.0 && warped_uv.y <= 1.0) {
		tex = texture(TEXTURE, warped_uv);
	}

	// Subtle underwater caustic shimmer + depth-based seaweed-teal submersion tint
	float caustic = sin(UV.x * 13.0 - TIME * 2.6 + phase) * 0.038 * (1.0 - depth * 0.6);
	float submerge_mix = mix(0.24, 0.70, depth);
	vec3 submerged_rgb = mix(tex.rgb + vec3(caustic), water_tint.rgb, submerge_mix);
	float submerged_a = tex.a * mix(0.86, 0.44, depth);

	COLOR = vec4(submerged_rgb, submerged_a);
}
