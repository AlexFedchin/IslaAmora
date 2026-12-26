shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// falling water: streaks that run down the sheet
uniform sampler2D noise : filter_linear_mipmap;
uniform float speed = 0.9;
void fragment() {
	vec2 u = UV;
	float a = texture(noise, vec2(u.x * 2.2, u.y * 0.35 - TIME * speed * 0.5)).r;
	float b = texture(noise, vec2(u.x * 5.1 + 0.3, u.y * 0.6 - TIME * speed * 0.8)).r;
	float s = smoothstep(0.32, 0.78, a * 0.6 + b * 0.55);
	float side = smoothstep(0.0, 0.22, u.x + (b - 0.5) * 0.2) * smoothstep(1.0, 0.78, u.x + (a - 0.5) * 0.2);
	ALBEDO = mix(vec3(0.45, 0.66, 0.70), vec3(0.97, 0.99, 1.0), s);
	ALPHA = side * mix(0.42, 0.95, s) * smoothstep(0.0, 0.03, u.y);
	ROUGHNESS = 0.35;
	BACKLIGHT = vec3(0.4);
}
