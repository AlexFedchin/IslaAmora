shader_type spatial;
render_mode cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// The foam behind the jet ski: two arms that open, churned water between them.
uniform sampler2D foam_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float power = 0.0;
uniform float run = 0.0;
void fragment() {
	float back = UV.y;                       // 0 at the hull
	float x = abs(UV.x * 2.0 - 1.0);
	float open = mix(0.16, 0.86, pow(back, 0.8));
	float arm = smoothstep(0.20, 0.0, abs(x - open));
	float inner = smoothstep(open, open * 0.4, x) * (1.0 - back) * 0.55;
	vec2 p = vec2(UV.x * 1.1, back * 1.1 - run * 0.12);
	float n = texture(foam_t, p).r * 0.6 + texture(foam_t, p * 2.7).r * 0.6;
	float lo = mix(0.70, 0.98, back);        // breaks up as it gets older
	float a = (arm * (1.0 - back * 0.7) + inner) * smoothstep(lo, lo + 0.22, n) * smoothstep(0.0, 0.08, back) * smoothstep(1.0, 0.7, back);
	ALBEDO = vec3(0.93, 0.97, 1.0);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	ALPHA = clamp(a * power, 0.0, 0.7);
}
