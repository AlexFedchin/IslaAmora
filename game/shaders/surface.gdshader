shader_type spatial;
// Stone, plaster and wood of everything built in code, laid on by position in the world; without repeats if `wild`.
#include "wild.gdshaderinc"
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 size = vec2(2.0);         // metres per picture
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform float bump = 1.0;
uniform float rough = 1.0;
uniform float spec = 0.5;
uniform bool wild = true;
uniform float vary = 0.16;             // light and dark areas, metres across
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void one(vec2 at, out vec3 c, out vec3 n, out float r) {
	vec2 uv = at / size;
	if (wild) {
		Wild w = wild_at(uv, 0.045);
		c = wild_c(colour, w);
		n = wild_n(bumps, w);
		r = wild_n(rough_t, w).r;
	} else {
		c = texture(colour, uv).rgb;
		n = texture(bumps, uv).rgb;
		r = texture(rough_t, uv).r;
	}
	n = n * 2.0 - 1.0;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 b = pow(abs(n), vec3(8.0));
	b /= b.x + b.y + b.z;
	vec3 c = vec3(0.0);
	vec3 d = vec3(0.0);
	float r = 0.0;
	vec3 c1; vec3 n1; float r1;
	if (b.x > 0.01) { one(vec2(wp.z, -wp.y), c1, n1, r1); c += c1 * b.x; d += vec3(0.0, n1.y, n1.x) * b.x; r += r1 * b.x; }
	if (b.y > 0.01) { one(vec2(wp.x, wp.z), c1, n1, r1); c += c1 * b.y; d += vec3(n1.x, 0.0, -n1.y) * b.y; r += r1 * b.y; }
	if (b.z > 0.01) { one(vec2(wp.x, -wp.y), c1, n1, r1); c += c1 * b.z; d += vec3(n1.x, n1.y, 0.0) * b.z; r += r1 * b.z; }
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, sat) * tint;
	c *= 1.0 + vary * (textureLod(patches, (wp.xz + wp.yy * 0.7) * 0.021, 1.0).g - 0.5) * 2.0;
	ALBEDO = c;
	ROUGHNESS = clamp(r * rough, 0.04, 1.0);
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + d * bump), 0.0)).xyz);
}
