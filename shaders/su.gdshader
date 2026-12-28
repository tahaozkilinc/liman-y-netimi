// Deniz: iki katman dalga normali, kiyi kopugu ve sig su rengi.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

global uniform float gece;
global uniform float ince;
global uniform vec4 gok_rengi : source_color;
uniform vec3 gunes_yon = vec3(0.3, 0.8, 0.4); // gunese dogru, dunya uzayinda
uniform vec3 gunes_renk = vec3(1.0);
uniform sampler2D doku : filter_linear_mipmap, repeat_enable;
uniform sampler2D kiyi : filter_linear, repeat_disable;
uniform vec3 kiyi_alani = vec3(-500.0, -640.0, 1000.0);
uniform vec3 derin : source_color = vec3(0.150, 0.300, 0.360);
uniform vec3 orta : source_color = vec3(0.225, 0.420, 0.470);
uniform vec3 sig : source_color = vec3(0.47, 0.68, 0.62);
uniform float yagmur = 0.0;
uniform float ruzgar = 1.0;

varying vec2 d;

void vertex() {
	d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float t = TIME;
	vec3 n1 = texture(doku, d / 74.0 + vec2(t * 0.009, t * 0.006)).rgb;
	vec3 n2 = texture(doku, d / 31.0 + vec2(-t * 0.014, t * 0.011)).rgb;
	vec3 n3 = texture(doku, d / 230.0 + vec2(t * 0.003, -t * 0.004)).rgb;
	vec2 n = (n1.rg - 0.5) * 0.17 + (n2.rg - 0.5) * 0.13 + (n3.rg - 0.5) * 0.20;
	n *= ruzgar;
	float yakin = mix(1.0, 0.45, smoothstep(180.0, 900.0, -VERTEX.z));
	if (yagmur > 0.01) {
		vec3 y = texture(doku, d / 7.0 + vec2(t * 0.21, -t * 0.17)).rgb;
		n += (y.rg - 0.5) * 0.28 * yagmur;
	}
	vec2 uv = (d - kiyi_alani.xy) / kiyi_alani.z;
	vec2 k = vec2(1.0);
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		k = texture(kiyi, uv).rg;
	}
	float sigl = 1.0 - k.g;
	vec3 c = mix(derin, orta, clamp(0.36 + (n.x * 1.3 + n.y * 0.9) * yakin, 0.0, 1.0));
	c = mix(c, orta, sigl * 0.7);
	c = mix(c, sig, smoothstep(0.62, 1.0, sigl) * 0.85);
	// kiyi kopugu
	float uz = k.r * 32.0;
	float dal = sin(uz * 0.85 + t * 0.8 + n3.r * 9.0) * 0.5 + 0.5;
	float kop = smoothstep(4.5 + 3.0 * dal, 0.0, uz) * smoothstep(0.12, 0.62, n1.b * 0.7 + n2.b * 0.75 + 0.25 * dal);
	float acik = smoothstep(0.80, 1.0, n1.b * n2.b * 1.5) * 0.22 * smoothstep(1.0, 1.6, ruzgar) * smoothstep(0.7, 1.0, k.r);
	kop = clamp(kop * 0.85 + acik * ruzgar, 0.0, 1.0);
	vec2 ni = n * 0.5 * yakin;
	vec3 nd = normalize(vec3(-ni.x, 1.0, -ni.y));
	vec3 vn = normalize((VIEW_MATRIX * vec4(nd, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 4.0);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.55, 0.15))) * vec3(0.92, 1.0, 1.06), max(yagmur * 0.45, gece * 0.5));
	c *= mix(1.0, 0.85, gece);
	// gokyuzu yansimasi: dalga egimine gore ufuk acik, tepe koyu
	vec3 yans = gok_rengi.rgb * mix(0.72, 1.05, clamp(0.5 + (ni.x + ni.y) * 3.0, 0.0, 1.0));
	c = mix(c, yans, (0.03 + 0.42 * fr) * (1.0 - sigl * 0.5) * mix(1.0, 0.35, gece));
	// gunes piriltisi: ince dalgalarin tek tek parlayan yuzleri
	vec3 parla = vec3(0.0);
	if (ince > 0.5) {
		vec2 n4 = texture(doku, d / 11.0 + vec2(t * 0.02, -t * 0.027)).rg - 0.5;
		vec3 bak = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 ince_n = normalize(vec3(-n.x * 0.9 - n4.x * 0.55, 1.0, -n.y * 0.9 - n4.y * 0.55));
		float p = max(dot(ince_n, normalize(bak + gunes_yon)), 0.0);
		p *= p; p *= p; p *= p; p *= p; p *= p; p *= p; // 64. kuvvet
		parla = gunes_renk * p * p * p * (1.0 - kop) * (1.0 - yagmur) * mix(0.55, 0.2, gece);
	}
	NORMAL = vn;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.12) * 0.86;
	ALBEDO = mix(c, vec3(0.86, 0.92, 0.92), kop);
	EMISSION = gok_rengi.rgb * fr * 0.25 * (1.0 - kop) + c * 0.05 + parla;
	ROUGHNESS = mix(mix(0.36, 0.62, yagmur), 0.8, kop);
	SPECULAR = mix(0.36, 0.18, max(yagmur, gece * 0.75));
}
