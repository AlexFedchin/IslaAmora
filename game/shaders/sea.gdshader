shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_always;
// the open water: swell, breakers that follow the shore, foam, colour by depth
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D waves_a : filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D foam_t : filter_linear_mipmap_anisotropic;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_t : hint_depth_texture, filter_linear, repeat_disable;
uniform vec3 deep : source_color = vec3(0.005, 0.08, 0.13);
uniform vec3 shallow : source_color = vec3(0.05, 0.42, 0.42);
uniform float swell = 1.0;
uniform float light = 1.0;
global uniform float wind;
const float SIZE = 512.0;
uniform vec4 rings[8];      // around whoever is in the water: x, z, how strong, how far off the surface breaks
vec2 ripple(vec2 p) {
	vec2 o = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		if (rings[i].z <= 0.0) continue;
		vec2 d = p - rings[i].xy; float l = length(d) + 0.001;
		if (l > 6.0) continue;
		o += d / l * sin(l * 11.0 - TIME * 5.5 + float(i)) * exp(-l * 0.75) * smoothstep(0.05, 0.35, l) * rings[i].z;
	}
	return o;
}
uniform vec4 stacks[3];     // rocks that stand in deep water: x, z, how far out it foams
varying vec3 wp;
varying float ground;
varying float crest;

float hat(vec2 p) {
	vec2 u = (p + SIZE * 0.5 + 0.5) / (SIZE + 1.0);
	float edge = smoothstep(0.5, 0.42, max(abs(u.x - 0.5), abs(u.y - 0.5)));
	return mix(-26.0, textureLod(heights, u, 0.0).r, edge);
}
vec3 roll(vec2 p, vec2 d, float len, float amp, float speed) {
	float k = TAU / len;
	float f = k * dot(d, p) - TIME * speed * k;
	return vec3(d.x * cos(f) * amp * 0.7, sin(f) * amp, d.y * cos(f) * amp * 0.7);
}

uniform vec3 lull = vec3(0.0);      // around you the swell is low, so that it doesn't wash over your eyes: x, z, how much
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float g = hat(w.xz);
	float depth = clamp(-g, 0.0, 20.0);
	float open = smoothstep(0.3, 6.0, depth) * swell;
	vec3 o = roll(w.xz, normalize(vec2(-0.3, -1.0)), 31.0, 0.30, 4.6) + roll(w.xz, normalize(vec2(0.5, -0.8)), 19.0, 0.16, 3.7)
		+ roll(w.xz, normalize(vec2(-0.9, -0.4)), 11.0, 0.08, 2.9) + roll(w.xz, normalize(vec2(0.8, 0.5)), 6.3, 0.04, 2.2);
	o *= open * mix(1.0, smoothstep(3.0, 14.0, distance(w.xz, lull.xy)) * 0.88 + 0.12, lull.z);
	// the wash: breakers roll up the beach
	float ph = depth * 2.9 + TIME * 0.62 + sin(w.x * 0.06) * 0.9 + sin(w.z * 0.045) * 0.7;
	float br = pow(max(0.0, sin(ph)), 9.0) * mix(1.0, smoothstep(2.0, 9.0, distance(w.xz, lull.xy)), lull.z);
	float zone = smoothstep(2.8, 0.7, depth) * smoothstep(-0.7, 0.35, -g);
	o.y += br * zone * 0.30 * (0.5 + 0.5 * swell);
	o.y += (sin(TIME * 0.62 + sin(w.x * 0.06) * 0.9) * 0.10 + 0.02) * smoothstep(2.0, 0.0, depth);
	crest = br * zone;
	VERTEX += o;
	wp = w + o;
	ground = g;
	NORMAL = vec3(0, 1, 0);
}

