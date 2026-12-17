shader_type canvas_item;

uniform float waterline_uv_y : hint_range(0.0, 1.0) = 1.0;
uniform float wave_amp : hint_range(0.0, 0.05) = 0.012;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (waterline_uv_y < 0.99) {
		float wave = sin(UV.x * 48.0 + TIME * 5.0) * wave_amp;
		float cutoff = waterline_uv_y + wave;
		if (UV.y > cutoff + 0.03) {
			discard;
		} else if (UV.y > cutoff - 0.025) {
			float t = smoothstep(cutoff - 0.025, cutoff + 0.03, UV.y);
			tex.rgb = mix(tex.rgb, vec3(0.45, 0.82, 0.88), t * 0.65);
			tex.a *= (1.0 - t * 0.85);
		}
	}
	COLOR = tex;
}
