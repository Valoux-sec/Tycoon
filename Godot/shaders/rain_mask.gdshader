shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Gouttes de pluie fines masquées à l'intérieur des pièces : une texture de masque
// (générée par weather_system.gd) couvre l'emprise du monde, blanc = extérieur,
// noir = emprise des pièces intérieures. Le fragment est abandonné dans les pièces.

uniform vec4 rain_color : source_color = vec4(0.70, 0.84, 1.0, 0.44);
uniform vec4 rain_glint : source_color = vec4(0.88, 0.95, 1.0, 1.0);
uniform float alpha_mul = 1.0;
uniform sampler2D mask_texture : filter_linear, repeat_disable;
// x min, z min, largeur, profondeur de l'emprise du masque.
uniform vec4 mask_bounds = vec4(-48.5, -26.0, 92.0, 64.0);

float interior_factor(vec2 xz) {
	vec2 uv = (xz - mask_bounds.xy) / mask_bounds.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	// 1 = intérieur masqué, 0 = extérieur.
	return 1.0 - texture(mask_texture, uv).r;
}

void fragment() {
	// Chaque goutte GPUParticles3D a sa propre transformation d'instance : la position
	// monde réelle se lit depuis la position vue du fragment.
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Caméra isométrique fixe : un point (x, y, z) se projette comme le sol
	// (x - y, z + y). On masque la goutte si sa colonne ou son pixel projeté
	// recouvre une pièce intérieure (même en hauteur, sans toit sur la coupe).
	vec2 projected = vec2(world_pos.x - world_pos.y, world_pos.z + world_pos.y);
	float inside = max(interior_factor(world_pos.xz), interior_factor(projected));
	if (inside > 0.45) {
		discard;
	}
	// Les gouttes s'estompent près du sol et dans les zones très basses.
	float height_fade = smoothstep(0.0, 1.15, world_pos.y);
	float variation = 0.88 + 0.12 * sin(world_pos.x * 0.7 + world_pos.z * 0.9 + TIME * 1.7);
	ALBEDO = mix(rain_color.rgb, rain_glint.rgb, 0.16 * variation);
	ALPHA = clamp(rain_color.a * alpha_mul * (0.10 + 0.90 * height_fade) * (1.0 - inside), 0.0, 1.0);
}
