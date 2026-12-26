// Lamba haleleri ve yerdeki isik havuzlari (gercek isik kullanilmaz, ucuzdur).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float gece;
uniform sampler2D hale : filter_linear_mipmap;
uniform bool tabela = false;
uniform vec3 renk : source_color = vec3(1.0, 0.74, 0.42);
uniform float siddet = 1.0;

void vertex() {
	if (tabela) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float s = length(MODEL_MATRIX[0].xyz);
		vec3 sag = INV_VIEW_MATRIX[0].xyz;
		vec3 yuk = INV_VIEW_MATRIX[1].xyz;
		vec3 on = INV_VIEW_MATRIX[2].xyz;
		vec3 p = o + (sag * VERTEX.x + yuk * VERTEX.y) * s + on * 1.2;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	}
}

void fragment() {
	float a = texture(hale, UV).a;
	ALBEDO = renk * a * siddet * smoothstep(0.25, 0.85, gece);
}
