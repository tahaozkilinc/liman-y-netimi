// Tum yapi, gemi ve araclarin ortak malzemesi.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

#include "yapi.gdshaderinc"

void vertex() {
	YAPI_KOSE
}

void fragment() {
	vec4 t = texture(atlas, UV);
	float cam;
	EMISSION = yapi_isima(t, NORMAL, VIEW, cam);
	ALBEDO = yapi_renk(t) * mix(1.0, 0.82, islak);
	ROUGHNESS = mix(mix(0.72, 0.35, islak), 0.16, cam);
	SPECULAR = mix(mix(0.32, 0.5, islak), 0.7, cam);
	AO = golge;
	AO_LIGHT_AFFECT = 0.25;
}
