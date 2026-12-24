shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// Surbrillance de survol / sélection : léger grossissement le long de la normale
// (pas de z-fighting) et liseré Fresnel sobre, sans modifier le matériau d'origine.
uniform vec4 outline_color : source_color = vec4(0.95, 0.78, 0.36, 1.0);
uniform float normal_push : hint_range(0.0, 0.06) = 0.012;
uniform float rim_power : hint_range(0.5, 6.0) = 2.4;
uniform float strength : hint_range(0.0, 1.0) = 0.75;
uniform float pulse_amount : hint_range(0.0, 0.4) = 0.08;

void vertex() {
	VERTEX += NORMAL * normal_push;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power);
	float pulse = 1.0 + pulse_amount * sin(TIME * 2.4);
	ALBEDO = outline_color.rgb * pulse;
	ALPHA = clamp((rim * 0.90 + 0.06) * strength, 0.0, 1.0);
}
