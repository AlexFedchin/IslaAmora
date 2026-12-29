shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// still water: the pool, the lagoon, the hot spring
uniform sampler2D waves_a : filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_t : hint_depth_texture, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(0.03, 0.42, 0.45);
uniform float murk = 0.12;
uniform float choppy = 0.10;
uniform float light = 1.0;
uniform vec3 splash = vec3(0.0, 0.0, 0.0);   // where water falls in (x, z, radius)
uniform sampler2D foam_t : filter_linear_mipmap;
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
// light that the ripples gather on the bottom
float caustic(vec2 p, float t) {
	vec2 i = p; float c = 1.0;
	for (int n = 0; n < 3; n++) {
		float k = t * (1.0 - 3.5 / float(n + 1));
		i = p + vec2(cos(k - i.x) + sin(k + i.y), sin(k - i.y) + cos(k + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + k) / 0.005), p.y / (cos(i.y + k) / 0.005)));
	}
	return clamp(pow(abs(1.17 - pow(c / 3.0, 1.4)), 8.0), 0.0, 1.6);
}
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	vec3 n1 = texture(waves_a, p * 0.16 + vec2(0.02, 0.012) * TIME).rgb * 2.0 - 1.0;
	vec3 n2 = texture(waves_a, p * 0.23 - vec2(0.013, 0.019) * TIME).rgb * 2.0 - 1.0;
	float near = splash.z > 0.0 ? smoothstep(splash.z * 2.2, 0.0, distance(p, splash.xy)) : 0.0;
	vec2 tilt = (n1.xy + n2.xy) * choppy * (1.0 + near * 5.0) + ripple(p) * 0.22;
	vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
	vec3 vn = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = FRONT_FACING ? vn : -vn;
	float raw = texture(depth_t, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float through = max(0.0, length(v.xyz / v.w) - length(VERTEX));
	vec2 rim2 = smoothstep(vec2(0.0), vec2(0.22), SCREEN_UV) * smoothstep(vec2(1.0), vec2(0.78), SCREEN_UV);
	vec2 bend = vn.xy - (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xy;      // only what the ripples tilt: still water shows the bottom where it is
	vec2 suv = SCREEN_UV + bend * 0.10 * rim2.x * rim2.y * clamp(through, 0.0, 1.0) * clamp(4.0 / length(VERTEX), 0.1, 1.0);
	float raw2 = texture(depth_t, suv).r;
	vec4 v2 = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, raw2, 1.0);
	float t2 = length(v2.xyz / v2.w) - length(VERTEX);
	vec3 at2 = (INV_VIEW_MATRIX * vec4(v2.xyz / v2.w, 1.0)).xyz;
	bool above = FRONT_FACING && at2.y > wp.y - 0.01;      // what stands over the water isn't seen through it
	if (t2 < 0.0 || above) { suv = SCREEN_UV; t2 = through; at2 = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz; }
	float deep = max(0.0, wp.y - at2.y);
	float shore = FRONT_FACING ? smoothstep(0.0, 0.09, wp.y - (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).y) : 1.0;       // it ends softly where the ground comes up
	vec3 bed = textureLod(screen, suv, 0.0).rgb;
	if (FRONT_FACING) {
		vec2 cp = mod(at2.xz * 2.1 + vn.xy * 0.4, TAU) - 250.0;
		bed *= 1.0 + caustic(cp, TIME * 0.42) * light * smoothstep(0.05, 0.5, deep) * exp(-deep * 0.35) * smoothstep(40.0, 12.0, length(VERTEX)) * 0.9;
	}
	vec3 col = mix(bed * exp(-t2 * vec3(0.30, 0.05, 0.04)), tint * light, 1.0 - exp(-t2 * murk));
	float f = near * smoothstep(0.35, 0.8, texture(foam_t, p * 0.5 + vec2(0.05, 0.03) * TIME).r + near * 0.4);
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 5.0);
	ALBEDO = vec3(0.9) * f;
	col = mix(textureLod(screen, SCREEN_UV, 0.0).rgb, col, shore);
	f *= shore;
	EMISSION = col * (1.0 - fres * shore) * (1.0 - f);
	SPECULAR = 0.5 * shore;
	ROUGHNESS = mix(0.04, 0.8, f);
}
