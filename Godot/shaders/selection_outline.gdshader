shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Liseré de sélection : cadre fin posé autour de la salle inspectée
// (RoomSelectionOutline dans world_rooms.gd), au-dessus des murs bas pour rester
// lisible en isométrique. Le léger grossissement le long de la normale et le liseré
// Fresnel renforcent les arêtes.
uniform vec4 outline_color : source_color = vec4(0.95, 0.78, 0.36, 1.0);
uniform float normal_push : hint_range(0.0, 0.06) = 0.012;
uniform float rim_power : hint_range(0.5, 6.0) = 2.4;
uniform float strength : hint_range(0.0, 1.0) = 0.90;
uniform float pulse_amount : hint_range(0.0, 0.4) = 0.08;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.55;

void vertex() {
	VERTEX += NORMAL * normal_push;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power);
	float pulse = 1.0 + pulse_amount * sin(TIME * 2.4);
	ALBEDO = outline_color.rgb * pulse;
	ALPHA = clamp((base_alpha + rim * 0.45) * strength, 0.0, 1.0) * outline_color.a;
}
