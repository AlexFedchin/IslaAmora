shader_type spatial;
// the island's surface: heights from a texture, four materials mixed by a mask
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D sand_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D sand_n; uniform sampler2D sand_r;
uniform sampler2D lawn_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D lawn_n; uniform sampler2D lawn_r;
uniform sampler2D soil_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D soil_n; uniform sampler2D soil_r;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D rock_n; uniform sampler2D rock_r;
uniform sampler2D path_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D path_n; uniform sampler2D path_r;
uniform sampler2D noise : filter_linear_mipmap;
global uniform float wet;
uniform vec3 lagoon = vec3(-62.0, 9.55, -78.0);
const float SIZE = 512.0;
varying vec3 wp;
varying vec3 wn;

float hat(vec2 p) { return texture(heights, (p + SIZE * 0.5 + 0.5) / (SIZE + 1.0)).r; }
float hatv(vec2 p) { return textureLod(heights, (p + SIZE * 0.5 + 0.5) / (SIZE + 1.0), 0.0).r; }

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += hatv(w.xz);
	wp = vec3(w.x, VERTEX.y, w.z);
	float e = 1.0;
	wn = normalize(vec3(hatv(w.xz - vec2(e, 0)) - hatv(w.xz + vec2(e, 0)), 2.0 * e, hatv(w.xz - vec2(0, e)) - hatv(w.xz + vec2(0, e))));
	NORMAL = wn;
	TANGENT = vec3(1, 0, 0);
	BINORMAL = vec3(0, 0, 1);
}

vec3 two(sampler2D t, vec2 uv, float far) {      // the same picture at two sizes hides the repeats
	return mix(texture(t, uv).rgb, texture(t, uv * 0.23 + 0.37).rgb, far);
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 p = wp.xz;
	vec4 nz = texture(noise, p * 0.013);
	float fine = texture(noise, p * 0.11).r - 0.5;
	vec3 m = texture(mask, (p + SIZE * 0.5 + 0.25) / (SIZE + 0.5)).rgb;
	float dist = -VERTEX.z;
	float far = 0.25 + 0.45 * smoothstep(8.0, 60.0, dist);
	float sand = smoothstep(0.35, 0.65, m.r + fine * 0.35);
	float lawn = smoothstep(0.35, 0.65, m.g + fine * 0.4);
	float path = smoothstep(0.4, 0.6, m.b + fine * 0.35);
	float e = 2.5;      // steepness judged over a few metres, so cliffs have no stripes of soil
	vec3 wide = normalize(vec3(hat(p - vec2(e, 0)) - hat(p + vec2(e, 0)), 2.0 * e, hat(p - vec2(0, e)) - hat(p + vec2(0, e))));
	float rock = smoothstep(0.82, 0.70, min(n.y, wide.y) + fine * 0.12) * (1.0 - path);
	rock = max(rock, smoothstep(-2.0, -5.0, wp.y + fine * 2.0) * 0.4 * step(n.y, 0.97));
	vec3 c = mix(two(soil_c, p * 0.42, far) * vec3(0.72, 0.68, 0.55), two(lawn_c, p * 0.55, far) * vec3(0.72, 0.86, 0.50), lawn);
	vec3 nm = mix(texture(soil_n, p * 0.42).rgb, texture(lawn_n, p * 0.55).rgb, lawn);
	float r = mix(texture(soil_r, p * 0.42).r, texture(lawn_r, p * 0.55).r, lawn);
	c *= 0.72 + nz.r * 0.62;                        // old and young patches
	c = mix(c, two(path_c, p * 0.5, far) * vec3(1.05, 0.98, 0.86), path);
	nm = mix(nm, texture(path_n, p * 0.5).rgb, path);
	r = mix(r, texture(path_r, p * 0.5).r, path);
	vec3 sc = two(sand_c, p * 0.38, far) * vec3(1.26, 1.15, 0.98);
	sand = max(sand, smoothstep(0.4, -0.6, wp.y));
	c = mix(c, sc * (0.9 + nz.g * 0.2), sand);
	nm = mix(nm, texture(sand_n, p * 0.38).rgb, sand);
	r = mix(r, max(0.75, texture(sand_r, p * 0.38).r), sand);
	if (rock > 0.01) {
		vec3 b = pow(abs(n), vec3(4.0)); b /= b.x + b.y + b.z;
		vec2 a = abs(n.x) > abs(n.z) ? wp.zy : wp.xy;
		vec3 rc = mix(texture(rock_c, a * 0.16).rgb, texture(rock_c, p * 0.16).rgb, b.y);
		rc *= 0.75 + 0.5 * texture(rock_c, a * 0.031).rgb.g;
		rc *= vec3(1.55, 1.46, 1.32) * (0.8 + 0.4 * nz.g);                    // warm grey stone, darker in the wet
		rc = mix(rc, rc * vec3(0.62, 0.78, 0.45), smoothstep(0.45, 0.75, nz.b) * 0.7);
		rc *= mix(0.62, 1.0, smoothstep(0.0, 1.2, abs(wp.y - lagoon.y) + 2.0 * step(28.0, distance(p, lagoon.xz))));
		c = mix(c, rc, rock);
		nm = mix(nm, texture(rock_n, abs(n.y) > 0.75 ? p * 0.16 : a * 0.16).rgb, rock);
		r = mix(r, texture(rock_r, a * 0.16).r, rock);
	}
	// wet where the sea just was, darker below it
	float tide = smoothstep(0.75 + fine * 0.3, 0.12, wp.y);
	float rim = smoothstep(lagoon.y + 0.16 + fine * 0.1, lagoon.y + 0.02, wp.y) * step(distance(p, lagoon.xz), 27.0);
	tide = max(tide, rim);
	c *= mix(1.0, 0.58, tide);
	r = mix(r, 0.16, tide * (1.0 - rim) * smoothstep(-0.5, 0.2, wp.y) * (1.0 - rock * 0.5));
	float rain = wet * smoothstep(0.7, 0.95, n.y);
	c *= mix(1.0, 0.66, rain);
	r = mix(r, 0.22, rain * smoothstep(0.35, 0.6, nz.g));
	r = mix(r, max(r, 0.88), lawn * (1.0 - rock) * (1.0 - wet));
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.05, 1.0);
	SPECULAR = mix(0.4, 0.12, lawn);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = mix(1.0, 1.5, rock);
}
