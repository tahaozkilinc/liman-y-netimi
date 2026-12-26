// Tahil tozu ve duman parcaciklari: kameraya donuk yumusak daire.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 gun_isigi : source_color;
uniform sampler2D hale : filter_linear_mipmap;
uniform vec4 renk : source_color = vec4(0.93, 0.86, 0.70, 0.34);

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	ALBEDO = renk.rgb * mix(vec3(0.25), vec3(1.0), gun_isigi.rgb);
	ALPHA = texture(hale, UV).a * renk.a * COLOR.a;
}
