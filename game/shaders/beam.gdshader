shader_type spatial;
// The lighthouse: a turning beam (a cone along -Z), or the halo round the lamp.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.6);
uniform float power = 1.0;
uniform bool halo = false;
global uniform float night;
varying float far;

void vertex() {
	far = min(UV.y * 2.0, 1.0);      // the side of a CylinderMesh uses the upper half
	if (halo) {
		vec4 c = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
		c.xyz += normalize(-c.xyz) * 3.0;
		c.xy += VERTEX.xy;
		POSITION = PROJECTION_MATRIX * c;
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	float a;
	if (halo) {
		float r = length(UV - 0.5) * 2.0;
		a = pow(clamp(1.0 - r, 0.0, 1.0), 4.5) * 1.3;
	} else {
		float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
		a = pow(edge, 2.4) * pow(1.0 - far, 1.7) * 0.42;
	}
	ALBEDO = tint * a * power * night;
	ALPHA = 1.0;
}
