// liman.gdshader ve insaat.gdshader'in ortak boyama kodu.
// COLOR.rgb: boya (sRGB), COLOR.a: isin izlemeyle pisirilmis ortam golgesi.
global uniform float gece;
global uniform float islak;
global uniform float ince; // 1: yuksek ve orta kalite, 0: zayif cihaz (ek doku okumasi yok)
global uniform vec4 gok_rengi : source_color;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D detay : filter_linear_mipmap, repeat_enable;

varying vec3 boya;
varying float golge;
varying vec3 dunya;
varying vec2 kir;    // yipranma dokusunun yeri: ust yuzde serpme, duvarda dikey akinti
varying float ustluk; // dunya normalinin yukari bileseni

// vertex() icinde kullanilir (varying'ler yalniz orada yazilabilir)
#define YAPI_KOSE boya = COLOR.rgb; golge = COLOR.a; dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; ustluk = normalize(mat3(MODEL_MATRIX) * NORMAL).y; kir = abs(NORMAL.y) > 0.6 ? VERTEX.xz / 19.0 : vec2((VERTEX.x + VERTEX.z) / 8.0, VERTEX.y / 55.0);

vec3 yapi_renk(vec4 t) {
	vec3 c = t.rgb * boya;
	// kovuklarda hafif sicak koyulasma
	c *= mix(vec3(0.46, 0.44, 0.46), vec3(1.0), smoothstep(0.0, 0.85, golge));
	// gokten isik alan yuz acik, yere bakan yuz koyu ve sicak
	c *= mix(vec3(0.80, 0.76, 0.72), vec3(1.03, 1.03, 1.04), ustluk * 0.5 + 0.5);
	if (ince > 0.5) {
		vec4 k = texture(detay, kir);
		c *= mix(0.80, 1.12, k.r * 0.6 + k.a * 0.4);
	}
	return c;
}

// Pencere: gunduz gokyuzunu yansitan cam, gece hucre bazli rastgele yanan isik.
vec3 yapi_isima(vec4 t, vec3 gorus_n, vec3 bakis, out float cam) {
	float lamba = step(0.97, t.a) * step(0.96, min(t.r, min(t.g, t.b)));
	cam = smoothstep(0.15, 0.5, t.a) * (1.0 - lamba);
	vec3 h = floor(dunya / vec3(5.3, 3.3, 5.3));
	float r = fract(sin(dot(h, vec3(12.98, 78.23, 37.71))) * 43758.5);
	float yanar = step(0.42, r) * (0.6 + 0.5 * r);
	vec3 isik = mix(vec3(1.0, 0.72, 0.38), boya * 1.6, lamba);
	vec3 e = isik * t.a * mix(yanar, 1.5, lamba) * smoothstep(0.25, 0.8, gece) * 1.15;
	float fr = 1.0 - clamp(dot(gorus_n, bakis), 0.0, 1.0);
	e += gok_rengi.rgb * cam * (0.10 + 0.16 * r + 0.45 * fr * fr * fr) * (1.0 - gece);
	return e;
}
