// Ekran uzayi yagis perdesi.
shader_type canvas_item;
uniform float guc = 0.0;
uniform float oran = 0.5;
uniform int tur = 0;          // 0 yagmur, 1 kar, 2 kum firtinasi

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

float pul(vec2 uv, float olc, float hiz) {
	uv = uv * olc + vec2(sin(TIME * 0.5 + uv.y * 3.0) * 0.5 - TIME * 0.35, -TIME * hiz);
	vec2 h = floor(uv);
	vec2 r = fract(sin(vec2(dot(h, vec2(12.99, 78.23)), dot(h, vec2(39.34, 11.13)))) * 4375.5);
	return smoothstep(0.16, 0.05, length(fract(uv) - 0.25 - r * 0.5)) * step(0.35, r.x);
}

float gur(vec2 p) {
	vec2 h = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 r = fract(sin(vec4(0.0, 1.0, 57.0, 58.0) + dot(h, vec2(1.0, 57.0))) * 4375.5);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

void fragment() {
	vec2 uv = vec2(UV.x * oran, UV.y);
	float a = kat(uv, 70.0, 5.5, 0.10) * 0.55 + kat(uv + 0.31, 115.0, 6.5, 0.12) * 0.35;
	if (tur == 1) {
		a = pul(uv, 16.0, 1.5) * 0.9 + pul(uv + 0.37, 26.0, 2.0) * 0.7 + pul(uv + 0.71, 42.0, 2.6) * 0.45;
		COLOR = vec4(vec3(0.96, 0.98, 1.0), min(a, 1.0) * guc * 0.85 + guc * 0.07);
	} else if (tur == 2) {
		vec2 k = vec2(uv.x * 2.2 + TIME * 1.5, uv.y * 7.0 + uv.x * 0.8 + TIME * 0.25);
		a = gur(k) * 0.6 + gur(k * vec2(2.3, 3.1) + 7.0) * 0.4;
		COLOR = vec4(vec3(0.86, 0.66, 0.42), guc * (0.10 + 0.34 * smoothstep(0.3, 0.85, a)));
	} else {
		COLOR = vec4(vec3(0.80, 0.88, 0.95), a * guc * 0.55 + guc * 0.05);
	}
}