void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	float dist = length(VERTEX);
	vec3 n1 = texture(waves_a, p * 0.085 + vec2(0.021, 0.013) * t).rgb * 2.0 - 1.0;
	vec3 n2 = texture(waves_a, p * 0.031 - vec2(0.009, 0.014) * t).rgb * 2.0 - 1.0;
	vec3 n3 = texture(waves_a, p * 0.31 + vec2(-0.03, 0.045) * t).rgb * 2.0 - 1.0;
	vec2 tilt = (n1.xy * 0.55 + n2.xy * 0.7 + n3.xy * 0.3 * smoothstep(40.0, 4.0, dist)) * (0.24 + wind * 0.30) + ripple(p) * 0.20;
	vec3 dx = dFdx(wp), dz = dFdy(wp);
	vec3 gn = normalize(cross(dz, dx)); gn *= sign(gn.y + 1e-5);
	gn = normalize(mix(gn, vec3(0, 1, 0), smoothstep(20.0, 160.0, dist)));
	tilt *= mix(1.0, 0.45, smoothstep(60.0, 500.0, dist));
	vec3 n = normalize(gn + vec3(tilt.x, 0.0, tilt.y));
	bool under = !FRONT_FACING;
	vec3 vn = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = under ? -vn : vn;
	float raw = texture(depth_t, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float through = max(0.0, length(v.xyz / v.w) - length(VERTEX));
	vec2 rim2 = smoothstep(vec2(0.0), vec2(0.22), SCREEN_UV) * smoothstep(vec2(1.0), vec2(0.78), SCREEN_UV);
	vec2 bend = vn.xy - (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xy;      // only what the ripples tilt: still water shows the bottom where it is
	vec2 suv = SCREEN_UV + bend * 0.035 * rim2.x * rim2.y * clamp(through, 0.0, 1.0) * clamp(6.0 / dist, 0.15, 1.0);
	float raw2 = texture(depth_t, suv).r;
	vec4 v2 = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, raw2, 1.0);
	float through2 = length(v2.xyz / v2.w) - length(VERTEX);
	bool over = FRONT_FACING && (INV_VIEW_MATRIX * vec4(v2.xyz / v2.w, 1.0)).y > wp.y + 0.02;       // what stands over the water isn't seen through it
	if (through2 < 0.0 || over) { suv = SCREEN_UV; through2 = through; }
	vec3 bed = textureLod(screen, suv, 0.0).rgb;
	float d = max(0.0, -ground);
	if (under) {
		ALBEDO = vec3(0.0);
		EMISSION = textureLod(screen, SCREEN_UV + vn.xy * 0.09, 1.0).rgb * vec3(0.7, 0.95, 0.95);
		ROUGHNESS = 0.1;
	} else {
		vec3 absorb = exp(-through2 * vec3(0.42, 0.075, 0.062));
		vec3 body = mix(shallow, deep, smoothstep(1.0, 11.0, d)) * light;
		float murk = 1.0 - exp(-through2 * 0.115);
		float down = wp.y - (INV_VIEW_MATRIX * vec4(v2.xyz / v2.w, 1.0)).y;       // of the foot of the rocks out there nothing is seen
		if (through2 == through) down = wp.y - (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).y;
		murk = max(murk, smoothstep(3.0, 8.0, down));
		float glow = clamp(wp.y * 0.5 + 0.2, 0.0, 1.0) * 0.4;                 // light through the crests
		vec3 col = bed * absorb * (1.0 - murk) + body * (murk + glow * 0.3);
		// foam: at the water's edge, on breakers, a little on the open sea
		vec2 fuv = p * 0.23;
		float ft = texture(foam_t, fuv + tilt * 0.12 + vec2(0.01, 0.02) * t).r * texture(foam_t, fuv * 0.47 - vec2(0.013, 0.006) * t).r * 2.4;
		float edge = smoothstep(0.30, 0.0, through2) * smoothstep(1.4, 0.4, d);
		for (int i = 0; i < 3; i++) edge = max(edge, 0.75 * smoothstep(2.4, 0.0, through2) * step(distance(p, stacks[i].xy), stacks[i].z));
		float f = edge * 0.95 + crest * 1.25 + smoothstep(0.55, 0.95, wp.y * swell) * 0.35;
		float trail = smoothstep(2.2, 0.0, d) * 0.16;
		f = smoothstep(0.40, 1.0, f * 0.42 + ft * (f * 1.1 + trail));
		f *= smoothstep(260.0, 90.0, dist);
		float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(vn, normalize(VIEW)), 0.0, 1.0), 5.0);
		EMISSION = col * (1.0 - fres) * (1.0 - f);
		ALBEDO = mix(vec3(0.0), vec3(0.93, 0.96, 0.96), f);
		ROUGHNESS = mix(0.055 + smoothstep(40.0, 600.0, dist) * 0.13, 0.8, f);
		SPECULAR = 0.5;
		ALPHA = smoothstep(0.0, 0.05, through) ;
	}
}
