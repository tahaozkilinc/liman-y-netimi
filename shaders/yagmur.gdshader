// Ekran uzayi yagmur perdesi.
shader_type canvas_item;
uniform float guc = 0.0;
uniform float oran = 0.5;

float kat(vec2 uv, float olc, float hiz, float egim) {
	uv.x += uv.y * egim;
	uv *= vec2(olc, olc * 0.085);
	float s = floor(uv.x);
	float r = fract(sin(s * 91.7) * 4375.5);
	uv.y -= TIME * hiz * (0.8 + 0.5 * r) + r * 17.0;
	float hy = floor(uv.y);
	float q = fract(sin(hy * 13.7 + s * 71.3) * 7643.1);
	vec2 f = fract(uv);
	return smoothstep(0.10, 0.0, abs(f.x - 0.5)) * smoothstep(0.0, 0.25, f.y) * smoothstep(0.75, 0.3, f.y) * step(0.45, q);
}

void fragment() {
	vec2 uv = vec2(UV.x * oran, UV.y);
	float a = kat(uv, 70.0, 5.5, 0.10) * 0.55 + kat(uv + 0.31, 115.0, 6.5, 0.12) * 0.35;
	COLOR = vec4(vec3(0.80, 0.88, 0.95), a * guc * 0.55 + guc * 0.05);
}
