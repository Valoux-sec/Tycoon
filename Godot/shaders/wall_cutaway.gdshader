shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Voile de coupe pour murs/cloisons frontaux : laisse voir l'intérieur tout en
// gardant le tracé de la paroi. Propriété cutaway_fade : 0 = voile léger, 1 = presque effacé.
uniform vec4 wall_color : source_color = vec4(0.84, 0.87, 0.90, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.20;
uniform float rim_opacity : hint_range(0.0, 1.0) = 0.48;
uniform float rim_power : hint_range(0.5, 6.0) = 2.4;
uniform float cutaway_fade : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - clamp(ndv, 0.0, 1.0), rim_power);
	float remain = 1.0 - clamp(cutaway_fade, 0.0, 1.0) * 0.75;
	float alpha = mix(opacity, rim_opacity, rim) * remain * wall_color.a;
	ALBEDO = wall_color.rgb;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
