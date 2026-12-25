shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Fantôme de placement : teinte translucide lisible + contour Fresnel discret.
// La couleur est pilotée par GridPlacementPreview (vert doux = valide, rouge doux = refus).
uniform vec4 base_color : source_color = vec4(0.24, 1.0, 0.45, 0.38);
uniform vec4 outline_color : source_color = vec4(0.45, 1.0, 0.62, 0.95);
uniform float outline_power : hint_range(0.5, 6.0) = 2.2;
uniform float outline_strength : hint_range(0.0, 1.0) = 0.85;
uniform float pulse_amount : hint_range(0.0, 0.5) = 0.10;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.6;
uniform bool module_preview = false;

void fragment() {
	// Garder la silhouette et les détails des meubles composés de plusieurs volumes.
	if (module_preview && !FRONT_FACING) {
		discard;
	}
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, outline_power);
	float pulse = 1.0 + pulse_amount * sin(TIME * pulse_speed);
	float rim_weight = clamp(rim * pulse, 0.0, 1.0);
	ALBEDO = mix(base_color.rgb, outline_color.rgb, clamp(rim * 1.35, 0.0, 1.0));
	ALPHA = clamp(base_color.a + rim_weight * outline_strength, 0.0, 0.95);
	if (module_preview) {
		float scan = smoothstep(0.84, 1.0, sin(FRAGCOORD.y * 1.05 - TIME * 3.0));
		ALBEDO = mix(ALBEDO, outline_color.rgb, 0.5 * scan);
		ALPHA = min(0.88, ALPHA + 0.1 * scan);
	}
}
