shader_type canvas_item;

uniform float sway_speed : hint_range(0.5, 4.0) = 1.65;
uniform float sway_strength : hint_range(0.0, 12.0) = 3.5;
uniform float phase_offset : hint_range(0.0, 6.283) = 0.0;

void vertex() {
	// Root stays planted (UV.y == 1.0 at bottom), canopy sways gently in coastal breeze (UV.y == 0.0 at top)
	float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(TIME * sway_speed + phase_offset) * sway_strength * height_factor * height_factor;
	VERTEX.x += sway;
}
