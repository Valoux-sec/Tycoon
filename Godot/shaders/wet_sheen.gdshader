shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Pellicule de sol humide sur les allées et parvis : assombrit légèrement et ajoute
// un reflet bleuté qui ondule doucement sous la pluie (hors emprise des pièces).

uniform float wet_mul = 0.0;
uniform float base_alpha = 0.17;
uniform float circular = 0.0;
uniform float phase = 0.0;
uniform vec4 wet_tint : source_color = vec4(0.07, 0.12, 0.18, 1.0);
uniform vec4 sheen_tint : source_color = vec4(0.55, 0.69, 0.86, 1.0);

void fragment() {
	if (wet_mul <= 0.004) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float mask = 1.0;
	if (circular > 0.5) {
		float d = length(p);
		if (d >= 1.0) {
			discard;
		}
		mask = 1.0 - smoothstep(0.86, 1.0, d);
	} else {
		vec2 edge = smoothstep(vec2(0.0), vec2(0.055), UV) * (1.0 - smoothstep(vec2(0.945), vec2(1.0), UV));
		mask = edge.x * edge.y;
	}
	float n = sin((UV.x * 6.5 + UV.y * 3.0) * 3.2 + phase * 6.28318) * sin((UV.x * 2.0 - UV.y * 5.5) * 2.4 - TIME * 0.55);
	float shimmer = smoothstep(0.18, 0.92, n * 0.5 + 0.5);
	float glint = 0.55 + 0.45 * sin(TIME * 1.1 + phase * 9.0 + UV.x * 14.0 - UV.y * 11.0);
	vec3 col = mix(wet_tint.rgb, sheen_tint.rgb, clamp(shimmer * 0.55 + max(glint, 0.0) * 0.08, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(wet_mul * base_alpha * mask * (0.82 + 0.28 * shimmer), 0.0, 0.5);
}
