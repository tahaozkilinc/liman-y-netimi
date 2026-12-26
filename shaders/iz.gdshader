// Gemi ve romorkor dumen suyu / pervane kopugu.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 gun_isigi : source_color;
uniform sampler2D doku : filter_linear_mipmap, repeat_enable;
uniform float guc = 0.0;
uniform float akis = 0.0;

void fragment() {
	float y = UV.y;                       // 0: gemi kici, 1: izin sonu
	float x = abs(UV.x * 2.0 - 1.0);
	float a = texture(doku, vec2(UV.x * 0.9, y * 1.6 - akis)).b;
	float b = texture(doku, vec2(UV.x * 1.7 + 0.3, y * 2.9 - akis * 1.6)).b;
	float gen = mix(0.35, 1.0, y);
	float kenar = smoothstep(gen, gen - 0.22, x) * smoothstep(gen - 0.55, gen - 0.12, x);
	float orta = smoothstep(gen * 0.55, 0.0, x);
	float k = kenar * 0.9 + orta * 0.75 * (1.0 - y);
	k *= (0.35 + 1.1 * max(a, b)) * smoothstep(1.0, 0.25, y) * smoothstep(0.0, 0.04, y);
	ALBEDO = vec3(0.90, 0.95, 0.95) * gun_isigi.rgb;
	ALPHA = clamp(k * guc, 0.0, 0.85);
}
