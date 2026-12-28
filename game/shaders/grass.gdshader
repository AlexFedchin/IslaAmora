shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_burley;
#include "lawn.gdshaderinc"
// Blades of grass on the lawns (scripts/lawn.gd). The mesh only says where a blade stands and which point of it this is;
// height, bend, colour and whether it grows here at all are worked out from the island's own pictures.
// VERTEX: the root, NORMAL: where it leans, UV: (side -1..1, up 0..1), UV2: two random numbers
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D room : filter_linear, repeat_disable;        // 1: free, 0: something stands or lies here (dev/audit.gd --what=lawn)
uniform vec4 room_at;                                           // its corner and its size, m
uniform sampler2D noise : filter_linear_mipmap;
uniform sampler2D lawn_c : source_color, filter_linear_mipmap;
uniform vec4 span = vec4(-2.0, -1.0, 10.0, 14.0);               // blades of this kind come between x and y m from the eye and go between z and w
uniform float wide = 0.0035;
uniform float tall = 1.0;
global uniform float wind;
global uniform float wet;
const float SIZE = 512.0;
varying vec3 tone;
varying float up;

float hat(vec2 p) { return textureLod(heights, (p + SIZE * 0.5 + 0.5) / (SIZE + 1.0), 0.0).r; }

void vertex() {
	vec2 p = VERTEX.xz;
	vec2 lean = normalize(NORMAL.xz);
	float t = UV.y;
	float ra = UV2.x;
	float rb = UV2.y;
	float y = hat(p);
	float far = distance(CAMERA_POSITION_WORLD, vec3(p.x, y, p.y));
	float a = mix(span.x, span.y, rb);
	float b = mix(span.z, span.w, rb);
	float near = smoothstep(a - 0.5, a + 0.5, far) * (1.0 - smoothstep(b - 0.5, b + 0.5, far));
	vec4 m = textureLod(mask, (p + SIZE * 0.5 + 0.25) / (SIZE + 0.5), 0.0);
	float free = textureLod(room, (p - room_at.xy) / room_at.zw, 0.0).r;
	tone = vec3(0.0);
	up = 0.0;
	if (near * free < 0.01 || m.g < 0.1) {           // not here: nothing more to work out
		VERTEX = vec3(p.x, y - 1.0, p.y);
	} else {
		float e = 0.6;
		vec3 gn = normalize(vec3(hat(p - vec2(e, 0)) - hat(p + vec2(e, 0)), 2.0 * e, hat(p - vec2(0, e)) - hat(p + vec2(0, e))));
		vec3 nz = textureLod(noise, p * 0.013, 0.0).rgb;
		float fine = textureLod(noise, p * 0.11, 0.0).r - 0.5;
		float lush = textureLod(noise, p * 0.047, 0.0).b;
		// the same lines as in ground.gdshader
		float grow = smoothstep(0.35, 0.65, m.g + fine * 0.4) * (1.0 - smoothstep(0.32, 0.55, m.b + fine * 0.35)) * (1.0 - smoothstep(0.35, 0.65, m.r + fine * 0.35)) * smoothstep(0.72, 0.82, gn.y);
		grow *= free;
		float here = smoothstep(ra * 0.7, ra * 0.7 + 0.3, grow);
		here *= near;
		float h = mix(0.050, 0.105, ra * ra * 0.6 + rb * 0.4) * mix(0.75, 1.55, smoothstep(0.30, 0.72, lush)) * tall * here;
		float gust = sin(TIME * 0.7 + p.x * 0.06 + p.y * 0.05) * 0.5 + 0.7;
		vec2 sway = vec2(sin(TIME * 1.6 + p.x * 0.9 + p.y * 0.6), cos(TIME * 1.3 + p.y * 0.8 + ra * 2.0) * 0.6) * 0.16 * gust * wind;
		vec2 out_ = lean * mix(0.15, 0.85, rb) + sway;
		vec2 side = vec2(-lean.y, lean.x);
		vec3 at = vec3(p.x, y - 0.006, p.y);
		at.xz += out_ * h * t * t + side * UV.x * wide * (1.0 - t * t) * step(0.001, here) * mix(0.8, 1.3, ra);
		at.y += h * t * (1.0 - 0.22 * t * dot(out_, out_));
		VERTEX = at;
		vec3 face = normalize(vec3(lean.x, 0.55, lean.y));
		NORMAL = normalize(mix(face, gn, 0.62) + vec3(side.x, 0.0, side.y) * UV.x * 0.25);
		tone = textureLod(lawn_c, p * 0.55, 5.0).rgb * lawn_tone(p, nz, lush);
		tone *= mix(vec3(0.84, 0.90, 0.80), vec3(1.16, 1.10, 1.02), fract(ra * 7.3 + rb * 3.1));
		tone = mix(tone, tone * vec3(1.55, 1.18, 0.75), step(0.95, fract(ra * 13.7 + rb * 5.3)));        // a dry one now and then
		up = t;
	}
}

void fragment() {
	vec3 c = tone * mix(vec3(0.62, 0.67, 0.66), vec3(1.72, 1.74, 1.80), smoothstep(0.0, 0.85, up));          // dark between the roots, light at the tips
	ALBEDO = c;
	ROUGHNESS = mix(0.72, 0.38, wet);
	SPECULAR = 0.18;
	AO = mix(0.55, 1.0, up);
	BACKLIGHT = c * vec3(0.70, 0.80, 0.30) * up;
}
