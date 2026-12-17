shader_type canvas_item;

uniform float tile_world_size = 340.0;
uniform vec2 scroll_speed = vec2(0.018, 0.010);

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 drift = vec2(sin(TIME * 0.7 + world_pos.y * 0.012) * 0.012, cos(TIME * 0.55 + world_pos.x * 0.010) * 0.010);
	vec2 rep_uv = fract(world_pos / tile_world_size + TIME * scroll_speed + drift);
	COLOR = texture(TEXTURE, rep_uv);
}
