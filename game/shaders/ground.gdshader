shader_type spatial;
#include "wild.gdshaderinc"
#include "lawn.gdshaderinc"
// the island's surface: heights from a texture, four materials mixed by a mask
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D sand_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D sand_n; uniform sampler2D sand_r;
uniform sampler2D lawn_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D lawn_n; uniform sampler2D lawn_r;
uniform sampler2D soil_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D soil_n; uniform sampler2D soil_r;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D rock_n; uniform sampler2D rock_r;
uniform sampler2D path_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D path_n; uniform sampler2D path_r;
uniform sampler2D leaf_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D leaf_n; uniform sampler2D leaf_r;
uniform sampler2D noise : filter_linear_mipmap;
global uniform float wet;
uniform float blades = 0.0;      // how far off real grass stands on the lawn (scripts/lawn.gd)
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
}

// one material of the ground: no repeats close by, and a second, larger scale far off
void lay(sampler2D tc, sampler2D tn, sampler2D tr, vec2 uv, float far, out vec3 c, out vec3 n, out float r) {
	Wild w = wild_at(uv, 0.021);
	c = wild_c(tc, w);
	n = wild_n(tn, w);
	r = wild_n(tr, w).r;
	if (far > 0.01) {
		vec2 g = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * uv * 0.23 + 0.37;
		c = mix(c, texture(tc, g).rgb, far);
	}
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 p = wp.xz;
	vec4 nz = texture(noise, p * 0.013);
	float fine = texture(noise, p * 0.11).r - 0.5;
	vec4 m = texture(mask, (p + SIZE * 0.5 + 0.25) / (SIZE + 0.5));
	float dist = -VERTEX.z;
	float far = 0.6 * smoothstep(10.0, 60.0, dist);
	float sand = smoothstep(0.35, 0.65, m.r + fine * 0.35);
	float lawn = smoothstep(0.35, 0.65, m.g + fine * 0.4);
	float path = smoothstep(0.4, 0.6, m.b + fine * 0.35);
	float shade = smoothstep(0.22, 0.72, m.a + fine * 0.7 + (nz.b - 0.5) * 0.35);      // leaves lie under the trees
	float e = 2.5;      // steepness judged over a few metres, so cliffs have no stripes of soil
	vec3 wide = normalize(vec3(hat(p - vec2(e, 0)) - hat(p + vec2(e, 0)), 2.0 * e, hat(p - vec2(0, e)) - hat(p + vec2(0, e))));
	float rock = smoothstep(0.82, 0.70, min(n.y, wide.y) + fine * 0.12) * (1.0 - path);
	rock = max(rock, smoothstep(-2.0, -5.0, wp.y + fine * 2.0) * 0.4 * step(n.y, 0.97));
	sand = max(sand, smoothstep(0.4, -0.6, wp.y));
	vec3 c = vec3(0.0); vec3 nm = vec3(0.5, 0.5, 1.0); float r = 0.9;
	vec3 c1; vec3 n1; float r1;
	if (rock < 0.99) {
		if (lawn < 0.99) { lay(soil_c, soil_n, soil_r, p * 0.42, far, c, nm, r); c *= vec3(0.50, 0.56, 0.36);
			if (shade > 0.01) {
				lay(leaf_c, leaf_n, leaf_r, p * 0.50, far, c1, n1, r1);
				c = mix(c, c1 * vec3(0.92, 0.80, 0.62), shade); nm = mix(nm, n1, shade); r = mix(r, max(0.8, r1), shade);
			}
		}
		if (lawn > 0.01) {
			lay(lawn_c, lawn_n, lawn_r, p * 0.55, far, c1, n1, r1);
			c1 *= lawn_tone(p, nz.rgb, texture(noise, p * 0.047).b);
			c1 *= mix(vec3(0.40, 0.56, 0.42), vec3(1.0), smoothstep(blades * 0.10, blades, dist));        // between the blades it is dark
		}
		c *= 0.72 + nz.r * 0.62;                        // old and young patches
		if (lawn > 0.01) { c = mix(c, c1, lawn); nm = mix(nm, n1, lawn); r = mix(r, r1, lawn); }
		if (path > 0.01) {
			lay(path_c, path_n, path_r, p * 0.5, far, c1, n1, r1);
			c = mix(c, c1 * mix(vec3(1.05, 0.98, 0.86), vec3(0.74, 0.66, 0.54), smoothstep(0.1, 0.7, m.a)), path); nm = mix(nm, n1, path); r = mix(r, r1, path);
		}
		if (sand > 0.01) {
			lay(sand_c, sand_n, sand_r, p * 0.38, far, c1, n1, r1);
			n1.xy = mix(vec2(0.5), n1.xy, 0.45 + 0.75 * texture(noise, p * 0.031 + 0.4).r);        // ripples here, trodden smooth there
			c = mix(c, c1 * vec3(1.26, 1.15, 0.98) * (0.88 + nz.g * 0.24), sand); nm = mix(nm, n1, sand); r = mix(r, max(0.75, r1), sand);
		}
	}
	vec3 d = vec3(nm.x * 2.0 - 1.0, 0.0, 1.0 - nm.y * 2.0);           // how the picture bends the surface, in the world
	if (rock > 0.01) {
		vec3 q = wp + (texture(noise, wp.xz * 0.012 + wp.y * 0.006).rgb - 0.5) * 2.0;      // no straight lines down the face; wide and gentle, or the stone smears
		vec3 b = pow(abs(normalize(mix(n, wide, 0.7))), vec3(8.0)); b /= b.x + b.y + b.z;
		vec3 rc = vec3(0.0); vec3 rd = vec3(0.0); float rr = 0.0;
		if (b.x > 0.02) { lay(rock_c, rock_n, rock_r, q.zy * 0.16, 0.0, c1, n1, r1); n1 = n1 * 2.0 - 1.0; rc += c1 * b.x; rd += vec3(0.0, -n1.y, n1.x) * b.x; rr += r1 * b.x; }
		if (b.y > 0.02) { lay(rock_c, rock_n, rock_r, q.xz * 0.16, 0.0, c1, n1, r1); n1 = n1 * 2.0 - 1.0; rc += c1 * b.y; rd += vec3(n1.x, 0.0, -n1.y) * b.y; rr += r1 * b.y; }
		if (b.z > 0.02) { lay(rock_c, rock_n, rock_r, q.xy * 0.16, 0.0, c1, n1, r1); n1 = n1 * 2.0 - 1.0; rc += c1 * b.z; rd += vec3(n1.x, -n1.y, 0.0) * b.z; rr += r1 * b.z; }
		float big = texture(rock_c, (abs(wide.x) > abs(wide.z) ? q.zy : q.xy) * 0.037).g;
		rc *= 0.72 + 0.6 * big;
		rc *= vec3(1.55, 1.46, 1.32) * (0.75 + 0.5 * nz.g);                    // warm grey stone, darker in the wet
		float ledge = texture(noise, vec2(wp.y * 0.09 + nz.r * 0.5, 0.3)).g;                  // layers, as stone lies
		rc *= mix(0.82, 1.14, smoothstep(0.35, 0.65, ledge));
		rc = mix(rc, rc * vec3(0.62, 0.78, 0.45), smoothstep(0.45, 0.75, nz.b) * 0.7);
		rc *= mix(0.62, 1.0, smoothstep(0.0, 1.2, abs(wp.y - lagoon.y) + 2.0 * step(28.0, distance(p, lagoon.xz))));
		c = mix(c, rc, rock);
		d = mix(d, rd * 1.5, rock);
		r = mix(r, rr, rock);
		n = normalize(mix(n, wide, 0.6 * rock));                    // the grid of the heights shows less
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
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + d), 0.0)).xyz);
}
