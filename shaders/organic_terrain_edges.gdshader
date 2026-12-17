shader_type canvas_item;

// Organic terrain edges, shared by three stacked overlay layers (layer_mode):
//  0 = natural layer: riverbank / sand (soft feather over grass via G), dirt trails (soft grassy
//      fringe via A), and dirt "underlay" under cobbles that meet dirt.
//  1 = cobble layer: every paved cell (road AND plaza) drawn as cobbles, clipped to a crisp rounded
//      outline (paved mask R) with a ring of hand-inked curb stones + soft contact shadow.
//  2 = plaza layer: stone-slab aprons / squares inlaid in the cobbles with their own curved,
//      curb-ringed outline (paved mask G).
// Rigid tiles (pier / stairs / legacy cliff) stay crisp in every layer.
uniform sampler2D blend_mask_tex : filter_linear, repeat_disable; // R shore, G overlay-over-grass, B rigid, A path coverage
uniform sampler2D paved_mask_tex : filter_linear, repeat_disable; // R paved (road+plaza) coverage, G plaza-only coverage
uniform sampler2D cell_type_tex : filter_nearest, repeat_disable; // natural layer: 0 natural, 0.5 dirt, 0.75 dirt underlay
uniform vec2 world_size = vec2(4608.0, 3072.0);
uniform int layer_mode = 0;

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + vec2(19.19, 7.31)));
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

// (distance to nearest stone border, stone random id)
vec2 voronoi_stones(vec2 p) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 r = o + 0.15 + 0.7 * hash22(ip + o) - fp;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = ip + o;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(sqrt(d2) - sqrt(d1), hash21(id));
}

// Curb ring + outline + outer contact shadow along an iso-contour (edge_in > 0 inside).
// Returns rgb in .rgb and coverage alpha in .a
vec4 curbed_edge(vec3 base_col, float edge_in, vec2 wp, vec3 stone_lo, vec3 stone_hi, float shadow_strength) {
	float body_alpha = smoothstep(-0.012, 0.012, edge_in);
	float curb_band = smoothstep(0.0, 0.012, edge_in) * (1.0 - smoothstep(0.085, 0.10, edge_in));
	vec2 vs = voronoi_stones(wp / vec2(15.0, 12.0));
	float mortar = 1.0 - smoothstep(0.06, 0.16, vs.x);
	vec3 stone = mix(stone_lo, stone_hi, vs.y);
	stone *= 0.92 + 0.10 * vnoise(wp * 0.21);
	vec3 col = mix(base_col, stone, curb_band * 0.92);
	col = mix(col, vec3(0.16, 0.13, 0.11), curb_band * mortar * 0.55);
	float inner_line = smoothstep(0.085, 0.095, edge_in) * (1.0 - smoothstep(0.10, 0.125, edge_in));
	col = mix(col, col * 0.72, inner_line * 0.55);
	float outer_ink = 1.0 - smoothstep(0.0, 0.016, abs(edge_in - 0.004));
	col = mix(col, vec3(0.14, 0.12, 0.10), outer_ink * 0.80);
	float shadow_out = smoothstep(-0.075, -0.004, edge_in) * (1.0 - body_alpha) * shadow_strength;
	float a = max(body_alpha, shadow_out);
	col = mix(vec3(0.12, 0.11, 0.08), col, body_alpha / max(a, 0.0001));
	return vec4(col, a);
}

void fragment() {
	vec4 tex_col = texture(TEXTURE, UV);
	vec2 wuv = clamp(v_world_pos / max(world_size, vec2(1.0)), vec2(0.001), vec2(0.999));
	vec4 m = texture(blend_mask_tex, wuv);
	vec2 pm = texture(paved_mask_tex, wuv).rg;

	float rigid = smoothstep(0.35, 0.65, m.b);
	float wobble = (vnoise(v_world_pos * 0.032) - 0.5) * 0.11 + (vnoise(v_world_pos * 0.085) - 0.5) * 0.05;
	float fine_wobble = (vnoise(v_world_pos * 0.11) - 0.5) * 0.05;

	// Curved shoreline against flowing water (shared by all layers)
	float shore_val = m.r + wobble * (1.0 - rigid);
	float water_edge_alpha = mix(smoothstep(0.45, 0.53, shore_val), 1.0, rigid);

	vec3 col = tex_col.rgb;
	float alpha_overlay = 1.0;

	if (layer_mode == 0) {
		float ctype = texture(cell_type_tex, wuv).r;
		float shore_band = (1.0 - rigid) * smoothstep(0.45, 0.50, shore_val) * (1.0 - smoothstep(0.51, 0.60, shore_val));
		col = mix(col, col * vec3(0.68, 0.66, 0.62), shore_band * 0.65);
		float ink_rim = (1.0 - rigid) * smoothstep(0.455, 0.485, shore_val) * (1.0 - smoothstep(0.485, 0.52, shore_val));
		col = mix(col, vec3(0.14, 0.12, 0.11), ink_rim * 0.58);

		if (ctype > 0.62) {
			// Dirt under cobbles: only fills where the cobble outline recedes toward the trail
			alpha_overlay = smoothstep(0.52, 0.60, m.a + fine_wobble);
			col = col * 1.10 + vec3(0.05, 0.04, 0.02);
		} else if (ctype > 0.25) {
			float dirt_val = m.a + wobble * 1.35 + fine_wobble;
			col = col * 1.10 + vec3(0.05, 0.04, 0.02); // dusty, sun-bleached trail like the concept art
			alpha_overlay = smoothstep(0.40, 0.58, dirt_val);
			float dirt_rim = smoothstep(0.40, 0.50, dirt_val) * (1.0 - smoothstep(0.52, 0.66, dirt_val));
			col = mix(col, col * vec3(0.80, 0.84, 0.70), dirt_rim * 0.55);
		} else {
			float grass_val = m.g + wobble * 1.25 * (1.0 - rigid);
			alpha_overlay = smoothstep(0.30, 0.70, grass_val);
		}
	} else if (layer_mode == 1) {
		float edge_in = pm.r + fine_wobble * 0.6 - 0.5;
		vec4 ce = curbed_edge(col, edge_in, v_world_pos, vec3(0.70, 0.64, 0.53), vec3(0.86, 0.81, 0.70), 0.26);
		col = ce.rgb;
		alpha_overlay = ce.a;
	} else {
		// Plaza slabs inlaid in the cobbles; never cover the outer street curb
		float edge_pz = pm.g + fine_wobble * 0.5 - 0.5;
		float edge_pv = pm.r + fine_wobble * 0.6 - 0.5;
		vec4 ce = curbed_edge(col, edge_pz, v_world_pos + vec2(7.0, 3.0), vec3(0.66, 0.60, 0.50), vec3(0.80, 0.75, 0.64), 0.20);
		float deep_inside = smoothstep(0.10, 0.16, edge_pv);
		// Where plaza meets grass directly, the cobble layer's curb already outlines it -> plain slabs
		vec3 slab_col = mix(col, ce.rgb, deep_inside);
		float slab_alpha = mix(smoothstep(-0.012, 0.012, edge_pz), ce.a, deep_inside);
		col = slab_col;
		alpha_overlay = slab_alpha * smoothstep(0.095, 0.11, edge_pv);
	}

	alpha_overlay = mix(alpha_overlay, 1.0, rigid);
	if (layer_mode != 0) {
		// Rigid stairs / piers / bridgeheads: untouched texture (no curb, no shadow tint)
		col = mix(col, tex_col.rgb, rigid);
	}
	COLOR = vec4(col, tex_col.a * water_edge_alpha * alpha_overlay);
}
