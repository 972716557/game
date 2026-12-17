shader_type canvas_item;

uniform sampler2D splat_tex : filter_linear;
uniform sampler2D grass_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D sand_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D cobble_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D water_tex : repeat_enable, filter_linear_mipmap;

uniform vec2 map_world_size = vec2(3840.0, 2176.0);
uniform float tile_world_size = 320.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.65 * vnoise(p);
	v += 0.35 * vnoise(p * 2.3 + vec2(17.1, 31.7));
	return v;
}

void fragment() {
	vec2 wpos = UV * map_world_size;
	vec2 rep_uv = wpos / tile_world_size;

	// Splat weights: R = sand, G = cobble, B = water
	vec4 sp = texture(splat_tex, UV);
	float edge_n = (fbm(wpos * 0.024) - 0.5) * 0.36 + (vnoise(wpos * 0.08) - 0.5) * 0.14;

	float w_sand = smoothstep(0.32, 0.68, sp.r + edge_n * 0.75);
	// Crisp 6-10px cobble edge with subtle stone curb trim (no wide blurry eraser edge)
	float cobble_val = sp.g + edge_n * 0.16;
	float w_cobble = smoothstep(0.47, 0.55, cobble_val);
	float curb_mask = smoothstep(0.41, 0.48, cobble_val) * (1.0 - smoothstep(0.51, 0.58, cobble_val));
	float w_water = smoothstep(0.32, 0.70, sp.b + edge_n * 0.32);

	// Macro anti-tiling cloud shadow & warm sunlight variation
	float macro = fbm(wpos * 0.0022 + vec2(TIME * 0.006, TIME * 0.003));
	float macro_shade = 0.88 + macro * 0.20;
	vec3 grass_raw = texture(grass_tex, rep_uv).rgb;
	float g_luma = dot(grass_raw, vec3(0.299, 0.587, 0.114));
	// Gently tame high-saturation yellow flower contrast so props/actors pop cleanly
	vec3 grass_col = mix(grass_raw, vec3(g_luma), 0.16) * 0.94 * macro_shade;
	grass_col *= mix(vec3(0.95, 1.00, 0.96), vec3(1.04, 0.99, 0.91), macro);

	vec3 sand_col = texture(sand_tex, rep_uv).rgb * (0.94 + macro * 0.12);
	vec3 cobble_col = texture(cobble_tex, rep_uv * 1.06).rgb * (0.93 + macro * 0.14);

	// Animated water UV scroll + gentle wave drift
	vec2 w_drift = vec2(sin(TIME * 0.65 + wpos.y * 0.012) * 0.014, cos(TIME * 0.55 + wpos.x * 0.010) * 0.012);
	vec3 water_col = texture(water_tex, rep_uv * 0.92 + TIME * vec2(0.016, 0.009) + w_drift).rgb;

	// Blend land surfaces: Grass -> Sand -> Cobble + crisp stone curb rim
	vec3 land_col = mix(grass_col, sand_col, w_sand);
	land_col = mix(land_col, vec3(0.32, 0.28, 0.24), curb_mask * 0.48);
	land_col = mix(land_col, cobble_col, w_cobble);

	// Wet sand darkening near shoreline
	float wet_band = smoothstep(0.08, 0.42, sp.b) * (1.0 - smoothstep(0.45, 0.80, sp.b));
	land_col = mix(land_col, land_col * vec3(0.76, 0.80, 0.84), wet_band * 0.55);

	// Dynamic shoreline foam lapping along the curved coast
	float surf_wave = sin(TIME * 2.2 - sp.b * 18.0 + vnoise(wpos * 0.03) * 2.5) * 0.5 + 0.5;
	float foam_mask = smoothstep(0.22, 0.46, sp.b) * (1.0 - smoothstep(0.48, 0.72, sp.b));
	float foam_alpha = foam_mask * (0.45 + 0.50 * surf_wave);

	vec3 final_col = mix(land_col, water_col, w_water);
	final_col = mix(final_col, vec3(0.94, 0.99, 1.0), foam_alpha * 0.75);

	COLOR = vec4(final_col, 1.0);
}
