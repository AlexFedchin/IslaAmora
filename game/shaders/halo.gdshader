shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// the soft shine around a lamp or a flame: one billboard each, all in one MultiMesh. COLOR: light, and how strong
uniform sampler2D depth_t : hint_depth_texture, filter_linear, repeat_disable;
uniform float on = 0.0;
uniform float flicker = 0.0;
varying vec3 c;
varying float size;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	size = length(MODEL_MATRIX[0].xyz);
	float t = TIME * 6.0 + at.x * 3.1 + at.z * 1.7;
	float f = 1.0 - flicker * (0.10 + 0.10 * sin(t) * sin(t * 0.37 + 2.0));
	vec3 v = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float near = smoothstep(0.25, 1.4, -v.z);                     // not over your whole eye
	float far = 1.0 - smoothstep(90.0, 160.0, -v.z);
	float grow = 1.0 + smoothstep(10.0, 90.0, -v.z) * 1.6;         // far lamps still read as lights
	c = COLOR.rgb * COLOR.a * on * f * near * far;
	POSITION = PROJECTION_MATRIX * vec4(v + vec3(VERTEX.xy * size * grow, 0.0), 1.0);
	VERTEX = v + vec3(VERTEX.xy * size * grow, 0.0);
	if (on * far * near < 0.004) POSITION = vec4(0.0, 0.0, 2.0, 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float s = exp(-r * r * 5.5) * 0.75 + exp(-r * r * 42.0) * 0.9;
	s *= smoothstep(1.0, 0.7, r);
	float raw = texture(depth_t, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	s *= smoothstep(-0.02, size * 0.35, VERTEX.z - v.z / v.w);     // no hard line where it meets a wall
	ALBEDO = c * s;
}
