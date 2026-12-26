// Dokulen tane akintisi (kepceden bunkere, silodan kamyona).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

global uniform vec4 gun_isigi : source_color;
uniform vec3 renk : source_color = vec3(0.9, 0.7, 0.2);
uniform sampler2D tane : filter_linear_mipmap, repeat_enable;
uniform float guc = 1.0;

void fragment() {
	float a = texture(tane, vec2(UV.x * 1.2, UV.y * 0.55 - TIME * 1.9)).b;
	float b = texture(tane, vec2(UV.x * 2.1 + 0.4, UV.y * 0.9 - TIME * 2.6)).b;
	float x = abs(UV.x * 2.0 - 1.0);
	ALBEDO = renk * (0.55 + 0.7 * a) * gun_isigi.rgb;
	ALPHA = smoothstep(1.0, 0.55, x) * smoothstep(0.25, 0.6, a * 0.8 + b * 0.6) * guc;
}
