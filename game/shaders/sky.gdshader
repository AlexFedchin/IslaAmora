shader_type sky;
render_mode use_half_res_pass;
uniform vec3 top : source_color = vec3(0.1, 0.3, 0.7);
uniform vec3 mid : source_color = vec3(0.4, 0.65, 0.9);
uniform vec3 rim : source_color = vec3(0.9, 0.85, 0.75);
uniform vec3 cloud_lit : source_color = vec3(1.0);
uniform vec3 cloud_dark : source_color = vec3(0.5, 0.55, 0.65);
uniform vec3 sun_c : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 sun_at = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_at = vec3(0.3, 0.6, 0.4);
uniform float cover = 0.45;
uniform float stars = 0.0;
uniform float energy = 1.0;
uniform float glow = 1.0;
uniform float shower = 0.0;       // falling stars
uniform float flash = 0.0;        // lightning
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) { p = fract(p * vec3(443.897, 441.423, 437.195)); p += dot(p, p.yzx + 19.19); return fract((p.x + p.y) * p.z); }
float hash1(float n) { return fract(sin(n) * 43758.5453); }

float clouds(vec3 d, out float lit) {
	vec2 uv = d.xz / (d.y + 0.12) * 0.075;
	vec2 t = vec2(0.0011, 0.0004) * TIME;
	float a = texture(noise, uv + t).r * 0.55 + texture(noise, uv * 2.7 + t * 2.1).r * 0.28 + texture(noise, uv * 7.1 + t * 3.0).r * 0.17;
	vec2 s = normalize(sun_at.xz + 0.0001) * 0.012;
	float b = texture(noise, uv + t + s).r * 0.55 + texture(noise, (uv + s) * 2.7 + t * 2.1).r * 0.28 + texture(noise, uv * 7.1 + t * 3.0).r * 0.17;
	lit = clamp(0.55 + (a - b) * 5.0, 0.0, 1.0);
	float edge = 1.0 - cover;
	return smoothstep(edge * 0.62 + 0.18, edge * 0.62 + 0.42, a) * smoothstep(0.0, 0.10, d.y);
}

void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(rim, mid, smoothstep(0.0, 0.16, y));
	c = mix(c, top, smoothstep(0.08, 0.62, y));
	float sd = max(0.0, dot(d, normalize(sun_at)));
	c += sun_c * (pow(sd, 6.0) * 0.12 + pow(sd, 48.0) * 0.30 + pow(sd, 400.0) * 0.6) * glow;
	if (stars > 0.01 && d.y > 0.0) {
		vec3 q = d * 190.0;
		float h = hash(floor(q));
		float s = smoothstep(0.9965, 1.0, h) * smoothstep(0.62, 0.1, length(fract(q) - 0.5));
		s *= 0.65 + 0.35 * sin(TIME * (2.0 + h * 5.0) + h * 900.0);
		vec3 q2 = d * 90.0; float h2 = hash(floor(q2) + 7.0);
		s += 1.6 * smoothstep(0.9988, 1.0, h2) * smoothstep(0.42, 0.0, length(fract(q2) - 0.5));
		float band = exp(-pow(dot(d, normalize(vec3(0.5, 0.35, -0.8))) * 3.6, 2.0));
		float dust = texture(noise, d.xz * 0.9 + d.y * 0.3).r;
		c += (vec3(0.8, 0.88, 1.0) * s * 1.6 + vec3(0.32, 0.30, 0.48) * band * dust * dust * 0.55) * stars * smoothstep(0.0, 0.2, d.y);
		if (shower > 0.01) {
			for (int i = 0; i < 4; i++) {
				float t = TIME * 0.42 + float(i) * 0.37; float k = floor(t) + float(i) * 17.0; float f = fract(t);
				float an = hash1(k * 1.3) * 2.4 + 0.35; float el = 0.45 + hash1(k * 2.1) * 0.7;
				vec3 a = vec3(cos(an) * cos(el), sin(el), sin(an) * cos(el));
				vec3 dir = normalize(vec3(hash1(k * 3.7) - 0.5, -0.55, hash1(k * 5.1) - 0.3));
				vec3 rel = d - normalize(a + dir * f * 0.55);
				float along = dot(rel, dir); float off = length(rel - dir * along);
				c += vec3(0.95, 0.97, 1.0) * shower * 3.0 * smoothstep(0.0035, 0.0, off) * smoothstep(-0.20, 0.0, along) * step(along, 0.0) * smoothstep(0.0, 0.12, f) * smoothstep(0.62, 0.3, f);
			}
		}
		float md = dot(d, normalize(moon_at));
		c += vec3(0.75, 0.82, 1.0) * (pow(max(md, 0.0), 160.0) * 0.16 + pow(max(md, 0.0), 12.0) * 0.03) * stars;
		if (!AT_CUBEMAP_PASS) {
			float disk = smoothstep(0.99955, 0.99968, md);
			float seas = texture(noise, d.xy * 3.3).r;
			c = mix(c, vec3(1.25, 1.22, 1.12) * (0.72 + 0.5 * seas) * 1.6, disk * smoothstep(0.1, 0.6, stars));
		}
	}
	float lit;
	float k = clouds(d, lit);
	vec3 cc = mix(cloud_dark, cloud_lit, lit) + sun_c * pow(sd, 10.0) * 0.5 * glow;
	c = mix(c, cc, k * 0.92);
	c += vec3(0.6, 0.65, 0.85) * flash * (0.4 + k);
	if (!AT_CUBEMAP_PASS) { c += sun_c * smoothstep(0.99985, 0.99993, sd) * 14.0 * glow * (1.0 - k * 0.8); }
	if (d.y < 0.0) { c = mix(c, rim * 0.55, smoothstep(0.0, -0.25, d.y)); }
	COLOR = c * energy;
}
