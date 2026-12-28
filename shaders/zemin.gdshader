// Zemin: COLOR.rgb yuzey rengi, COLOR.a yuzey turu (cim, kum, beton, asfalt, cizgi, cakil).
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

global uniform float islak;
uniform sampler2D detay : filter_linear_mipmap, repeat_enable;
uniform sampler2D golge_harita : filter_linear, repeat_disable; // R: her sey kurulu, G: arsalar bos
uniform sampler2D kurulu : filter_linear, repeat_disable; // 1: o bolge kuruldu
uniform vec3 golge_alani = vec3(-330.0, -370.0, 720.0);

varying vec2 d;
varying vec3 renk;
varying float tur;

void vertex() {
	d = VERTEX.xz;
	renk = COLOR.rgb;
	tur = COLOR.a * 5.0;
}

void fragment() {
	vec4 a = texture(detay, d / 26.0);
	vec4 b = texture(detay, d / 97.0 + 0.37);
	vec4 g = texture(detay, d / 7.0);
	float k = 0.5;
	float p = 0.0; // su birikintisi egilimi
	if (tur < 0.5) {
		k = mix(a.b, b.b, 0.5);
	} else if (tur < 1.5) {
		k = mix(0.5, a.b, 0.45);
	} else if (tur < 2.5) {
		k = a.r * 0.75 + b.a * 0.25;
		p = 0.7;
	} else if (tur < 3.5) {
		k = a.g * 0.8 + b.a * 0.2;
		p = 1.0;
	} else if (tur < 4.5) {
		k = mix(0.5, g.g, 1.4) - smoothstep(0.55, 0.8, a.a) * 0.12;
	} else {
		k = g.b * 1.05 - 0.18;
	}
	float leke = smoothstep(0.45, 0.85, b.a) * step(1.5, tur);
	vec3 c = renk * (0.45 + 1.1 * k) * mix(1.0, 0.80, leke);
	vec2 uv = (d - golge_alani.xy) / golge_alani.z;
	float ao = 1.0;
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		vec2 g2 = texture(golge_harita, uv).rg;
		ao = mix(g2.g, g2.r, texture(kurulu, uv).r);
	}
	c *= mix(vec3(0.42, 0.38, 0.39), vec3(1.0), smoothstep(0.05, 0.95, ao));
	// yapay sariligi kirar: beton ve asfalt griye, cim biraz yesile yaklasir; yakinda ince tane gorunur
	if (tur > 1.5) {
		c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.66) * mix(0.90, 1.10, g.g);
	} else {
		c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.72) * mix(vec3(0.70, 0.78, 0.70), vec3(0.90, 0.88, 0.82), b.a) * mix(0.88, 1.12, g.b);
	}
	c *= 0.95;
	float su = islak * p * smoothstep(0.42, 0.60, b.a * 0.6 + a.a * 0.4);
	ALBEDO = c * mix(1.0, 0.70, islak * 0.8) * mix(1.0, 0.82, su);
	ROUGHNESS = mix(mix(0.9, 0.5, islak), 0.08, su);
	SPECULAR = mix(0.2, 0.5, islak);
	AO = ao;
	AO_LIGHT_AFFECT = 0.2;
}
