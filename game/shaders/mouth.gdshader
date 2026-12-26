shader_type spatial;
// Teeth, tongue and the inside of the mouth. The lips' shadow is far too fine for the sun's shadow map, which leaves blocky patches of sun
// in there, so hardly any direct sun gets in; the rest is the light around her, warmed by the lips.
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sun = 0.10;
uniform float wet = 0.35;

void fragment() {
	ALBEDO = texture(albedo, UV).rgb * tint.rgb * COLOR.rgb;           // COLOR: how deep in the mouth (Woman._mouth)
	ROUGHNESS = 0.4;
	SPECULAR = wet * COLOR.r;
}

void light() {
	float n = clamp(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0, 1.0);
	DIFFUSE_LIGHT += n * ATTENUATION * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? sun : 0.6);
}
