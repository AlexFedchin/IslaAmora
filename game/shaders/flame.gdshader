shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap;
varying float seed;
void vertex() { seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.71 + MODEL_MATRIX[0].x); }
void fragment() {
	vec2 u = UV; float y = 1.0 - u.y;
	float n = texture(noise, vec2(u.x * 0.6 + seed, u.y * 0.55 + TIME * 0.62 + seed * 3.0)).r;
	float n2 = texture(noise, vec2(u.x * 1.4 - seed, u.y * 1.0 + TIME * 1.1)).g;
	float x = (u.x - 0.5) * 2.0 + (n - 0.5) * 1.1 * y;
	float body = 1.0 - smoothstep(0.0, 0.62 * (1.0 - y * 0.75) * smoothstep(0.0, 0.14, y + 0.05), abs(x));
	float f = body * smoothstep(1.0, 0.25, y + (n2 - 0.4) * 0.9);
	vec3 c = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.72, 0.28), smoothstep(0.15, 0.8, f));
	ALBEDO = c * f * 3.2;
	ALPHA = clamp(f * 1.4, 0.0, 1.0);
}
