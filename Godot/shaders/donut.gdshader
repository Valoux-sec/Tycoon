shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fill_color : source_color = vec4(0.35, 0.9, 0.62, 1.0);
uniform vec4 bg_color : source_color = vec4(0.32, 0.41, 0.53, 1.0);
uniform float radius = 0.70;
uniform float thickness = 0.23;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = abs(length(p) - radius) - thickness * 0.5;
	float aa = max(fwidth(d) * 0.55, 0.001);
	// Midi en haut, sens horaire. Un liseré sombre détache la piste des sols clairs.
	float frac = fract(atan(p.x, -p.y) / TAU + 1.0);
	vec4 col = frac < progress ? fill_color : bg_color;
	ALBEDO = mix(col.rgb, vec3(0.004, 0.011, 0.028), smoothstep(-aa, aa, d));
	ALPHA = col.a * (1.0 - smoothstep(0.09 - aa, 0.09 + aa, d));
}
