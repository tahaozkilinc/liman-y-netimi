// Insaat halindeki yapi: liman.gdshader ile ayni, 'kesim' yuksekliginin ustu henuz yok.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

#include "yapi.gdshaderinc"

uniform float kesim = 100.0;

void vertex() {
	YAPI_KOSE
}

void fragment() {
	float ust = kesim - dunya.y + 0.35 * sin(dunya.x * 1.7) * sin(dunya.z * 1.3);
	if (ust < 0.0) {
		discard;
	}
	vec4 t = texture(atlas, UV);
	float cam;
	EMISSION = yapi_isima(t, NORMAL, VIEW, cam);
	vec3 c = mix(vec3(0.78, 0.74, 0.66), yapi_renk(t), smoothstep(0.0, 3.0, ust)); // taze beton
	ALBEDO = c * mix(1.0, 0.82, islak);
	ROUGHNESS = mix(mix(0.72, 0.35, islak), 0.16, cam);
	SPECULAR = mix(mix(0.32, 0.5, islak), 0.7, cam);
	AO = golge;
	AO_LIGHT_AFFECT = 0.25;
}
