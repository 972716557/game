shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float exposure : hint_range(0.7, 1.2) = 0.94;
uniform float warmth : hint_range(-0.2, 0.2) = 0.05;
uniform float vignette_strength : hint_range(0.0, 0.4) = 0.12;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_texture, uv).rgb * exposure;

	// Gentle warm afternoon tint
	col.r *= (1.0 + warmth);
	col.g *= (1.0 + warmth * 0.35);
	col.b *= (1.0 - warmth * 0.65);

	// Soft storybook edge vignette
	vec2 d = uv - vec2(0.5);
	float vig = 1.0 - dot(d, d) * vignette_strength * 2.2;
	col *= clamp(vig, 0.75, 1.0);

	COLOR = vec4(col, 1.0);
}
