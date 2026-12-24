shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// Quad de la grille de construction : utilisé par GridDebugOverlay (F9) comme fond
// quadrillé anti-aliasé sous les cases d'état. Hors mode debug, le nœud est masqué.
uniform vec4 line_color : source_color = vec4(0.35, 0.88, 1.0, 0.55);
uniform vec4 fill_color : source_color = vec4(0.30, 0.72, 1.0, 1.0);
uniform vec2 cells = vec2(8.0, 8.0);
uniform float line_width_px : hint_range(0.5, 4.0) = 1.1;
uniform float opacity : hint_range(0.0, 1.0) = 0.60;
uniform float fill_opacity : hint_range(0.0, 0.5) = 0.025;
uniform float edge_fade : hint_range(0.01, 0.5) = 0.015;
uniform float border_width : hint_range(0.0, 0.08) = 0.0;

void fragment() {
	vec2 uv = UV;
	vec2 grid_uv = uv * max(cells, vec2(1.0));
	vec2 fw = max(fwidth(grid_uv), vec2(0.0001));
	vec2 to_line = abs(fract(grid_uv - 0.5) - 0.5);
	float dist_px = min(to_line.x / fw.x, to_line.y / fw.y);
	float line = 1.0 - smoothstep(0.0, max(line_width_px * 2.0, 0.5), dist_px);
	float edge_dist = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float edge = smoothstep(0.0, edge_fade, edge_dist);
	float border = 1.0 - smoothstep(0.0, max(border_width, 0.0005), edge_dist);
	float base_a = fill_opacity * edge + (line * opacity + border * 0.35) * mix(0.35, 1.0, edge);
	ALBEDO = mix(fill_color.rgb, line_color.rgb, clamp(line + border, 0.0, 1.0));
	ALPHA = clamp(base_a * line_color.a, 0.0, 1.0);
}
