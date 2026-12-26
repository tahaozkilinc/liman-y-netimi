// Dokme mal yuzeyi (ambar, kamyon, kepce, bunker).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec3 renk : source_color = vec3(0.9, 0.7, 0.2);
uniform vec3 renk2 : source_color = vec3(0.7, 0.5, 0.15);
uniform sampler2D atlas : source_color, filter_linear_mipmap;
varying vec3 k;

void vertex() {
	k = VERTEX;
}

void fragment() {
	float t = texture(atlas, UV).r;
	float cizgi = 0.5 + 0.5 * sin(k.x * 2.1 + k.z * 1.3 + t * 5.0);
	ALBEDO = mix(renk2, renk, smoothstep(0.35, 0.95, t * 0.8 + cizgi * 0.25)) * (0.7 + 0.35 * t);
	ROUGHNESS = 1.0;
}
