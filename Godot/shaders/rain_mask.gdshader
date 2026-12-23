shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Gouttes de pluie masquées à l'intérieur des pièces : une texture de masque
// (générée par weather_system.gd) couvre l'emprise du monde, blanc = extérieur,
// noir = emprise des pièces intérieures. Le fragment est abandonné dans le noir.

uniform vec4 rain_color : source_color = vec4(0.62, 0.78, 0.96, 0.55);
uniform float alpha_mul = 1.0;
uniform sampler2D mask_texture : filter_nearest, repeat_disable;
// x min, z min, largeur, profondeur de l'emprise du masque.
uniform vec4 mask_bounds = vec4(-48.5, -26.0, 92.0, 64.0);

bool masked_at(vec2 xz) {
	vec2 uv = (xz - mask_bounds.xy) / mask_bounds.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return false;
	}
	return texture(mask_texture, uv).r < 0.5;
}

void fragment() {
	// Chaque goutte GPUParticles3D a sa propre transformation d'instance : la position
	// monde réelle se lit depuis la position vue du fragment.
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Caméra isométrique fixe : un point (x, y, z) s'affiche au même endroit que le
	// sol (x - y, z + y). On masque la goutte si sa colonne ou son pixel projeté
	// recouvre une pièce intérieure (même en hauteur, sans toit sur la coupe).
	if (masked_at(world_pos.xz) || masked_at(vec2(world_pos.x - world_pos.y, world_pos.z + world_pos.y))) {
		discard;
	}
	ALBEDO = rain_color.rgb;
	ALPHA = rain_color.a * alpha_mul;
}
