// The colour of the lawn at a place, without the single blades: the ground and the blades on it share it, so that nobody sees where the blades end.
vec3 lawn_tone(vec2 p, vec3 nz, float lush) {
	vec3 t = vec3(0.66, 0.82, 0.50) * mix(vec3(1.10, 0.98, 0.72), vec3(0.94, 1.02, 1.12), smoothstep(0.30, 0.70, nz.g));      // drier here, lusher there
	return t * (0.90 + 0.22 * lush) * (0.72 + nz.r * 0.62);                        // old and young patches
}
