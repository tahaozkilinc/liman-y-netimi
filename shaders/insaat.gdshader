// Insaat halindeki yapi: liman.gdshader ile ayni, 'kesim' yuksekliginin ustu henuz yok.
// COLOR.rgb: boya (sRGB), COLOR.a: isin izlemeyle pisirilmis ortam golgesi.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

global uniform float gece;
global uniform float islak;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;

uniform float kesim = 100.0;

varying vec3 boya;
varying float golge;
varying vec3 dunya;

void vertex() {
	boya = COLOR.rgb; // Compatibility gorsellestiricisi sRGB uzayinda calisir
	golge = COLOR.a;
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ust = kesim - dunya.y + 0.35 * sin(dunya.x * 1.7) * sin(dunya.z * 1.3);
	if (ust < 0.0) {
		discard;
	}
	vec4 t = texture(atlas, UV);
	vec3 c = t.rgb * boya;
	// kovuklarda hafif sicak koyulasma
	c *= mix(vec3(0.50, 0.46, 0.46), vec3(1.0), smoothstep(0.0, 0.85, golge));
	c = mix(vec3(0.78, 0.74, 0.66), c, smoothstep(0.0, 3.0, ust)); // taze beton
	ALBEDO = c * mix(1.0, 0.72, islak);
	ROUGHNESS = mix(0.82, 0.35, islak);
	SPECULAR = mix(0.25, 0.5, islak);
	AO = golge;
	AO_LIGHT_AFFECT = 0.25;
	// gece yanan pencereler: hucre bazli rastgele
	vec3 h = floor(dunya / vec3(5.3, 3.3, 5.3));
	float r = fract(sin(dot(h, vec3(12.98, 78.23, 37.71))) * 43758.5);
	float yanar = step(0.42, r) * (0.6 + 0.5 * r);
	float lamba = step(0.97, t.a) * step(0.96, min(t.r, min(t.g, t.b)));
	vec3 isik = mix(vec3(1.0, 0.72, 0.38), boya * 1.6, lamba);
	EMISSION = isik * t.a * mix(yanar, 1.5, lamba) * smoothstep(0.25, 0.8, gece) * 1.15;
}
