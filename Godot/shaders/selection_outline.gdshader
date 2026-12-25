shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Liseré de sélection : cadre fin et lumineux posé autour de la salle inspectée
// (RoomSelectionOutline dans world_rooms.gd), au-dessus des murs bas pour rester
// lisible en isométrique, de jour comme de nuit. Le léger grossissement le long de
// la normale, le liseré Fresnel et un balayage lent renforcent les arêtes.

uniform vec4 outline_color : source_color = vec4(0.95, 0.78, 0.36, 1.0);
uniform float normal_push : hint_range(0.0, 0.06) = 0.010;
uniform float rim_power : hint_range(0.5, 6.0) = 2.2;
uniform float strength : hint_range(0.0, 1.0) = 0.94;
uniform float pulse_amount : hint_range(0.0, 0.4) = 0.06;
uniform float pulse_speed : hint_range(0.0, 6.0) = 1.75;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.56;
uniform float flow_speed : hint_range(0.0, 2.0) = 0.12;
uniform float flow_amount : hint_range(0.0, 1.0) = 0.26;

varying vec3 world_pos;

void vertex() {
	VERTEX += NORMAL * normal_push;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power);
	float pulse = 1.0 + pulse_amount * sin(TIME * pulse_speed);
	float sweep = pow(0.5 + 0.5 * sin(world_pos.x * 1.35 + world_pos.z * 1.35 - TIME * flow_speed * 6.28318), 4.0);
	float core = 0.70 + 0.30 * rim;
	ALBEDO = outline_color.rgb * (0.96 + sweep * flow_amount + core * 0.14);
	ALPHA = clamp((base_alpha * core + rim * 0.28 + sweep * flow_amount * 0.55) * strength * pulse, 0.0, 1.0) * outline_color.a;
}
