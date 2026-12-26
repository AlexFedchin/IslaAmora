// A picture without visible repeats (after Inigo Quilez): the ground is divided by a soft noise into patches, each takes the picture
// from another place, and where two meet the brighter grains win, so that the seam runs between stones and blades.
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;

struct Wild { vec2 a; vec2 b; float f; vec2 dx; vec2 dy; };

Wild wild_at(vec2 uv, float size) {          // size: patches per picture; small is large patches
	Wild w;
	float l = textureLod(patches, uv * size, 0.0).r * 14.0;
	float i = floor(l);
	w.f = l - i;
	w.a = uv + sin(vec2(3.0, 7.0) * i) * 0.5 + 0.13 * i;
	w.b = uv + sin(vec2(3.0, 7.0) * (i + 1.0)) * 0.5 + 0.13 * (i + 1.0);
	w.dx = dFdx(uv);
	w.dy = dFdy(uv);
	return w;
}

vec3 wild_c(sampler2D t, inout Wild w) {      // the colour, and where exactly the seam runs
	vec3 a = textureGrad(t, w.a, w.dx, w.dy).rgb;
	vec3 b = textureGrad(t, w.b, w.dx, w.dy).rgb;
	w.f = smoothstep(0.25, 0.75, w.f - 0.7 * dot(a - b, vec3(0.5)));
	return mix(a, b, w.f);
}

vec3 wild_n(sampler2D t, Wild w) {
	return mix(textureGrad(t, w.a, w.dx, w.dy).rgb, textureGrad(t, w.b, w.dx, w.dy).rgb, w.f);
}
