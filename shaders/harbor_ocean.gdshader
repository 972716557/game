shader_type canvas_item;

uniform vec4 shallow_color : source_color = vec4(0.36, 0.78, 0.73, 1.0);
uniform vec4 mid_color : source_color = vec4(0.22, 0.51, 0.56, 1.0);
uniform vec4 deep_color : source_color = vec4(0.16, 0.38, 0.45, 1.0);
uniform vec4 foam_color : source_color = vec4(0.94, 0.98, 0.96, 0.85);
uniform float wave_speed : hint_range(0.1, 3.0) = 0.85;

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
	v += 0.55 * vnoise(p);
	v += 0.30 * vnoise(p * 2.1 + vec2(11.3, 6.7));
	v += 0.15 * vnoise(p * 4.2 + vec2(3.1, 17.9));
	return v;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 uv = UV;

	// Diagonal coastal depth gradient: shallower near left/bottom-left shore, deeper toward right/top-right
	float depth_grad = clamp(uv.x * 0.85 + (1.0 - uv.y) * 0.35 - 0.12, 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.0, 0.45, depth_grad));
	col = mix(col, deep_color.rgb, smoothstep(0.40, 0.95, depth_grad));

	// Hand-painted horizontal coastal wave ribbons
	vec2 wave_uv = vec2(uv.x * 16.0, uv.y * 28.0);
	float w1 = fbm(wave_uv + vec2(-t * 0.45, t * 0.18));
	float w2 = fbm(wave_uv * 1.4 + vec2(t * 0.32, -t * 0.22) + vec2(7.2, 4.1));
	float ribbon = smoothstep(0.64, 0.74, w1) * (1.0 - smoothstep(0.76, 0.84, w1));
	float caustic = smoothstep(0.60, 0.86, 1.0 - abs(w1 - w2) * 3.5) * (1.0 - depth_grad * 0.75);

	col = mix(col, foam_color.rgb, ribbon * 0.42);
	col += vec3(0.72, 0.94, 0.90) * caustic * 0.16;

	COLOR = vec4(col, 1.0);
}
