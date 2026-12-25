shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Flaques d'eau procédurales sur les surfaces extérieures : contour organique,
// reflet de ciel stylisé et ondulations concentriques animées par TIME.

uniform float wet_mul = 0.0;
uniform float phase = 0.0;
uniform float shape_seed = 0.0;
uniform float base_alpha = 0.56;
uniform vec4 water_color : source_color = vec4(0.10, 0.17, 0.25, 1.0);
uniform vec4 sky_color : source_color = vec4(0.56, 0.72, 0.90, 1.0);

void fragment() {
	if (wet_mul <= 0.004) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(p);
	float ang = atan(p.y, p.x);
	// Contour irrégulier mais doux, propre à chaque flaque.
	float wobble = 1.0 + 0.10 * sin(ang * 3.0 + shape_seed * 6.28318) + 0.06 * sin(ang * 5.0 - shape_seed * 9.7) + 0.035 * sin(ang * 2.0 + shape_seed * 15.1);
	float edge = 1.0 - smoothstep(wobble * 0.76, wobble, dist);
	if (edge <= 0.004) {
		discard;
	}
	// Deux trains d'ondes lents + scintillement de reflet.
	float ripple = sin(dist * 17.0 - TIME * 2.8 + sin((UV.x + UV.y) * 8.0 + phase * 6.28318) * 1.35);
	ripple = smoothstep(0.42, 1.0, ripple) * (1.0 - smoothstep(0.18, 0.95, dist));
	float shimmer = 0.5 + 0.5 * sin(TIME * 0.55 + phase * 6.28318 + UV.x * 5.0 - UV.y * 3.0);
	float center_light = clamp(0.30 + 0.28 * shimmer + 0.20 * (1.0 - dist), 0.0, 1.0);
	vec3 col = mix(water_color.rgb, sky_color.rgb, center_light);
	col = mix(col, vec3(0.82, 0.91, 1.0), ripple * 0.32);
	// Liseré clair très fin sur la rive de la flaque.
	float rim = smoothstep(0.60, 0.92, edge) * (1.0 - smoothstep(0.92, 1.0, edge));
	col += vec3(0.16, 0.22, 0.28) * rim;
	ALBEDO = col;
	ALPHA = clamp(edge * wet_mul * (base_alpha + ripple * 0.18 + rim * 0.10), 0.0, 0.86);
}
