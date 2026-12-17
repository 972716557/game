shader_type canvas_item;

uniform float tile_world_size = 320.0;
uniform vec2 rect_size = vec2(640.0, 480.0);
uniform float feather_px = 28.0;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 rep_uv = fract(world_pos / tile_world_size);
	vec4 col = texture(TEXTURE, rep_uv);

	if (feather_px > 0.5) {
		vec2 d_edge = min(UV * rect_size, (1.0 - UV) * rect_size);
		float edge_dist = min(d_edge.x, d_edge.y);
		col.a *= smoothstep(0.0, feather_px, edge_dist);
	}
	COLOR = col;
}
