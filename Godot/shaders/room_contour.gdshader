shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Contour lumineux au sol d'une pièce débloquée : liseré discret, balayage lent
// autour de la pièce et intensification quand la pièce est inspectée (`focus`).

uniform vec4 contour_color : source_color = vec4(0.40, 0.82, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 0.92;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.40;
uniform float focus : hint_range(0.0, 1.5) = 0.0;
uniform float pulse_speed : hint_range(0.0, 6.0) = 1.30;
uniform float pulse_amount : hint_range(0.0, 0.6) = 0.10;
uniform float wave_speed : hint_range(0.0, 2.0) = 0.16;
uniform float wave_amount : hint_range(0.0, 1.0) = 0.42;
uniform vec2 center = vec2(0.0, 0.0);
uniform float phase = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 rel = world_pos.xz - center;
	float ang = atan(rel.y, rel.x);
	// Deux passages de lumière par tour pour garder un rythme calme et symétrique.
	float sweep = pow(0.5 + 0.5 * cos(ang * 2.0 - TIME * wave_speed * 6.28318 + phase), 5.0);
	float pulse = 1.0 + pulse_amount * sin(TIME * pulse_speed + phase);
	float energy = intensity * (0.82 + wave_amount * sweep + focus * 0.38);
	ALBEDO = contour_color.rgb * energy;
	ALPHA = clamp((base_alpha * pulse + sweep * 0.19 * wave_amount + focus * 0.22) * contour_color.a, 0.0, 1.0);
}
