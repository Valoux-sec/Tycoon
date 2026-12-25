shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Lueur animée des portiques, seuils et guides de passage entre pièces.
// `boost` est animé par Tween à l'ouverture d'un passage ou au déblocage d'une pièce.

uniform vec4 glow_color : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.15;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.72;
uniform float pulse_speed : hint_range(0.0, 8.0) = 1.65;
uniform float pulse_amount : hint_range(0.0, 0.8) = 0.14;
uniform float flow_speed : hint_range(0.0, 4.0) = 0.18;
uniform float flow_amount : hint_range(0.0, 1.0) = 0.30;
uniform float phase = 0.0;
uniform float boost : hint_range(0.0, 3.0) = 0.0;

void fragment() {
	float wave = pow(0.5 + 0.5 * sin((UV.x + UV.y) * 6.28318 - TIME * flow_speed * 6.28318 + phase), 3.0);
	float pulse = 1.0 + pulse_amount * sin(TIME * pulse_speed + phase);
	float energy = intensity * (0.88 + flow_amount * wave + boost * 0.55);
	ALBEDO = glow_color.rgb * energy;
	ALPHA = clamp(base_alpha * pulse * (1.0 + boost * 0.55) * glow_color.a, 0.0, 1.0);
}
