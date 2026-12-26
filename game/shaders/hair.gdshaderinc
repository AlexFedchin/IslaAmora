uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 own : source_color = vec3(0.05, 0.035, 0.028);      // her hair's colour, where the picture has none worth keeping
uniform float even = 0.0;            // 1: her own colour everywhere, 0: the picture's
uniform vec3 shine : source_color = vec3(0.9, 0.75, 0.6);
uniform float cut = 0.48;
uniform float wet = 0.0;
uniform float flat_ = 0.0;           // the cap on the scalp: no strands of its own
uniform vec3 mid = vec3(0.0);        // the middle of her head, in the world
uniform float rounded = 0.0;
varying vec3 along;
varying float shift;
varying float shade_in;

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(fract(sin(i * 127.1) * 43758.5453), fract(sin((i + 1.0) * 127.1) * 43758.5453), f);
}

float strand(vec2 uv, vec3 p, vec3 n, out vec3 al, out float sh, out float sd) {
	// the way the hair runs: where v grows on this card
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	float ux = dFdx(uv.x);
	float uy = dFdy(uv.x);
	vec3 t = py * ux - px * uy;
	al = length(t) > 1e-12 ? normalize(t) : vec3(0.0, 1.0, 0.0);
	al = normalize(al - n * dot(al, n) * 0.6);
	sh = noise1(uv.x * 210.0) - 0.5;
	float a = texture(albedo, uv).a;
	// far away the thin strands would melt into nothing: keep how much they cover
	vec2 sz = vec2(textureSize(albedo, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(uv * sz), dFdx(uv * sz)), dot(dFdy(uv * sz), dFdy(uv * sz)))));
	a = clamp(a * (1.0 + lod * 0.12), 0.0, 1.0);
	sd = mix(1.0, 0.45 + 0.55 * smoothstep(0.1, 0.9, a), 1.0 - flat_);
	return a;
}

vec3 tone(vec2 uv) {
	vec3 c = texture(albedo, uv).rgb * tint.rgb;
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	float s = 0.45 + 1.0 * noise1(uv.x * 330.0) + 0.30 * (noise1(uv.x * 90.0) - 0.5);
	vec3 mine = own * mix(s, 1.0, flat_);
	c = mix(c * mix(vec3(1.0), vec3(s), 0.45), mine, even);
	return c * mix(1.0, 0.5, wet);
}

// Light runs along the strands: a white streak on top, a second one in the hair's colour, and light from behind through the ends.
float streak(vec3 t, vec3 h, float e) {
	float d = dot(t, h);
	return smoothstep(-1.0, 0.0, d) * pow(max(0.0, 1.0 - d * d), e);
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float side = sqrt(max(0.0, 1.0 - pow(dot(along, LIGHT), 2.0)));
	float round_ = clamp(mix(n * 0.6 + 0.4, side, 0.30), 0.0, 1.0);
	DIFFUSE_LIGHT += round_ * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float e = mix(1.0, 2.2, wet);
	float face = clamp(n + 0.35, 0.0, 1.0);
	float s1 = streak(normalize(along + NORMAL * (0.10 + shift * 0.22)), h, 130.0 * e) * 0.05;
	float s2 = streak(normalize(along + NORMAL * (-0.12 + shift * 0.30)), h, 26.0 * e);
	vec3 body = ALBEDO * 2.2 + 0.006;
	float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 5.0) * 0.5;
	SPECULAR_LIGHT += (shine * s1 * (1.0 + wet) + body * s2 * 0.26 + body * through) * face * shade_in * ATTENUATION * LIGHT_COLOR;
}
