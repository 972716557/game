shader_type canvas_item;

// Flowing River & Coastal Water 2D Shader:
// 1. World-space seamless UV scrolling driven by TIME (e.g. vec2(TIME * 0.04, 0.0))
// 2. FastNoiseLite dual-octave soft UV wave distortion + subtle white wave-crest sparkles
// 3. Sine-breathing semi-transparent white shoreline foam hugging upper & lower riverbanks

uniform sampler2D water_tex : source_color, filter_linear, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D shore_mask_tex : filter_linear;

uniform vec2 world_size = vec2(4608.0, 3072.0);
uniform float tile_repeat_px = 256.0;
uniform vec2 flow_velocity = vec2(0.04, 0.004);
uniform float distortion_strength = 0.024;
uniform float sparkle_threshold = 0.72;
uniform float sparkle_intensity = 0.22;
uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 0.96, 0.62);

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base_tile = texture(TEXTURE, UV);
	if (base_tile.a < 0.01) {
		discard;
	}

	vec2 w_uv = v_world_pos / tile_repeat_px;

	// Sample FastNoiseLite texture at two drifting scales for organic wave distortion & sparkles
	float n1 = texture(noise_tex, w_uv * 0.65 + vec2(TIME * 0.028, TIME * 0.014)).r;
	float n2 = texture(noise_tex, w_uv * 1.15 - vec2(TIME * 0.021, -TIME * 0.017)).r;
	vec2 wave_offset = (vec2(n1, n2) - vec2(0.5)) * distortion_strength;

	// Main water texture translated smoothly along river flow direction
	vec2 scrolled_uv = w_uv - flow_velocity * TIME + wave_offset;
	vec3 col = texture(water_tex, scrolled_uv).rgb;

	// Secondary subtle depth ripple modulation
	float ripple_band = smoothstep(0.45, 0.68, 0.5 * (n1 + n2));
	col = mix(col * 0.95, col * 1.06, ripple_band);

	// High-threshold noise sparkle highlights (subtle white wave glints)
	float combined_n = n1 * 0.55 + n2 * 0.45 + 0.08 * sin(TIME * 2.6 + v_world_pos.x * 0.04);
	float sparkle = smoothstep(sparkle_threshold, sparkle_threshold + 0.11, combined_n);
	col = mix(col, vec3(0.94, 0.98, 0.97), sparkle * sparkle_intensity);

	// Breathing sine-wave shoreline foam along upper & lower riverbanks / sea shores
	vec2 mask_uv = clamp(v_world_pos / max(world_size, vec2(1.0)), vec2(0.0), vec2(1.0));
	float shore_prox = texture(shore_mask_tex, mask_uv).r;
	if (shore_prox > 0.02) {
		float wave_breath = 0.5 + 0.5 * sin(TIME * 2.1 + v_world_pos.x * 0.055 + n1 * 3.8);
		float thresh = mix(0.62, 0.40, wave_breath);
		float foam_outer = smoothstep(thresh, thresh + 0.18, shore_prox);
		float foam_inner_line = smoothstep(0.80, 0.95, shore_prox);
		float foam_mask = clamp(foam_outer * 0.68 + foam_inner_line * 0.48, 0.0, 1.0);
		col = mix(col, foam_color.rgb, foam_mask * foam_color.a);
	}

	COLOR = vec4(col, base_tile.a);
}
