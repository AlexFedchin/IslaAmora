shader_type spatial;
// An eye: the picture's iris a little larger, the pupil wider, and the white in the shade of the lids (without that shade it stares).
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool two = false;              // both eyes in one picture, side by side
uniform vec2 middle = vec2(0.5);       // of the iris; with `two`, of the left one
uniform float iris = 0.125;            // radius in the picture
uniform float pupil = 0.40;            // its share of the iris in the picture,
uniform float wide = 0.50;             // and how large it should be
uniform float grow = 1.08;
uniform vec3 colour : source_color = vec3(1.0);     // for an iris painted in grey
uniform float white = 0.80;
uniform float shine = 0.5;

void fragment() {
	vec2 c = middle;
	if (two && UV.x > 0.5) c.x = 1.0 - c.x;
	vec2 d = (UV - c) / (iris * grow);
	float r = length(d);
	float in_iris = 1.0 - smoothstep(0.94, 1.04, r);
	float to = r < wide ? r / wide * pupil : pupil + (r - wide) / (1.0 - wide) * (1.0 - pupil);
	to = r < 1.0 ? to : r;
	vec2 at = c + (r > 0.0001 ? d / r : vec2(0.0)) * to * iris * (r < 1.0 ? 1.0 : mix(1.0, grow, smoothstep(1.0, 1.5, r)));
	vec3 a = texture(albedo, at).rgb;
	vec3 ir = a * colour * 1.12;
	float grey = dot(a, vec3(0.3, 0.55, 0.15));
	vec3 sc = mix(vec3(grey), a, 0.75) * vec3(1.0, 0.97, 0.95) * white;
	sc *= mix(1.0, 0.52, smoothstep(1.1, 2.6, r));                       // darker towards the corners
	vec3 o = mix(sc, ir, in_iris);
	o *= mix(1.0, 0.55, smoothstep(0.25, 1.15, d.y));                     // the upper lid and the lashes
	o *= mix(1.0, 0.72, smoothstep(0.80, 0.98, r) * (1.0 - smoothstep(1.0, 1.12, r)));       // a soft dark edge
	ALBEDO = o;
	ROUGHNESS = 0.08;
	SPECULAR = shine;
}
