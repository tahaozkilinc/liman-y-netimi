// Konveyor: bant yuzeyi ve ustunde akan mal. kutle[] benzetimden gelir.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

const int N = 96;
uniform float kutle[N];
uniform float hucre_boy = 2.0;
uniform float bas = 0.0;      // bu bandin toplam hat uzerindeki baslangici (m)
uniform float kayma = 0.0;    // bant ilerlemesi (m)
uniform vec3 mal_renk : source_color = vec3(0.9, 0.7, 0.2);
uniform sampler2D tane : filter_linear_mipmap, repeat_enable;

varying float dolu;
varying float s;
varying float yan;

float oku(float m) {
	float f = clamp(m / hucre_boy - 0.5, 0.0, float(N) - 1.001);
	int i = int(f);
	return mix(kutle[i], kutle[min(i + 1, N - 1)], fract(f));
}

void vertex() {
	// UV.x: enine 0..1, UV.y: metre cinsinden boy
	s = bas + UV.y;
	yan = UV.x * 2.0 - 1.0;
	dolu = clamp(oku(s), 0.0, 1.0);
	float tum = (1.0 - yan * yan) * dolu;
	float puruz = sin((s - kayma) * 3.1) * 0.08 + sin((s - kayma) * 7.3 + yan * 3.0) * 0.05;
	VERTEX.y += tum * (0.62 + puruz);
	NORMAL = normalize(vec3(yan * dolu * 0.7, 1.0, sin((s - kayma) * 3.1) * 0.15 * dolu));
}

void fragment() {
	vec2 u = vec2(yan * 0.6, (s - kayma) * 0.45);
	float t = texture(tane, u).b;
	float ek = step(0.94, fract((s - kayma) / 6.0));
	vec3 bant = vec3(0.035, 0.036, 0.04) * (1.0 + ek * 1.4);
	float m = smoothstep(0.02, 0.10, dolu * (1.0 - yan * yan * 0.96));
	ALBEDO = mix(bant, mal_renk * (0.62 + 0.75 * t), m);
	ROUGHNESS = 0.95;
}
