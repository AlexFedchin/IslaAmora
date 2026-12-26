shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_t : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float cut = 0.4;
uniform float leaf = 1.0;          // 1: leaves let light through; 0: bark
uniform float bend = 1.0;
uniform float has_normal = 0.0;
global uniform float wind;
global uniform float wet;
varying float vary;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(0.0, w.y - o.y);
	float gust = sin(TIME * 0.7 + o.x * 0.06 + o.z * 0.05) * 0.5 + 0.7;
	float big = (sin(TIME * 1.1 + o.x * 0.31 + o.z * 0.27) * 0.6 + 0.5) * gust * wind * h * h * 0.0042 * bend;
	float r = length(w.xz - o.xz);
	vec3 fl = vec3(sin(TIME * 2.7 + w.x * 1.7 + w.y), sin(TIME * 3.1 + w.z * 1.9 + w.x) , cos(TIME * 2.3 + w.z * 1.3)) * 0.035 * min(r, 2.0) * wind * gust * leaf * bend;
	vec3 off = vec3(big * 0.9, -big * 0.12, big * 0.35) + fl;
	VERTEX += (vec4(off, 0.0) * MODEL_MATRIX).xyz / max(0.0001, dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz));
	vary = fract(sin(dot(floor(o.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec4 c = texture(albedo, UV) * tint;
	c.rgb *= mix(vec3(0.82, 0.86, 0.80), vec3(1.10, 1.05, 0.92), vary);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	if (has_normal > 0.5) { NORMAL_MAP = texture(normal_t, UV).rgb; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = mix(mix(0.85, 0.58, leaf), 0.3, wet * 0.7);
	SPECULAR = 0.35;
	BACKLIGHT = c.rgb * vec3(0.85, 1.0, 0.35) * 0.75 * leaf;
}
