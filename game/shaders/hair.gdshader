shader_type spatial;
render_mode cull_disabled;
// Hair cards. The solid core of every strand is cut out (it keeps its depth, or the blur behind her would eat it); hair_soft.gdshader draws the ends over it.
#include "hair.gdshaderinc"

void fragment() {
	NORMAL = normalize(mix(NORMAL, normalize(VERTEX - (VIEW_MATRIX * vec4(mid, 1.0)).xyz), rounded));
	vec3 al;
	float sh;
	float sd;
	float a = strand(UV, VERTEX, NORMAL, al, sh, sd);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;      // put up: it runs from her brow to the top, whatever the strip says
	along = normalize(mix(al * sign(dot(al, up) + 1e-4), normalize(up - NORMAL * dot(up, NORMAL) + 1e-4), rounded * 0.85));
	shift = sh;
	shade_in = sd;
	ALBEDO = tone(UV);
	ROUGHNESS = 0.62;
	SPECULAR = 0.24;                     // a little of the sky, or the shaded side is a black hole
	AO = sd;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = mix(cut, 0.93, flat_);
}
