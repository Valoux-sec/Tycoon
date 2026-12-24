extends "res://scripts/world_shell.gd"
## Pièces (coques, marquages au sol, décor sparse), comptoirs et mobilier acheté.

# ───────────────────────────── Pièces, sols et marquages ─────────────────────────────

func _sync_rooms(force: bool = false) -> void:
	if force:
		floor_markings.clear()
		for id in room_nodes.keys():
			if is_instance_valid(room_nodes[id]):
				# Retiré de l'arbre avant la libération différée : le nœud reconstruit garde son nom « Room_<id> ».
				rooms_root.remove_child(room_nodes[id])
				room_nodes[id].queue_free()
		room_nodes.clear()
	for room in game.c.rooms:
		if str(room.id) == "main_workshop":
			continue
		if room_nodes.has(room.id):
			continue
		var node := _build_room_node(room)
		rooms_root.add_child(node)
		room_nodes[room.id] = node

const LOCKED_BASE := Color(0.30, 0.33, 0.37)
const LOCKED_DECK := Color(0.77, 0.79, 0.79)
const LOCKED_DECK_LOT := Color(0.34, 0.37, 0.41)
const LOCKED_CURB := Color(0.48, 0.52, 0.56)
const LOCKED_GLASS := Color(0.74, 0.86, 0.90, 0.20)

func _flat_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, mat_override: Material = null, node_name: String = "", rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	## Boîte décorative sans ombre portée (marquages, panneaux, sols plats).
	var mi := PropFactory.box(parent, size, pos, color, rot_deg, mat_override, node_name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _room_look_for(room: Dictionary) -> Dictionary:
	## Fusionne le thème de salle de content.gd avec des valeurs par défaut sûres.
	var floor_col: Color = room.get("floor", Color(0.23, 0.27, 0.33))
	var accent: Color = room.get("accent", COL_ACCENT)
	var raw: Variant = room.get("look", {})
	var look: Dictionary = raw if raw is Dictionary else {}
	return {
		"style": str(look.get("style", "room")),
		"floor": floor_col,
		"floor_alt": look.get("floor_alt", floor_col.lightened(0.08)),
		"wall": look.get("wall", floor_col.lightened(0.35)),
		"trim": look.get("trim", accent),
		"light": look.get("light", Color(1.0, 0.90, 0.76)),
		"light_energy": float(look.get("light_energy", 0.62)),
		"accent": accent,
	}

func _build_locked_room_shell(root: Node3D, accent: Color, _room_id: String = "", is_lot: bool = false) -> void:
	## État verrouillé sobre et diégétique : dalle bornée 14 × 8 m, bordure basse,
	## potelets d'angle, vitrage dépoli bas côté nord (intérieur) et petit panneau
	## de chantier sans texte. Remplace le cube de murs plein.
	var soft_accent := accent.lerp(Color(0.56, 0.68, 0.72), 0.40)
	var deck_col := LOCKED_DECK_LOT if is_lot else LOCKED_DECK
	_flat_box(root, Vector3(13.9, 0.12, 7.9), Vector3(0, -0.04, 0), LOCKED_BASE, null, "LockedBase")
	_flat_box(root, Vector3(13.5, 0.10, 7.5), Vector3(0, 0.056, 0), deck_col, null, "LockedDeck")
	for sz in [-1.0, 1.0]:
		_flat_box(root, Vector3(13.9, 0.14, 0.16), Vector3(0, 0.176, float(sz) * 3.87), LOCKED_CURB, null, "LockedCurbH")
	for sx in [-1.0, 1.0]:
		_flat_box(root, Vector3(0.16, 0.14, 7.9), Vector3(float(sx) * 6.87, 0.176, 0), LOCKED_CURB, null, "LockedCurbV")
	_flat_box(root, Vector3(13.5, 0.035, 0.045), Vector3(0, 0.146, -3.77), soft_accent, null, "LockedCurbAccent")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px := float(sx) * 6.78
			var pz := float(sz) * 3.78
			PropFactory.box(root, Vector3(0.14, 0.62, 0.14), Vector3(px, 0.37, pz), LOCKED_BASE, Vector3.ZERO, null, "LockedPost")
			PropFactory.box(root, Vector3(0.18, 0.09, 0.18), Vector3(px, 0.71, pz), soft_accent, Vector3.ZERO, null, "LockedPostCap")
	if not is_lot:
		var glass_mat := PropFactory.mat(LOCKED_GLASS, 0.0, 0.12)
		for i in 3:
			PropFactory.box(root, Vector3(3.35, 1.05, 0.045), Vector3(-4.1 + float(i) * 4.1, 0.70, 3.68), Color.WHITE, Vector3.ZERO, glass_mat, "LockedGlass_%d" % i)
		for gx in [-6.02, -2.05, 2.05, 6.02]:
			PropFactory.box(root, Vector3(0.08, 1.18, 0.08), Vector3(gx, 0.70, 3.68), LOCKED_CURB, Vector3.ZERO, null, "LockedGlassPost")
		PropFactory.box(root, Vector3(12.15, 0.07, 0.09), Vector3(0, 1.28, 3.68), LOCKED_CURB, Vector3.ZERO, null, "LockedGlassRail")
	# Panneau de chantier diégétique (bandes et lignes, aucun texte 3D).
	var sign_x := -5.45
	var sign_z := -2.90
	PropFactory.box(root, Vector3(0.06, 1.12, 0.06), Vector3(sign_x - 0.38, 0.67, sign_z), LOCKED_BASE, Vector3.ZERO, null, "LockedSignPostA")
	PropFactory.box(root, Vector3(0.06, 1.12, 0.06), Vector3(sign_x + 0.38, 0.67, sign_z), LOCKED_BASE, Vector3.ZERO, null, "LockedSignPostB")
	PropFactory.box(root, Vector3(1.02, 0.62, 0.07), Vector3(sign_x, 1.14, sign_z), Color(0.88, 0.90, 0.89), Vector3.ZERO, null, "LockedSignBoard")
	PropFactory.box(root, Vector3(0.72, 0.10, 0.075), Vector3(sign_x, 1.27, sign_z - 0.005), soft_accent, Vector3.ZERO, null, "LockedSignBand")
	PropFactory.box(root, Vector3(0.54, 0.055, 0.075), Vector3(sign_x - 0.04, 1.09, sign_z - 0.005), LOCKED_CURB, Vector3.ZERO, null, "LockedSignLineA")
	PropFactory.box(root, Vector3(0.38, 0.055, 0.075), Vector3(sign_x - 0.12, 0.97, sign_z - 0.005), LOCKED_CURB, Vector3.ZERO, null, "LockedSignLineB")

func _build_room_node(room: Dictionary) -> Node3D:
	var root := Node3D.new()
	var rid := str(room.id)
	root.name = "Room_" + rid
	root.position = Vector3(room.pos.x, 0.0, room.pos.y)
	var unlocked: bool = game.unlocked_rooms.has(room.id)
	var had_state: bool = _room_lock_state.has(rid)
	var was_unlocked: bool = bool(_room_lock_state.get(rid, false))
	_room_lock_state[rid] = unlocked
	var accent: Color = room.accent
	var exterior: bool = bool(room.exterior)
	var look := _room_look_for(room)
	var unlock_now := unlocked and had_state and not was_unlocked
	if not unlocked:
		# Salle verrouillée sobre : dalle bornée + marquage diégétique, sans coque APK.
		_build_locked_room_shell(root, accent, rid, exterior)
		_build_locked_floor_marking(root, room, 0.110, exterior)
		if unlock_now:
			_arm_unlock_fx(root)
		return root
	if exterior:
		_build_lot_slab(root, rid, accent, true, look)
		if unlock_now:
			_arm_unlock_fx(root)
		return root
	# Coque Sculta commune teintée par salle + traitement architectural propre.
	_build_interior_shell(root, look)
	_build_room_architecture(root, rid, look, accent)
	_add_room_lighting(root, look, accent, rid)
	_add_sparse_room_decor(root, rid, accent)
	var owned: Dictionary = game.room_items.get(room.id, {})
	for item in game.room_build_items(room.id):
		if not owned.has(item.id):
			continue
		var prop := _create_room_item_prop(item)
		prop.position = Vector3(item.local.x, 0.12, item.local.y)
		root.add_child(prop)
	# La boutique principale (coque shop) garde ses propres tapis et son enseigne ;
	# le marquage au sol ne s'applique qu'aux pièces annexes débloquées.
	_build_room_floor_marking(root, room, accent, 0.135)
	if unlock_now:
		_arm_unlock_fx(root)
	return root

func _build_interior_shell(root: Node3D, look: Dictionary) -> void:
	## Coque de salle unifiée (Sculta room_shell) teintée avec le thème de la salle,
	## repli procédural identique à room_shell.sculta si le GLB manque.
	var floor_col: Color = look.get("floor", Color(0.23, 0.27, 0.33))
	var floor_alt: Color = look.get("floor_alt", floor_col.lightened(0.08))
	var wall_col: Color = look.get("wall", floor_col.lightened(0.35))
	var trim: Color = look.get("trim", look.get("accent", COL_ACCENT))
	var shell: Node3D = SC.raw("room_shell")
	if shell != null:
		shell.name = "RoomShell"
		root.add_child(shell)
		SC.apply_palette(shell, {
			"floor_base": {"color": floor_col.darkened(0.55), "roughness": 0.85},
			"floor_a": {"color": floor_col, "metallic": 0.0, "roughness": 0.50},
			"floor_b": {"color": floor_alt, "metallic": 0.0, "roughness": 0.50},
			"accent": {"color": trim.darkened(0.12), "roughness": 0.50},
			"accent_band": {"color": trim.darkened(0.04), "roughness": 0.50},
			"wall": {"color": wall_col, "roughness": 0.82},
			"wall_dark": {"color": wall_col.darkened(0.28), "roughness": 0.84},
		})
		return
	# Repli procédural : emprise stricte 14 × 8, plinthe, dalle, damier 8 × 4,
	# bordures d'accent, murs bas, plinthe murale et bandeau.
	var shell_wall_dark := wall_col.darkened(0.30)
	_flat_box(root, Vector3(13.9, 0.10, 7.9), Vector3(0, -0.05, 0), shell_wall_dark, null, "ShellBase")
	_flat_box(root, Vector3(13.9, 0.103, 7.9), Vector3(0, 0.0515, 0), floor_col.darkened(0.55), null, "ShellFloorBase")
	var tile_a_mat := PropFactory.mat(floor_col, 0.0, 0.50)
	var tile_b_mat := PropFactory.mat(floor_alt, 0.0, 0.50)
	for ix in 8:
		for iz in 4:
			var tx := -5.95 + float(ix) * 1.70
			var tz := -2.85 + float(iz) * 1.90
			var is_a := (ix + iz) % 2 == 0
			_flat_box(root, Vector3(1.56, 0.016, 1.76), Vector3(tx, 0.111, tz), Color.WHITE, tile_a_mat if is_a else tile_b_mat, "ShellTile")
	for sx in [-6.765, 6.765]:
		_flat_box(root, Vector3(0.07, 0.020, 7.46), Vector3(sx, 0.113, 0), trim.darkened(0.10), null, "ShellFloorTrimV")
	_flat_box(root, Vector3(13.46, 0.020, 0.07), Vector3(0, 0.113, -3.765), trim.darkened(0.10), null, "ShellFloorTrimH")
	_flat_box(root, Vector3(14.0, 1.536, 0.20), Vector3(0, 0.871, 3.90), wall_col, null, "ShellWallNorth")
	_flat_box(root, Vector3(13.6, 0.22, 0.07), Vector3(0, 0.213, 3.765), shell_wall_dark, null, "ShellBaseboard")
	_flat_box(root, Vector3(14.0, 0.18, 0.12), Vector3(0, 1.549, 3.74), trim.darkened(0.05), null, "ShellBand")
	for sx in [-6.90, 6.90]:
		_flat_box(root, Vector3(0.20, 0.72, 7.60), Vector3(sx, 0.463, 0), wall_col, null, "ShellWallSide")
	_flat_box(root, Vector3(14.0, 0.24, 0.20), Vector3(0, 0.223, -3.90), wall_col, null, "ShellWallFront")
	for sx in [-6.88, 6.88]:
		_flat_box(root, Vector3(0.24, 0.10, 7.60), Vector3(sx, 0.873, 0), trim.darkened(0.05), null, "ShellSideCap")

func _add_room_lighting(root: Node3D, look: Dictionary, accent: Color, _rid: String) -> void:
	## Lumière principale par pièce + appoint d'accent maîtrisé (showroom, labos).
	var light_col: Color = look.get("light", Color(1.0, 0.90, 0.76))
	var l := OmniLight3D.new()
	l.name = "RoomLight"
	l.position = Vector3(0, 2.9, 0.2)
	l.light_color = light_col.lerp(accent.lightened(0.20), 0.15)
	l.light_energy = float(look.get("light_energy", 0.62))
	l.omni_range = 10.0
	l.shadow_enabled = false
	root.add_child(l)
	var trim: Color = look.get("trim", accent)
	var accent_positions: Array = []
	match str(look.get("style", "")):
		"showroom":
			accent_positions = [Vector3(-3.9, 2.15, 2.1), Vector3(3.9, 2.15, 2.1)]
		"laboratory":
			accent_positions = [Vector3(3.4, 2.0, 2.7)]
		"premium_lab":
			accent_positions = [Vector3(3.4, 2.0, 2.7)]
	for i in accent_positions.size():
		var al := OmniLight3D.new()
		al.name = "RoomAccentLight_%d" % i
		al.position = accent_positions[i]
		al.light_color = trim.lightened(0.18)
		al.light_energy = 0.20
		al.omni_range = 4.8
		al.omni_attenuation = 1.4
		al.shadow_enabled = false
		root.add_child(al)

func _arm_unlock_fx(root: Node3D) -> void:
	## Déclenche l'animation de déblocage quand le nœud entre réellement dans l'arbre.
	root.tree_entered.connect(_start_unlock_fx.bind(root), CONNECT_ONE_SHOT)

static var _unlock_dust_mesh: QuadMesh
static var _unlock_dust_mat: StandardMaterial3D

func _start_unlock_fx(root: Node3D) -> void:
	## Transition courte et sobre : léger overshoot d'échelle + poussière douce.
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	root.scale = Vector3(0.975, 0.93, 0.975)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3(1.018, 1.022, 1.018), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(root, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var dust := CPUParticles3D.new()
	dust.name = "UnlockDust"
	dust.one_shot = true
	dust.amount = 20
	dust.lifetime = 0.55
	dust.explosiveness = 0.92
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(5.4, 0.05, 2.8)
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 55.0
	dust.gravity = Vector3(0, -0.4, 0)
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.9
	dust.scale_amount_min = 0.08
	dust.scale_amount_max = 0.22
	dust.color = Color(0.86, 0.88, 0.86, 0.55)
	if _unlock_dust_mesh == null:
		_unlock_dust_mesh = QuadMesh.new()
		_unlock_dust_mesh.size = Vector2(0.16, 0.16)
		_unlock_dust_mat = StandardMaterial3D.new()
		_unlock_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_unlock_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_unlock_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_unlock_dust_mat.albedo_color = Color(0.88, 0.90, 0.88, 0.55)
		_unlock_dust_mat.disable_receive_shadows = true
		_unlock_dust_mesh.material = _unlock_dust_mat
	dust.mesh = _unlock_dust_mesh
	dust.position = Vector3(0, 0.22, 0)
	root.add_child(dust)
	dust.emitting = true
	var clean := root.create_tween()
	clean.tween_interval(1.0)
	clean.tween_callback(dust.queue_free)

func _build_locked_floor_marking(root: Node3D, room: Dictionary, floor_y: float, is_lot: bool, apk_shell: bool = false) -> void:
	## Pièce non débloquée façon PET : sol teinté bleu nuit translucide, panneau turquoise
	## à coins blancs et pictogramme blanc de la pièce (aucun texte 3D). Tout le gabarit est
	## exprimé en cases de la grille invisible et multiplié par cell_size (1 m actuellement) :
	## tapis 13 × 7 cases (12,8 × 6,8 pour les parcelles), halo 7 × 5, panneau 6 × 4 centré sur
	## le nœud de la pièce, plaque 2 × 2 centrée en (0, +1) case, coins aux angles du panneau,
	## pixels et taches de 0,5 case aux centres de cases. Seuls les décalages verticaux de
	## superposition restent en mètres. Sur l'Accueil avec coque APK, tout le marquage décale
	## de 3 cases à gauche, hors du muret du comptoir. Le marquage reste sous le nom
	## LockedFloorMarking (hors `floor_markings`, réservé aux pièces débloquées et à leurs
	## coins d'inspection).
	var rid := str(room.get("id", ""))
	if rid == "":
		return
	var cell := 1.0
	if grid_config != null:
		cell = grid_config.sanitized_cell_size()
	var marking := Node3D.new()
	marking.name = "LockedFloorMarking"
	root.add_child(marking)
	var y := floor_y
	var half_w := (6.4 if is_lot else 6.5) * cell
	var half_d := (3.4 if is_lot else 3.5) * cell
	var mat := _make_floor_plane(marking, Vector2(half_w * 2.0, half_d * 2.0), Vector3(0, y, 0), Color(0.085, 0.16, 0.26, 0.68), "LockedFloorMat")
	var mat_override := mat.material_override as StandardMaterial3D
	if mat_override != null:
		mat_override.render_priority = 1
	var cx := 0.0
	if rid == "reception" and apk_shell:
		# Ancien décalage lié à la coque APK de l'Accueil, conservé pour compatibilité
		# du gabarit de marquage (la coque est désormais Sculta room_shell).
		cx = float(RECEPTION_MARKING_OFFSET_CELLS) * cell
	_make_floor_rounded_rect(marking, 7.0 * cell, 5.0 * cell, 0.95 * cell, Vector3(cx, y + 0.006, 0.0), Color(0.50, 0.70, 0.72, 0.14), "LockedFloorHalo", 2)
	_make_floor_rounded_rect(marking, 6.0 * cell, 4.0 * cell, 0.62 * cell, Vector3(cx, y + 0.012, 0.0), Color(0.24, 0.44, 0.47, 0.58), "LockedFloorPanel", 3)
	# Petits pixels clairs aux centres des cases autour du panneau.
	var pixel_mat := _floor_gfx_material(Color(0.94, 0.98, 0.98, 0.78))
	pixel_mat.render_priority = 4
	var pixels := [[-4.5, 0.5, 0.30], [3.5, -0.5, 0.24], [-2.5, 2.5, 0.22], [2.5, 2.5, 0.26], [1.5, -2.5, 0.20], [-1.5, -2.5, 0.24]]
	for raw_px in pixels:
		var px: Array = raw_px
		_make_floor_plane(marking, Vector2(float(px[2]) * cell, float(px[2]) * cell), Vector3(float(px[0]) * cell, y + 0.016, float(px[1]) * cell), Color.WHITE, "LockedFloorPixel", pixel_mat)
	var green_mat := _floor_gfx_material(Color(0.52, 0.76, 0.68, 0.48))
	green_mat.render_priority = 4
	for gx in [-1.5, 1.5]:
		_make_floor_plane(marking, Vector2(0.5 * cell, 0.5 * cell), Vector3(cx + float(gx) * cell, y + 0.015, 1.5 * cell), Color.WHITE, "LockedFloorPatch", green_mat)
	# Coins blancs aux angles du panneau (nœuds de la grille).
	var frame := Node3D.new()
	frame.name = "LockedCornerFrame"
	marking.add_child(frame)
	var corner_col := Color(0.97, 1.0, 1.0, 0.94)
	var corner_mat := _floor_gfx_material(corner_col)
	corner_mat.render_priority = 4
	var hx := 3.0 * cell
	var hz := 2.0 * cell
	var arm := 0.70 * cell
	var thick := 0.11 * cell
	var fy := y + 0.020
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px := cx + float(sx) * hx
			var pz := float(sz) * hz
			_make_floor_box(frame, Vector3(arm, 0.02, thick), Vector3(px - float(sx) * (arm * 0.5 - thick * 0.5), fy, pz), corner_col, corner_mat)
			_make_floor_box(frame, Vector3(thick, 0.02, arm), Vector3(px, fy, pz - float(sz) * (arm * 0.5 - thick * 0.5)), corner_col, corner_mat)
	# Pictogramme blanc de la pièce, grand, sur une plaque 2 × 2 cases.
	var icon_tex: Texture2D = APK.icon_texture(APK.room_icon_key(rid))
	var icon_pos := Vector3(cx, y + 0.024, 1.0 * cell)
	_make_floor_rounded_rect(marking, 2.0 * cell, 2.0 * cell, 0.42 * cell, Vector3(cx, y + 0.018, 1.0 * cell), Color(0.42, 0.66, 0.66, 0.50), "LockedFloorPictoPlate", 4)
	_make_floor_picto(marking, icon_tex, icon_pos, 1.6 * cell, Vector3(-90, 180, 0), 5, "LockedFloorPicto")

func _build_room_floor_marking(root: Node3D, room: Dictionary, accent: Color, floor_y: float = 0.135) -> void:
	## Marquage au sol façon Prison Empire Tycoon : tapis translucide teinté, bordure blanche
	## et pictogramme de la pièce (aucun texte 3D). Les coins blancs s'allument quand la
	## pièce est inspectée (panneau ouvert).
	var rid := str(room.get("id", ""))
	if rid == "":
		return
	var marking := Node3D.new()
	marking.name = "FloorMarking"
	root.add_child(marking)
	var y := floor_y
	var mat_z := -0.20
	var tint := accent.darkened(0.38).lerp(Color(0.06, 0.17, 0.22), 0.35)
	var mat_w := 9.44
	var mat_h := 4.76
	_make_floor_plane(marking, Vector2(mat_w, mat_h), Vector3(0, y, mat_z), Color(tint.r, tint.g, tint.b, 0.70), "FloorMat")
	# Bordure blanche en 4 bandes (pas de film blanc superposé au tapis), matériau partagé.
	var border_col := Color(0.96, 0.99, 1.0, 0.95)
	var border_mat := _floor_gfx_material(border_col)
	border_mat.render_priority = 1
	var bw := 0.16
	for sz in [-1.0, 1.0]:
		_make_floor_plane(marking, Vector2(mat_w + bw * 2.0, bw), Vector3(0, y + 0.004, mat_z + sz * (mat_h * 0.5 + bw * 0.5)), border_col, "FloorMatBorderH", border_mat)
	for sx in [-1.0, 1.0]:
		_make_floor_plane(marking, Vector2(bw, mat_h), Vector3(sx * (mat_w * 0.5 + bw * 0.5), y + 0.004, mat_z), border_col, "FloorMatBorderV", border_mat)
	# Position du pictogramme sur la zone de sol dégagée de la pièce :
	# l'accueil a son tapis de décor côté gauche, les autres pièces côté avant.
	var picto_local := Vector2(0.6, 1.45)
	if rid == "reception":
		picto_local = Vector2(-3.3, 0.9)
	var icon_tex: Texture2D = APK.icon_texture(APK.room_icon_key(rid))
	var picto_pos := Vector3(picto_local.x, y + 0.015, picto_local.y)
	_make_floor_picto(marking, icon_tex, picto_pos, 0.85, Vector3(-90, 90, 0), 2, "FloorPicto")
	var frame := Node3D.new()
	frame.name = "FocusFrame"
	frame.visible = _focus_room_id == rid
	marking.add_child(frame)
	var cx := picto_local.x
	var cz := picto_local.y
	var half := 0.62
	var arm := 0.38
	var thick := 0.07
	var col := Color(0.97, 1.0, 1.0, 0.92)
	var frame_mat := _floor_gfx_material(col)
	frame_mat.render_priority = 2
	var by := y + 0.022
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = cx + sx * half
			var pz: float = cz + sz * half
			_make_floor_box(frame, Vector3(arm, 0.02, thick), Vector3(px - sx * (arm * 0.5 - thick * 0.5), by, pz), col, frame_mat)
			_make_floor_box(frame, Vector3(thick, 0.02, arm), Vector3(px, by, pz - sz * (arm * 0.5 - thick * 0.5)), col, frame_mat)
	floor_markings[rid] = marking

func _set_floor_focus(focused_id: String) -> void:
	## Affiche les coins blancs du marquage au sol de la pièce inspectée uniquement.
	for rid in floor_markings.keys():
		var marking = floor_markings[rid]
		if marking == null or not is_instance_valid(marking):
			continue
		var frame := (marking as Node).get_node_or_null("FocusFrame") as Node3D
		if frame != null:
			frame.visible = str(rid) == focused_id

func _floor_paint(root: Node3D, w: float, d: float, x: float, z: float, color: Color, node_name: String = "") -> MeshInstance3D:
	return _flat_box(root, Vector3(w, 0.007, d), Vector3(x, 0.122, z), color, null, node_name)

func _floor_digit(root: Node3D, digit: int, center: Vector2, w: float, h: float, color: Color, prefix: String, y: float = 0.128) -> void:
	## Chiffre peint au sol en sept segments (numérotation lisible des places).
	var segs: Array = []
	match digit:
		0: segs = ["a", "b", "c", "d", "e", "f"]
		1: segs = ["b", "c"]
		2: segs = ["a", "b", "g", "e", "d"]
		3: segs = ["a", "b", "g", "c", "d"]
		4: segs = ["f", "g", "b", "c"]
		5: segs = ["a", "f", "g", "c", "d"]
		6: segs = ["a", "f", "g", "e", "c", "d"]
		7: segs = ["a", "b", "c"]
		8: segs = ["a", "b", "c", "d", "e", "f", "g"]
		_: segs = ["a", "b", "c", "d", "f", "g"]
	var th := minf(w, h) * 0.14
	var hw := (w - th) * 0.5
	var vlen := h * 0.42
	var voff := h * 0.25
	var top := center.y + h * 0.47
	var bottom := center.y - h * 0.47
	for s in segs:
		var label := "%s_%s" % [prefix, str(s)]
		match str(s):
			"a": _flat_box(root, Vector3(w - th, 0.007, th), Vector3(center.x, y, top), color, null, label)
			"g": _flat_box(root, Vector3(w - th, 0.007, th), Vector3(center.x, y, center.y), color, null, label)
			"d": _flat_box(root, Vector3(w - th, 0.007, th), Vector3(center.x, y, bottom), color, null, label)
			# La caméra isométrique regarde vers +Z : +X apparaît à gauche. On inverse donc
			# les côtés des segments pour que les numéros se lisent à l'endroit.
			"f": _flat_box(root, Vector3(th, 0.007, vlen), Vector3(center.x + hw, y, center.y + voff), color, null, label)
			"b": _flat_box(root, Vector3(th, 0.007, vlen), Vector3(center.x - hw, y, center.y + voff), color, null, label)
			"e": _flat_box(root, Vector3(th, 0.007, vlen), Vector3(center.x + hw, y, center.y - voff), color, null, label)
			"c": _flat_box(root, Vector3(th, 0.007, vlen), Vector3(center.x - hw, y, center.y - voff), color, null, label)

func _add_floor_chevrons(root: Node3D, start: Vector3, dir: Vector3, count: int, color: Color, prefix: String, spacing: float = 0.58, y: float = 0.125) -> void:
	## Flèches peintes au sol (liaison lisible livraison → réserve, entrée parking).
	var d2 := Vector2(dir.x, dir.z)
	if d2.length() < 0.001:
		return
	d2 = d2.normalized()
	var perp := Vector2(-d2.y, d2.x)
	var ang := rad_to_deg(atan2(d2.y, d2.x))
	for i in count:
		var base := Vector2(start.x, start.z) + d2 * (float(i) * spacing)
		var tip := base + d2 * 0.24
		for side in [-1.0, 1.0]:
			var mid := tip - d2 * 0.22 + perp * (float(side) * 0.16)
			_flat_box(root, Vector3(0.48, 0.007, 0.085), Vector3(mid.x, y, mid.y), color, null, "%s_%d_%d" % [prefix, i, 0 if float(side) < 0.0 else 1], Vector3(0, ang + float(side) * 38.0, 0))

func _add_lot_lamp(root: Node3D, x: float, z: float, accent: Color, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = Vector3(x, 0.11, z)
	root.add_child(holder)
	var metal := Color(0.20, 0.23, 0.27)
	PropFactory.cyl(holder, 0.14, 0.17, 0.12, Vector3(0, 0.06, 0), metal, Vector3.ZERO, null, 10, "LampBase")
	PropFactory.cyl(holder, 0.035, 0.05, 2.75, Vector3(0, 1.435, 0), metal, Vector3.ZERO, null, 8, "LampPole")
	PropFactory.box(holder, Vector3(0.10, 0.08, 0.72), Vector3(0.0, 2.82, -0.28), metal, Vector3.ZERO, null, "LampArm")
	PropFactory.box(holder, Vector3(0.26, 0.08, 0.38), Vector3(0.0, 2.79, -0.62), Color(0.30, 0.33, 0.36), Vector3.ZERO, null, "LampHead")
	var glow := PropFactory.mat(Color(1.0, 0.88, 0.62), 1.1, 0.4)
	_flat_box(holder, Vector3(0.20, 0.035, 0.30), Vector3(0.0, 2.742, -0.62), Color(1.0, 0.88, 0.62), glow, "LampGlow")
	_flat_box(holder, Vector3(0.045, 2.30, 0.02), Vector3(0.0, 1.35, -0.045), accent, null, "LampAccentStripe")

func _add_lot_planter(root: Node3D, x: float, z: float, w: float, d: float, leaf: Color, variant: int, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = Vector3(x, 0.11, z)
	root.add_child(holder)
	PropFactory.box(holder, Vector3(w, 0.30, d), Vector3(0, 0.15, 0), Color(0.56, 0.58, 0.58), Vector3.ZERO, null, "PlanterBox")
	PropFactory.box(holder, Vector3(w + 0.06, 0.06, d + 0.06), Vector3(0, 0.285, 0), Color(0.66, 0.68, 0.67), Vector3.ZERO, null, "PlanterRim")
	var bush_name := "plant_bushDetailed" if w >= d else "plant_bushLarge"
	var filled := _place_kenney_fit(holder, "nature", bush_name, w * 0.95, d * 0.95, 0.72, float(variant) * 35.0, Vector3(0, 0.29, 0)) != null
	if not filled:
		var p := _make_potted_plant(leaf, 0.62, variant)
		p.position = Vector3(0, 0.27, 0)
		holder.add_child(p)

func _make_delivery_pallet(root: Node3D, pos: Vector3, yaw_deg: float, variant: int, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var wood := Color(0.60, 0.47, 0.32)
	var wood_dark := Color(0.48, 0.37, 0.25)
	PropFactory.box(holder, Vector3(0.95, 0.08, 0.78), Vector3(0, 0.04, 0), wood_dark, Vector3.ZERO, null, "PalletBase")
	for sx in [-0.36, 0.0, 0.36]:
		PropFactory.box(holder, Vector3(0.08, 0.11, 0.76), Vector3(float(sx), 0.145, 0), wood, Vector3.ZERO, null, "PalletBeam")
	PropFactory.box(holder, Vector3(0.98, 0.04, 0.80), Vector3(0, 0.215, 0), wood, Vector3.ZERO, null, "PalletDeck")
	var c0 := Color(0.68, 0.55, 0.38)
	var c1 := Color(0.62, 0.50, 0.35)
	var c2 := Color(0.72, 0.60, 0.43)
	if variant == 0:
		PropFactory.box(holder, Vector3(0.70, 0.48, 0.58), Vector3(-0.04, 0.475, 0.0), c0, Vector3.ZERO, null, "PalletCartonA")
		PropFactory.box(holder, Vector3(0.42, 0.32, 0.42), Vector3(0.22, 0.875, -0.02), c1, Vector3(0, 12, 0), null, "PalletCartonB")
		_flat_box(holder, Vector3(0.72, 0.05, 0.60), Vector3(-0.04, 0.475, 0.0), Color(0.86, 0.82, 0.70), null, "PalletTapeA")
	else:
		PropFactory.box(holder, Vector3(0.46, 0.38, 0.56), Vector3(-0.20, 0.425, 0.0), c2, Vector3.ZERO, null, "PalletCartonA")
		PropFactory.box(holder, Vector3(0.42, 0.34, 0.54), Vector3(0.26, 0.405, 0.02), c1, Vector3(0, -6, 0), null, "PalletCartonB")
		PropFactory.box(holder, Vector3(0.34, 0.26, 0.40), Vector3(0.02, 0.745, -0.02), c0, Vector3(0, 8, 0), null, "PalletCartonC")

func _add_dock_cone(root: Node3D, pos: Vector3, color: Color, idx: int) -> void:
	PropFactory.box(root, Vector3(0.34, 0.04, 0.34), pos + Vector3(0, 0.02, 0), Color(0.16, 0.17, 0.19), Vector3.ZERO, null, "DockConeBase_%d" % idx)
	PropFactory.cyl(root, 0.05, 0.14, 0.48, pos + Vector3(0, 0.28, 0), color, Vector3.ZERO, null, 10, "DockCone_%d" % idx)
	PropFactory.cyl(root, 0.095, 0.11, 0.07, pos + Vector3(0, 0.28, 0), Color(0.92, 0.93, 0.93), Vector3.ZERO, null, 10, "DockConeBand_%d" % idx)

func _build_parking_visitor(root: Node3D, look: Dictionary) -> void:
	## Parking 1 (visiteur) : trois places à gauche, passage piéton marqué à droite,
	## plots d'arrêt, numérotation 1–3, deux lampadaires et deux jardinières.
	var accent: Color = look.get("trim", Color(0.92, 0.86, 0.70))
	var white := Color(0.90, 0.92, 0.93)
	var bounds := [-3.55, -1.18, 1.18, 3.55]
	for i in 4:
		_flat_box(root, Vector3(5.70, 0.012, 0.10), Vector3(-3.58, 0.116, float(bounds[i])), white, null, "LotStallLine_%d" % i)
	_flat_box(root, Vector3(0.10, 0.012, 7.25), Vector3(-0.70, 0.116, 0.0), white, null, "LotCenterLine")
	_flat_box(root, Vector3(0.38, 0.018, 7.3), Vector3(-6.40, 0.117, 0.0), Color(0.95, 0.74, 0.30), null, "LotYellowBand")
	var centers := [-2.365, 0.0, 2.365]
	for i in 3:
		var cz := float(centers[i])
		PropFactory.box(root, Vector3(0.22, 0.11, 1.12), Vector3(-5.90, 0.165, cz), Color(0.70, 0.72, 0.72), Vector3.ZERO, null, "LotWheelStop_%d" % i)
		_flat_box(root, Vector3(0.16, 0.012, 0.50), Vector3(-5.90, 0.226, cz), Color(0.95, 0.78, 0.36), null, "LotWheelStopMark_%d" % i)
		_floor_digit(root, i + 1, Vector2(-1.35, cz), 0.34, 0.62, white, "LotBayDigit_%d" % (i + 1))
	for i in 5:
		_flat_box(root, Vector3(0.46, 0.012, 6.5), Vector3(1.45 + float(i) * 0.72, 0.116, 0.0), white, null, "LotCrosswalk_%d" % i)
	_add_floor_chevrons(root, Vector3(5.15, 0.0, 1.9), Vector3(0.0, 0.0, -1.0), 3, accent, "LotEntryChevron", 0.58, 0.124)
	_add_lot_planter(root, 0.35, -3.15, 0.85, 0.85, Color(0.26, 0.62, 0.38), 0, "LotPlanterA")
	_add_lot_planter(root, 0.35, 3.15, 0.85, 0.85, Color(0.26, 0.62, 0.38), 1, "LotPlanterB")
	_add_lot_lamp(root, 5.85, -3.05, accent, "LotLampA")
	_add_lot_lamp(root, 5.85, 3.05, accent, "LotLampB")

func _build_parking_extension(root: Node3D, look: Dictionary) -> void:
	## Parking 2 (extension) : places à droite, ombrière sur la dernière, place PMR bleue,
	## haie en jardinières à gauche, numérotation 4–6 et une teinte d'accent distincte.
	var accent: Color = look.get("trim", Color(0.56, 0.82, 0.74))
	var white := Color(0.90, 0.92, 0.93)
	var bounds := [-3.55, -1.18, 1.18, 3.55]
	for i in 4:
		_flat_box(root, Vector3(5.70, 0.012, 0.10), Vector3(3.58, 0.116, float(bounds[i])), white, null, "LotStallLine_%d" % i)
	_flat_box(root, Vector3(0.10, 0.012, 7.25), Vector3(0.70, 0.116, 0.0), white, null, "LotCenterLine")
	_flat_box(root, Vector3(0.34, 0.018, 7.3), Vector3(6.40, 0.117, 0.0), accent.darkened(0.12), null, "LotTrimBand")
	# Place PMR (n°4) : fond bleu sobre + pictogramme fauteuil blanc.
	_flat_box(root, Vector3(4.9, 0.008, 1.92), Vector3(3.55, 0.116, -2.365), Color(0.20, 0.43, 0.70), null, "LotAccessibleBay")
	var wcol := Color(0.94, 0.96, 0.97)
	PropFactory.cyl(root, 0.25, 0.25, 0.008, Vector3(2.52, 0.123, -2.55), wcol, Vector3.ZERO, null, 18, "LotAccessibleWheel")
	PropFactory.cyl(root, 0.15, 0.15, 0.010, Vector3(2.52, 0.124, -2.55), Color(0.20, 0.43, 0.70), Vector3.ZERO, null, 18, "LotAccessibleHub")
	_flat_box(root, Vector3(0.08, 0.008, 0.42), Vector3(2.78, 0.123, -2.38), wcol, null, "LotAccessibleSeat")
	_flat_box(root, Vector3(0.08, 0.008, 0.26), Vector3(2.92, 0.123, -2.19), wcol, null, "LotAccessibleBack")
	_flat_box(root, Vector3(0.24, 0.008, 0.07), Vector3(2.42, 0.123, -2.17), wcol, null, "LotAccessibleFoot")
	# Plots d'arrêt des places 5 et 6, numérotation 4–6.
	for i in 2:
		var cz := 0.0 if i == 0 else 2.365
		PropFactory.box(root, Vector3(0.22, 0.11, 1.12), Vector3(5.92, 0.165, cz), Color(0.70, 0.72, 0.72), Vector3.ZERO, null, "LotWheelStop_%d" % i)
		_flat_box(root, Vector3(0.16, 0.012, 0.50), Vector3(5.92, 0.226, cz), Color(0.95, 0.78, 0.36), null, "LotWheelStopMark_%d" % i)
	for i in 3:
		_floor_digit(root, i + 4, Vector2(1.35, float([-2.365, 0.0, 2.365][i])), 0.34, 0.62, white, "LotBayDigit_%d" % (i + 4))
	# Ombrière sobre sur la place 6 (z de 1,18 à 3,55).
	var frame_col := Color(0.20, 0.23, 0.26)
	for sx in [0.98, 6.15]:
		for sz in [1.30, 3.42]:
			PropFactory.box(root, Vector3(0.10, 2.35, 0.10), Vector3(float(sx), 1.285, float(sz)), frame_col, Vector3.ZERO, null, "LotCanopyPost")
	PropFactory.box(root, Vector3(5.40, 0.10, 0.12), Vector3(3.56, 2.50, 1.30), frame_col, Vector3.ZERO, null, "LotCanopyBeamS")
	PropFactory.box(root, Vector3(5.40, 0.10, 0.12), Vector3(3.56, 2.50, 3.42), frame_col, Vector3.ZERO, null, "LotCanopyBeamN")
	_flat_box(root, Vector3(5.55, 0.08, 2.35), Vector3(3.56, 2.57, 2.36), accent.darkened(0.38), null, "LotCanopyRoof")
	# Haie en jardinières le long de l'allée ouest + deux lampadaires.
	for i in 3:
		_add_lot_planter(root, -5.85, -2.20 + float(i) * 2.50, 0.72, 1.35, Color(0.25, 0.60, 0.36), i, "LotHedge_%d" % i)
	_add_lot_lamp(root, -5.85, -3.35, accent, "LotLampA")
	_add_lot_lamp(root, -0.10, 3.15, accent, "LotLampB")
	_add_floor_chevrons(root, Vector3(0.15, 0.0, -1.1), Vector3(-1.0, 0.0, 0.0), 2, accent, "LotExitChevron", 0.58, 0.124)

func _build_delivery_lot(root: Node3D, look: Dictionary) -> void:
	## Zone de livraison : quai surélevé, porte sectionnelle, signalétique jaune/noir,
	## palettes et colis procéduraux, liaison peinte vers la réserve (coin nord-est).
	var accent: Color = look.get("trim", Color(0.96, 0.68, 0.24))
	var white := Color(0.88, 0.90, 0.91)
	var dark := Color(0.11, 0.12, 0.14)
	PropFactory.box(root, Vector3(12.6, 0.16, 1.30), Vector3(0.0, 0.19, 3.0), Color(0.62, 0.64, 0.65), Vector3.ZERO, null, "DockPlatform")
	_flat_box(root, Vector3(12.4, 0.018, 0.16), Vector3(0.0, 0.118, 2.32), accent, null, "DockHazardStrip")
	for i in 9:
		_flat_box(root, Vector3(0.55, 0.012, 0.18), Vector3(-5.6 + float(i) * 1.4, 0.129, 2.32), dark, null, "DockHazardHatch_%d" % i, Vector3(0, 28.0, 0))
	# Porte sectionnelle de service sur la façade nord.
	PropFactory.box(root, Vector3(4.25, 2.20, 0.12), Vector3(1.7, 1.37, 3.40), Color(0.40, 0.44, 0.48), Vector3.ZERO, null, "DockRollDoor")
	for i in 5:
		_flat_box(root, Vector3(3.95, 0.045, 0.13), Vector3(1.7, 0.52 + float(i) * 0.42, 3.325), Color(0.28, 0.31, 0.35), null, "DockRollDoorSlat_%d" % i)
	for sx in [-0.50, 3.90]:
		PropFactory.box(root, Vector3(0.16, 2.42, 0.20), Vector3(float(sx), 1.48, 3.36), Color(0.20, 0.23, 0.27), Vector3.ZERO, null, "DockDoorJamb")
	PropFactory.box(root, Vector3(4.72, 0.20, 0.24), Vector3(1.7, 2.68, 3.36), accent, Vector3.ZERO, null, "DockDoorHeader")
	_flat_box(root, Vector3(1.10, 0.09, 0.03), Vector3(1.7, 2.68, 3.225), Color(0.14, 0.16, 0.18), null, "DockDoorHeaderInset")
	var lamp_mat := PropFactory.mat(Color(0.55, 0.88, 0.62), 1.1, 0.35)
	_flat_box(root, Vector3(0.16, 0.16, 0.08), Vector3(4.35, 2.35, 3.30), Color(0.55, 0.88, 0.62), lamp_mat, "DockSignalLight")
	# Palettes, colis et cônes.
	_make_delivery_pallet(root, Vector3(2.15, 0.11, -1.25), 8.0, 0, "DockPalletA")
	_make_delivery_pallet(root, Vector3(4.35, 0.11, -2.15), -12.0, 1, "DockPalletB")
	for i in 3:
		_add_dock_cone(root, Vector3(-0.6 + float(i) * 1.25, 0.11, 1.95), accent, i)
	# Liaison peinte : +X puis +Z vers le coin nord-est, qui touche la réserve.
	_add_floor_chevrons(root, Vector3(2.35, 0.0, 0.45), Vector3(1.0, 0.0, 0.0), 4, accent, "DockLinkX", 0.62, 0.124)
	_add_floor_chevrons(root, Vector3(5.75, 0.0, 0.95), Vector3(0.0, 0.0, 1.0), 4, accent, "DockLinkZ", 0.58, 0.124)
	# Zone de dépose et rive sud.
	_flat_box(root, Vector3(2.6, 0.010, 0.10), Vector3(2.15, 0.118, -2.35), white, null, "DockZoneEdgeN")
	_flat_box(root, Vector3(2.6, 0.010, 0.10), Vector3(2.15, 0.118, -0.35), white, null, "DockZoneEdgeS")
	_flat_box(root, Vector3(0.10, 0.010, 2.0), Vector3(0.85, 0.118, -1.35), white, null, "DockZoneEdgeW")
	_flat_box(root, Vector3(0.10, 0.010, 2.0), Vector3(3.45, 0.118, -1.35), white, null, "DockZoneEdgeE")

func _build_lot_slab(root: Node3D, room_id: String, _accent: Color, unlocked: bool, look: Dictionary = {}) -> float:
	## Parcelles extérieures : parking visiteur, extension de parking ou zone de livraison.
	## Chaque parcelle a sa propre identité (places, marquages, mobilier) et reste dans
	## l'emprise 13,9 × 7,9 m. Renvoie la hauteur de référence (1,92 m).
	var is_parking := room_id.begins_with("parking")
	var base_col := Color(0.22, 0.25, 0.30) if is_parking else Color(0.27, 0.29, 0.32)
	var deck_col := Color(0.33, 0.36, 0.41) if is_parking else Color(0.40, 0.43, 0.46)
	if room_id == "parking_part_2":
		base_col = Color(0.22, 0.26, 0.26)
		deck_col = Color(0.34, 0.37, 0.36)
	_flat_box(root, Vector3(13.9, 0.14, 7.9), Vector3(0, 0.035, 0), base_col.darkened(0.15), null, "LotBase")
	_flat_box(root, Vector3(13.3, 0.03, 7.3), Vector3(0, 0.095, 0), deck_col, null, "LotDeck")
	if not unlocked:
		return 1.92
	if is_parking:
		if room_id == "parking_part_2":
			_build_parking_extension(root, look)
		else:
			_build_parking_visitor(root, look)
	else:
		_build_delivery_lot(root, look)
	return 1.92

func _floor_paint_rot(root: Node3D, w: float, d: float, x: float, z: float, color: Color, node_name: String, angle_deg: float) -> MeshInstance3D:
	return _flat_box(root, Vector3(w, 0.007, d), Vector3(x, 0.122, z), color, null, node_name, Vector3(0, angle_deg, 0))

func _add_wall_panel(root: Node3D, x: float, y: float, w: float, h: float, fill: Color, frame: Color, node_name: String, z: float = 3.69) -> void:
	_flat_box(root, Vector3(w + 0.12, h + 0.12, 0.06), Vector3(x, y, z), frame, null, node_name + "_Frame")
	_flat_box(root, Vector3(w, h, 0.07), Vector3(x, y, z - 0.025), fill, null, node_name)

func _add_wall_screen(root: Node3D, x: float, y: float, w: float, h: float, glow: Color, node_name: String) -> void:
	_flat_box(root, Vector3(w + 0.16, h + 0.16, 0.06), Vector3(x, y, 3.68), Color(0.11, 0.13, 0.16), null, node_name + "_Frame")
	_flat_box(root, Vector3(w, h, 0.075), Vector3(x, y, 3.645), glow, PropFactory.mat(glow, 0.9, 0.3), node_name)

func _make_back_console(root: Node3D, x: float, z: float, w: float, d: float, h: float, body: Color, top: Color, accent: Color, prefix: String) -> void:
	var base_y := 0.12
	PropFactory.box(root, Vector3(w, h - 0.06, d), Vector3(x, base_y + (h - 0.06) * 0.5, z), body, Vector3.ZERO, null, prefix + "_Body")
	PropFactory.box(root, Vector3(w + 0.08, 0.06, d + 0.06), Vector3(x, base_y + h - 0.03, z), top, Vector3.ZERO, null, prefix + "_Top")
	_flat_box(root, Vector3(w * 0.9, 0.035, 0.03), Vector3(x, base_y + h - 0.17, z - d * 0.5 - 0.02), accent, null, prefix + "_Trim")
	var doors := maxi(1, int(round(w / 1.05)))
	for i in doors:
		var dw := w / float(doors) - 0.10
		var dx := x - w * 0.5 + (float(i) + 0.5) * (w / float(doors))
		_flat_box(root, Vector3(dw, h - 0.34, 0.025), Vector3(dx, base_y + (h - 0.06) * 0.48, z - d * 0.5 - 0.014), body.lightened(0.08), null, "%s_Door_%d" % [prefix, i])
		_flat_box(root, Vector3(0.16, 0.035, 0.03), Vector3(dx + dw * 0.32, base_y + h * 0.48, z - d * 0.5 - 0.032), top, null, "%s_Handle_%d" % [prefix, i])

func _make_queue_post(root: Node3D, pos: Vector3, color: Color, idx: int) -> void:
	var metal := Color(0.28, 0.31, 0.35)
	PropFactory.cyl(root, 0.16, 0.19, 0.045, pos + Vector3(0, 0.022, 0), metal, Vector3.ZERO, null, 12, "QueuePostBase_%d" % idx)
	PropFactory.cyl(root, 0.035, 0.042, 0.95, pos + Vector3(0, 0.50, 0), Color(0.50, 0.53, 0.57), Vector3.ZERO, null, 10, "QueuePost_%d" % idx)
	PropFactory.sphere(root, 0.07, pos + Vector3(0, 1.00, 0), color, Vector3.ONE, PropFactory.mat(color, 0.15, 0.4, 0.3), "QueuePostCap_%d" % idx)

func _make_storage_rack(parent: Node3D, center: Vector3, yaw_deg: float, accent: Color, idx: int, rack_w: float = 1.70, rack_d: float = 0.55, rack_h: float = 1.95) -> Node3D:
	## Rayonnage logistique sobre : poteaux acier, niveaux tôle, bacs et cartons.
	var holder := Node3D.new()
	holder.name = "StorageRack_%d" % idx
	holder.position = center
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)
	var frame_col := Color(0.28, 0.33, 0.38)
	var shelf_col := Color(0.62, 0.64, 0.65)
	var hw := rack_w * 0.5
	var hd := rack_d * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(holder, Vector3(0.075, rack_h, 0.075), Vector3(float(sx) * (hw - 0.04), rack_h * 0.5, float(sz) * (hd - 0.04)), frame_col, Vector3.ZERO, null, "RackPost")
	var levels := [0.14, rack_h * 0.44, rack_h * 0.72, rack_h - 0.06]
	for li in levels.size():
		var ly := float(levels[li])
		PropFactory.box(holder, Vector3(rack_w, 0.055, rack_d), Vector3(0, ly, 0), shelf_col if li > 0 else frame_col.lightened(0.15), Vector3.ZERO, null, "RackShelf")
		_flat_box(holder, Vector3(rack_w, 0.03, 0.035), Vector3(0, ly + 0.035, -hd - 0.005), accent, null, "RackBeam")
	var box_col := Color(0.65, 0.54, 0.39)
	var bin_col := Color(0.34, 0.45, 0.52)
	for li in 3:
		var by := float(levels[li + 1]) + 0.03
		var n := 2 + (li + idx) % 2
		for k in n:
			var bw := (rack_w - 0.24) / float(n) * 0.86
			var bx := -hw + 0.12 + (float(k) + 0.5) * ((rack_w - 0.24) / float(n))
			var bh := 0.26 + 0.06 * float((li + k + idx) % 3)
			if (k + li + idx) % 2 == 0:
				PropFactory.box(holder, Vector3(bw, bh, rack_d * 0.62), Vector3(bx, by + bh * 0.5, 0.0), box_col.darkened(0.04 * float(k)), Vector3.ZERO, null, "RackCarton")
			else:
				PropFactory.box(holder, Vector3(bw, bh * 0.72, rack_d * 0.58), Vector3(bx, by + bh * 0.36, 0.0), bin_col.lightened(0.05 * float(k)), Vector3.ZERO, null, "RackBin")
	return holder

func _place_sculta_plant(root: Node3D, pos: Vector3, leaf: Color, sc: float, variant: int) -> void:
	var plant := _make_potted_plant(leaf, sc, variant)
	plant.position = pos
	root.add_child(plant)

func _build_room_architecture(root: Node3D, _rid: String, look: Dictionary, accent: Color) -> void:
	## Traitement architectural propre à chaque salle : panneaux muraux, mobilier fixe,
	## marquages au sol et éclairage indirect. Aucun modèle APK, uniquement Sculta/Kenney/procédural.
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var floor_col: Color = look.get("floor", Color(0.23, 0.27, 0.33))
	var floor_alt: Color = look.get("floor_alt", floor_col.lightened(0.08))
	var style := str(look.get("style", "room"))
	match style:
		"reception":
			var rec_wood := Color(0.52, 0.43, 0.32)
			_add_wall_panel(root, 1.8, 0.98, 5.4, 0.92, rec_wood.darkened(0.12), trim.darkened(0.28), "ReceptionSlatWall")
			for i in 6:
				_flat_box(root, Vector3(0.10, 0.90, 0.03), Vector3(-0.55 + float(i) * 0.94, 0.98, 3.625), rec_wood.lightened(0.08), null, "ReceptionSlat_%d" % i)
			_add_wall_panel(root, 1.8, 1.30, 2.35, 0.42, Color(0.12, 0.18, 0.21), trim.lightened(0.15), "ReceptionSignPlaque", 3.60)
			_flat_box(root, Vector3(1.45, 0.07, 0.03), Vector3(1.8, 1.34, 3.565), trim, PropFactory.mat(trim, 0.7, 0.4), "ReceptionSignGlow")
			_make_back_console(root, 1.8, 3.34, 3.5, 0.52, 0.86, Color(0.18, 0.25, 0.29), Color(0.66, 0.50, 0.32), trim, "ReceptionConsole")
			_floor_paint(root, 1.55, 1.5, 0.0, -2.95, trim.darkened(0.42), "ReceptionEntranceMat")
			_floor_paint(root, 1.25, 1.2, 0.0, -2.95, trim.darkened(0.58), "ReceptionEntranceMatInset")
			for sx in [-1.0, 1.0]:
				_floor_paint(root, 0.10, 4.0, float(sx) * 2.55, -1.15, trim.darkened(0.30), "ReceptionGuideLine")
			_make_queue_post(root, Vector3(-2.7, 0.125, -2.85), trim, 0)
			_make_queue_post(root, Vector3(-0.5, 0.125, -2.85), trim, 1)
			_make_queue_post(root, Vector3(1.7, 0.125, -2.85), trim, 2)
			PropFactory.box(root, Vector3(2.1, 0.035, 0.035), Vector3(-1.6, 1.02, -2.85), Color(0.18, 0.22, 0.27), Vector3.ZERO, null, "QueueRopeA")
			PropFactory.box(root, Vector3(2.1, 0.035, 0.035), Vector3(0.6, 1.02, -2.85), Color(0.18, 0.22, 0.27), Vector3.ZERO, null, "QueueRopeB")
		"showroom":
			_add_wall_panel(root, 0.0, 0.93, 12.4, 1.12, Color(0.20, 0.18, 0.16), trim.darkened(0.18), "ShowroomBackdrop")
			var cats := ["Smartphone", "Console", "TV"]
			for i in 3:
				var nx := -4.1 + float(i) * 4.1
				_add_wall_panel(root, nx, 0.90, 2.85, 0.84, Color(0.10, 0.11, 0.14), trim, "ShowroomNiche_%d" % i, 3.63)
				_flat_box(root, Vector3(2.60, 0.055, 0.20), Vector3(nx, 0.385, 3.49), Color(0.36, 0.31, 0.22), null, "ShowroomNicheShelf_%d" % i)
				_flat_box(root, Vector3(2.35, 0.035, 0.035), Vector3(nx, 1.34, 3.57), trim.lightened(0.15), PropFactory.mat(trim.lightened(0.15), 0.85, 0.35), "ShowroomNicheLight_%d" % i)
				var dev := PropFactory.create_device(str(cats[i]), trim)
				dev.name = "ShowroomExhibit_%d" % i
				dev.scale = Vector3.ONE * (1.65 if i == 0 else (1.35 if i == 1 else 1.25))
				dev.position = Vector3(nx, 0.415, 3.47)
				root.add_child(dev)
			_floor_paint(root, 2.2, 5.0, 0.0, -1.25, Color(0.48, 0.42, 0.30), "ShowroomRunway")
			for sx in [-1.0, 1.0]:
				_floor_paint(root, 0.08, 5.0, float(sx) * 1.14, -1.25, trim.darkened(0.05), "ShowroomRunwayEdge")
			_floor_paint(root, 0.72, 0.72, -5.30, 0.60, trim.darkened(0.35), "ShowroomPlinthBase")
			PropFactory.box(root, Vector3(0.62, 0.82, 0.62), Vector3(-5.30, 0.53, 0.60), Color(0.82, 0.80, 0.74), Vector3.ZERO, null, "ShowroomPlinth")
			var plinth_dev := PropFactory.create_device("Smartwatch", trim)
			plinth_dev.name = "ShowroomPlinthExhibit"
			plinth_dev.scale = Vector3.ONE * 1.7
			plinth_dev.position = Vector3(-5.30, 0.95, 0.60)
			root.add_child(plinth_dev)
		"office":
			var off_wood := Color(0.54, 0.42, 0.30)
			_flat_box(root, Vector3(12.4, 0.52, 0.05), Vector3(0, 0.40, 3.70), off_wood.darkened(0.08), null, "OfficeWainscot")
			_flat_box(root, Vector3(12.4, 0.07, 0.08), Vector3(0, 0.70, 3.67), off_wood.lightened(0.10), null, "OfficeWainscotRail")
			_flat_box(root, Vector3(12.4, 0.06, 0.06), Vector3(0, 0.16, 3.68), wall.darkened(0.22), null, "OfficeBaseboard")
			_add_wall_panel(root, -3.4, 1.22, 2.5, 0.70, Color(0.58, 0.48, 0.34), off_wood.darkened(0.30), "OfficePinBoard", 3.66)
			var paper_cols := [Color(0.84, 0.82, 0.72), Color(0.72, 0.78, 0.82), Color(0.82, 0.74, 0.64), Color(0.75, 0.80, 0.72), Color(0.80, 0.76, 0.82)]
			for i in 5:
				var px := -4.35 + float(i) * 0.46
				var py := 1.22 + (0.07 if i % 2 == 0 else -0.05)
				_flat_box(root, Vector3(0.33, 0.40, 0.022), Vector3(px, py, 3.612), paper_cols[i], null, "OfficePaper_%d" % i, Vector3(0, 0, -4.0 + float(i % 3) * 4.0))
			_add_wall_panel(root, 3.3, 1.12, 2.9, 0.84, Color(0.17, 0.20, 0.23), off_wood.darkened(0.32), "OfficeWindow", 3.66)
			var office_glass := PropFactory.mat(Color(0.56, 0.70, 0.80), 0.22, 0.12)
			for i in 2:
				_flat_box(root, Vector3(1.30, 0.68, 0.03), Vector3(2.66 + float(i) * 1.30, 1.12, 3.61), Color.WHITE, office_glass, "OfficeWindowPane_%d" % i)
			_flat_box(root, Vector3(0.05, 0.74, 0.05), Vector3(3.31, 1.12, 3.58), Color(0.16, 0.18, 0.20), null, "OfficeWindowMullion")
			_flat_box(root, Vector3(2.72, 0.045, 0.05), Vector3(3.3, 1.12, 3.58), Color(0.16, 0.18, 0.20), null, "OfficeWindowBar")
			_make_back_console(root, 0.8, 3.36, 2.6, 0.50, 0.78, off_wood.darkened(0.18), off_wood.lightened(0.12), trim, "OfficeCredenza")
			for i in 4:
				PropFactory.box(root, Vector3(0.16, 0.26, 0.22), Vector3(0.10 + float(i) * 0.22, 1.03, 3.36), Color(0.24, 0.34, 0.42).lightened(0.04 * float(i)), Vector3.ZERO, null, "OfficeFolder_%d" % i)
			_floor_paint(root, 5.6, 0.10, 0.0, -3.25, trim.darkened(0.35), "OfficeFloorLineS")
		"laboratory":
			var tech_white := Color(0.80, 0.84, 0.86)
			for i in 3:
				_add_wall_panel(root, -4.0 + float(i) * 4.0, 1.08, 3.65, 0.78, wall.lightened(0.16), wall.darkened(0.28), "LabWallPanel_%d" % i, 3.69)
			_flat_box(root, Vector3(12.4, 0.06, 0.05), Vector3(0, 1.52, 3.65), trim.darkened(0.05), PropFactory.mat(trim.darkened(0.05), 0.55, 0.4), "LabAccentStrip")
			for i in 8:
				_flat_box(root, Vector3(0.08, 0.05, 0.04), Vector3(-5.6 + float(i) * 1.6, 1.52, 3.62), trim.lightened(0.22), PropFactory.mat(trim.lightened(0.22), 0.8, 0.35), "LabAccentSegment_%d" % i)
			var lab_glass := PropFactory.mat(Color(0.68, 0.82, 0.88, 0.26), 0.0, 0.10)
			for i in 2:
				var cx := 2.55 + float(i) * 2.2
				_flat_box(root, Vector3(2.02, 0.42, 0.05), Vector3(cx, 1.20, 3.67), tech_white.darkened(0.20), null, "LabCabinetFrame_%d" % i)
				_flat_box(root, Vector3(1.84, 0.28, 0.06), Vector3(cx, 1.20, 3.635), Color.WHITE, lab_glass, "LabCabinetGlass_%d" % i)
				_flat_box(root, Vector3(1.84, 0.035, 0.065), Vector3(cx, 1.075, 3.63), tech_white, null, "LabCabinetShelf_%d" % i)
				for k in 3:
					var bx := cx - 0.62 + float(k) * 0.62
					var bcol := Color(0.48, 0.74, 0.78).lerp(Color(0.82, 0.72, 0.56), float((k + i) % 3) * 0.35)
					PropFactory.cyl(root, 0.05, 0.055, 0.16, Vector3(bx, 1.17, 3.61), bcol, Vector3.ZERO, null, 10, "LabBottle_%d_%d" % [i, k])
			_add_wall_screen(root, -2.2, 1.22, 1.45, 0.48, Color(0.34, 0.66, 0.78), "LabStatusScreen")
			for sx in [-1.0, 1.0]:
				_floor_paint(root, 0.09, 6.3, float(sx) * 6.15, 0.0, floor_alt.lightened(0.28), "LabFloorEdgeV")
			for sz in [-1.0, 1.0]:
				_floor_paint(root, 12.3, 0.09, 0.0, float(sz) * 3.15, floor_alt.lightened(0.28), "LabFloorEdgeH")
		"premium_lab":
			var dark := Color(0.15, 0.13, 0.20)
			var champagne := trim.lightened(0.10)
			var metal_mat := PropFactory.mat(champagne, 0.10, 0.32, 0.45)
			_add_wall_panel(root, 1.0, 1.04, 8.8, 1.02, Color(0.17, 0.15, 0.23), trim.darkened(0.28), "PremiumBackPanel", 3.69)
			for i in 4:
				_flat_box(root, Vector3(0.04, 0.96, 0.035), Vector3(-2.6 + float(i) * 2.4, 1.04, 3.625), champagne, metal_mat, "PremiumInlay_%d" % i)
			_flat_box(root, Vector3(8.5, 0.05, 0.035), Vector3(1.0, 1.53, 3.625), champagne, PropFactory.mat(champagne, 0.45, 0.35, 0.35), "PremiumInlayTop")
			_add_wall_screen(root, -4.8, 0.92, 0.95, 0.85, Color(0.54, 0.42, 0.68), "PremiumWallDisplay")
			_make_back_console(root, 4.0, 3.30, 4.2, 0.60, 0.94, dark, Color(0.56, 0.50, 0.44), trim, "PremiumBackBench")
			var premium_glass := PropFactory.mat(Color(0.78, 0.86, 0.94, 0.20), 0.0, 0.08)
			_flat_box(root, Vector3(1.55, 0.62, 0.04), Vector3(4.75, 1.40, 2.99), Color.WHITE, premium_glass, "PremiumShowcaseGlass")
			for sx in [3.98, 5.52]:
				PropFactory.box(root, Vector3(0.04, 0.64, 0.50), Vector3(float(sx), 1.40, 3.28), champagne, Vector3.ZERO, metal_mat, "PremiumShowcasePost")
			_flat_box(root, Vector3(1.60, 0.045, 0.54), Vector3(4.75, 1.735, 3.28), champagne, metal_mat, "PremiumShowcaseTop")
			var show_dev := PropFactory.create_device("Tablette", trim)
			show_dev.name = "PremiumShowcaseDevice"
			show_dev.scale = Vector3.ONE * 1.45
			show_dev.position = Vector3(4.75, 1.075, 3.30)
			root.add_child(show_dev)
			for sx in [-1.0, 1.0]:
				_floor_paint(root, 0.10, 6.3, float(sx) * 6.15, 0.0, dark.lightened(0.06), "PremiumFloorEdgeV")
				_floor_paint(root, 0.05, 5.2, float(sx) * 5.2, -0.4, champagne.darkened(0.25), "PremiumFloorInlay")
			for sz in [-1.0, 1.0]:
				_floor_paint(root, 12.3, 0.10, 0.0, float(sz) * 3.15, dark.lightened(0.06), "PremiumFloorEdgeH")
		"break_room":
			var brk_wood := Color(0.56, 0.43, 0.30)
			_flat_box(root, Vector3(12.4, 0.48, 0.05), Vector3(0, 0.39, 3.70), brk_wood.darkened(0.06), null, "BreakWainscot")
			_flat_box(root, Vector3(12.4, 0.07, 0.08), Vector3(0, 0.67, 3.67), brk_wood.lightened(0.12), null, "BreakWainscotRail")
			_flat_box(root, Vector3(12.4, 0.06, 0.06), Vector3(0, 0.16, 3.68), wall.darkened(0.22), null, "BreakBaseboard")
			_make_back_console(root, 2.45, 3.36, 2.9, 0.58, 0.88, Color(0.64, 0.55, 0.44), Color(0.82, 0.74, 0.60), trim, "BreakKitchenette")
			_flat_box(root, Vector3(2.65, 0.05, 0.24), Vector3(2.45, 1.48, 3.66), brk_wood.lightened(0.08), null, "BreakWallShelf")
			for i in 4:
				PropFactory.cyl(root, 0.065, 0.055, 0.11, Vector3(1.55 + float(i) * 0.55, 1.56, 3.64), Color(0.84, 0.82, 0.76).lerp(trim, 0.25 + float(i) * 0.1), Vector3.ZERO, null, 10, "BreakMug_%d" % i)
			_add_wall_panel(root, -3.1, 1.08, 2.6, 0.78, Color(0.15, 0.18, 0.20), brk_wood.darkened(0.30), "BreakMenuBoard", 3.66)
			_flat_box(root, Vector3(1.9, 0.05, 0.03), Vector3(-3.1, 1.30, 3.61), Color(0.82, 0.78, 0.66), null, "BreakChalkLineA")
			_flat_box(root, Vector3(1.45, 0.045, 0.03), Vector3(-3.3, 1.12, 3.61), Color(0.72, 0.76, 0.68), null, "BreakChalkLineB")
			_flat_box(root, Vector3(1.70, 0.04, 0.03), Vector3(-3.2, 0.95, 3.61), Color(0.80, 0.68, 0.55), null, "BreakChalkLineC")
			PropFactory.cyl(root, 0.22, 0.22, 0.045, Vector3(-0.45, 1.35, 3.665), Color(0.22, 0.20, 0.18), Vector3(90, 0, 0), null, 18, "BreakClockRim")
			PropFactory.cyl(root, 0.18, 0.18, 0.012, Vector3(-0.45, 1.35, 3.638), Color(0.88, 0.86, 0.80), Vector3(90, 0, 0), null, 18, "BreakClockFace")
			_flat_box(root, Vector3(0.025, 0.13, 0.02), Vector3(-0.45, 1.40, 3.625), Color(0.14, 0.15, 0.17), null, "BreakClockHandA")
			_flat_box(root, Vector3(0.09, 0.025, 0.02), Vector3(-0.42, 1.35, 3.625), Color(0.14, 0.15, 0.17), null, "BreakClockHandB")
		"storage":
			var steel := Color(0.30, 0.34, 0.38)
			_flat_box(root, Vector3(12.4, 0.10, 0.05), Vector3(0, 0.74, 3.69), trim.darkened(0.35), null, "StorageSafetyBand")
			_flat_box(root, Vector3(12.4, 0.07, 0.06), Vector3(0, 0.17, 3.68), steel, null, "StorageBaseboard")
			_make_storage_rack(root, Vector3(3.40, 0.12, 3.52), 180.0, trim, 0)
			_make_storage_rack(root, Vector3(5.30, 0.12, 3.52), 180.0, trim, 1)
			for i in 6:
				_floor_paint(root, 0.66, 0.10, -5.0 + float(i) * 1.05, -2.95, trim.darkened(0.12), "StorageLaneDash_%d" % i)
			_floor_paint(root, 2.5, 0.08, 5.10, -3.35, trim.darkened(0.15), "StorageZoneN")
			_floor_paint(root, 2.5, 0.08, 5.10, -1.65, trim.darkened(0.15), "StorageZoneS")
			_floor_paint(root, 0.08, 1.70, 3.85, -2.50, trim.darkened(0.15), "StorageZoneW")
			_floor_paint(root, 0.08, 1.70, 6.35, -2.50, trim.darkened(0.15), "StorageZoneE")
			for i in 3:
				_floor_paint_rot(root, 1.6, 0.06, 4.45 + float(i) * 0.65, -2.50, trim.darkened(0.35), "StorageZoneHatch_%d" % i, 45.0)
			_add_floor_chevrons(root, Vector3(-4.1, 0.0, -2.3), Vector3(-1.0, 0.0, 0.0), 3, trim, "StorageLinkX", 0.58, 0.124)
			_add_floor_chevrons(root, Vector3(-5.85, 0.0, -0.6), Vector3(0.0, 0.0, -1.0), 3, trim, "StorageLinkZ", 0.58, 0.124)
		_:
			_add_wall_panel(root, 0.0, 1.0, 4.6, 0.75, wall.darkened(0.12), trim.darkened(0.2), "RoomAccentPanel")

func _add_sparse_room_decor(root: Node3D, room_id: String, accent: Color) -> void:
	## Décor fixe léger et cohérent : tapis, liserés et quelques éléments Sculta/Kenney
	## (aucun modèle APK 3D). Les gros volumes viennent de _build_room_architecture.
	match room_id:
		"main_workshop":
			_make_room_rug(root, Vector3(0.0, 0, -2.55), 2.6, 1.15, Color(0.86, 0.44, 0.14), Color(1.0, 0.82, 0.32))
			_make_room_rug(root, Vector3(3.9, 0, 1.35), 3.2, 1.7, accent.darkened(0.40), accent.lightened(0.32))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.55), accent.lightened(0.22), null, "WorkshopRail")
			return
		"reception":
			_make_room_rug(root, Vector3(2.0, 0, -1.35), 4.6, 2.2, accent.darkened(0.38), accent.lightened(0.30))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
			_place_sculta_plant(root, Vector3(-5.95, 0.12, 2.65), Color(0.25, 0.63, 0.35), 0.95, 0)
			_place_kenney_fit(root, "furniture", "loungeSofa", 1.9, 0.90, 0.90, 180.0, Vector3(-4.0, 0.12, 3.05))
			_place_kenney_fit(root, "furniture", "tableCoffeeGlass", 0.95, 0.62, 0.46, 0.0, Vector3(-4.0, 0.12, 1.95))
		"showroom":
			_make_room_rug(root, Vector3(-2.9, 0, -2.6), 2.6, 1.3, accent.darkened(0.50), accent.lightened(0.20))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
			_place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.25, 0.66, 0.38), 0.92, 0)
			_place_sculta_plant(root, Vector3(6.0, 0.12, 2.75), Color(0.25, 0.66, 0.38), 0.82, 1)
		"office":
			_make_room_rug(root, Vector3(0.0, 0, -1.55), 4.4, 2.0, accent.darkened(0.46), accent.lightened(0.28))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
			_place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.26, 0.64, 0.36), 0.88, 1)
			_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(6.10, 0.12, 2.95))
		"break_room":
			_make_room_rug(root, Vector3(-0.6, 0, 0.7), 4.6, 2.4, accent.darkened(0.44), accent.lightened(0.28))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
			_place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.27, 0.65, 0.37), 0.86, 2)
			var vend := SC.fitted("vending_machine", 0.94, 0.89, 2.12, 180.0)
			if vend != null:
				vend.position = Vector3(5.85, 0.12, 3.12)
				root.add_child(vend)
			else:
				_place_kenney_fit(root, "furniture", "kitchenFridgeLarge", 1.0, 0.85, 2.05, 180.0, Vector3(5.85, 0.12, 3.10))
			var cooler := SC.fitted("water_cooler", 0.44, 0.49, 1.54, 180.0)
			if cooler != null:
				cooler.position = Vector3(4.62, 0.12, 3.15)
				root.add_child(cooler)
			else:
				PropFactory.box(root, Vector3(0.44, 1.30, 0.42), Vector3(4.62, 0.77, 3.15), Color(0.72, 0.78, 0.82), Vector3.ZERO, null, "BreakWaterCooler")
				PropFactory.cyl(root, 0.15, 0.15, 0.36, Vector3(4.62, 1.56, 3.15), Color(0.34, 0.62, 0.88), Vector3.ZERO, null, 12, "BreakWaterBottle")
		"laboratory":
			_make_room_rug(root, Vector3(0.0, 0, -2.45), 4.2, 1.3, accent.darkened(0.46), accent.lightened(0.22))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
			_place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.24, 0.62, 0.36), 0.90, 0)
		"premium_lab":
			_make_room_rug(root, Vector3(0.0, 0, -2.35), 4.0, 1.5, accent.darkened(0.55), accent.lightened(0.15))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
			_place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.27, 0.62, 0.38), 0.85, 1)
		"storage":
			_make_room_rug(root, Vector3(-1.7, 0, 0.9), 3.4, 1.8, accent.darkened(0.50), accent.lightened(0.18))
			_place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.82, 0.74, 0.78, 10.0, Vector3(-5.95, 0.12, 2.55))
			_place_kenney_fit(root, "furniture", "cardboardBoxOpen", 0.62, 0.58, 0.46, -14.0, Vector3(-5.15, 0.12, 3.05))
		_:
			_make_room_rug(root, Vector3(0.0, 0, -1.45), 4.8, 2.2, accent.darkened(0.42), accent.lightened(0.30))
			_flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
			_flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
			_place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.26, 0.62, 0.36), 0.88, 0)

# ───────────────────────────── Mobilier et comptoirs ─────────────────────────────

func _create_shop_counter(sc: Vector3, color: Color, desk_level: int = 0) -> Node3D:
	## Comptoir d'accueil sur mesure : caisson laqué à panneaux, plan bois, cloche et bandeau lumineux.
	## La caisse améliorée ajoute un écran et une vitre à cadre doré (niveau 2), puis un second
	## écran et une grande arche dorée (niveau 3) qui dépasse la cloison de la coque Accueil (1,67 m).
	var root := Node3D.new()
	root.name = "ShopCounter"
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	var w := 1.78 * clampf(sc.x, 1.0, 1.5)
	var d := 0.62
	root.set_meta("counter_w", w)
	root.set_meta("counter_d", d)
	PropFactory.box(root, Vector3(w + 0.10, 0.12, d), Vector3(0, 0.06, 0), COL_NAVY)
	PropFactory.box(root, Vector3(w, 0.74, d - 0.10), Vector3(0, 0.49, 0), color)
	for i in 4:
		var px := -w * 0.5 + (float(i) + 0.5) * w / 4.0
		PropFactory.box(root, Vector3(w / 4.0 - 0.10, 0.56, 0.03), Vector3(px, 0.49, -(d - 0.10) * 0.5 - 0.015), color.lightened(0.12))
		PropFactory.box(root, Vector3(w / 4.0 - 0.18, 0.035, 0.035), Vector3(px, 0.63, -(d - 0.10) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(w + 0.14, 0.08, d + 0.14), Vector3(0, 0.90, 0), Color(0.76, 0.54, 0.32))
	PropFactory.box(root, Vector3(w + 0.16, 0.035, 0.07), Vector3(0, 0.95, -(d + 0.14) * 0.5), COL_NAVY.lightened(0.12))
	PropFactory.box(root, Vector3(w * 0.94, 0.04, 0.035), Vector3(0, 0.80, -(d - 0.10) * 0.5 - 0.03), Color.WHITE, Vector3.ZERO, PropFactory.mat(color.lightened(0.5), 1.5))
	# Cloche de réception, sous-main et chevalet
	PropFactory.cyl(root, 0.12, 0.14, 0.03, Vector3(-w * 0.28, 0.955, 0.04), COL_GOLD, Vector3.ZERO, null, 16)
	PropFactory.sphere(root, 0.075, Vector3(-w * 0.28, 1.02, 0.04), COL_GOLD, Vector3(1.0, 0.85, 1.0), PropFactory.mat(COL_GOLD, 0.7))
	PropFactory.box(root, Vector3(0.44, 0.015, 0.30), Vector3(w * 0.24, 0.947, 0.02), Color(0.86, 0.88, 0.92))
	PropFactory.box(root, Vector3(0.26, 0.02, 0.035), Vector3(w * 0.24, 0.985, -0.10), COL_GOLD, Vector3(-18, 0, 0))
	var gold_bright := PropFactory.mat(Color(0.92, 0.62, 0.16), 0.12, 0.36, 0.50)
	var led_bright := PropFactory.mat(Color(0.30, 0.78, 0.96), 1.6)
	if desk_level >= 1:
		# Caisse Moderne : second écran de caisse, vitre de protection à cadre doré, galon et liseré.
		_add_counter_screen(root, Vector3(w * 0.40, 0.94, 0.06), color)
		PropFactory.box(root, Vector3(w + 0.15, 0.032, 0.032), Vector3(0, 0.952, -(d + 0.14) * 0.5 - 0.018), COL_GOLD, Vector3.ZERO, PropFactory.mat(COL_GOLD, 0.4, 0.3, 0.7), "UpgradeCounterTopTrim")
		PropFactory.box(root, Vector3(w * 0.90, 0.022, 0.016), Vector3(0, 0.86, -(d + 0.14) * 0.5 - 0.035), color.lightened(0.45), Vector3.ZERO, PropFactory.mat(color.lightened(0.45), 1.8), "UpgradeCounterLed")
		var glass := PropFactory.unique_mat(Color(0.74, 0.90, 1.0, 0.22), 0.0, 0.08)
		PropFactory.box(root, Vector3(w * 0.52, 0.36, 0.025), Vector3(0, 1.14, -0.20), Color.WHITE, Vector3.ZERO, glass, "UpgradeCounterGlass")
		for sx in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.05, 0.50, 0.05), Vector3(float(sx) * w * 0.27, 1.19, -0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterGlassPost")
		PropFactory.box(root, Vector3(w * 0.56, 0.05, 0.06), Vector3(0, 1.45, -0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterGlassBeam")
		PropFactory.box(root, Vector3(w * 0.50, 0.025, 0.03), Vector3(0, 1.415, -0.205), color.lightened(0.45), Vector3.ZERO, led_bright, "UpgradeCounterGlassLed")
		for sx in [-1.0, 1.0]:
			PropFactory.sphere(root, 0.05, Vector3(float(sx) * w * 0.27, 1.50, -0.20), COL_GOLD.lightened(0.15), Vector3.ONE, PropFactory.mat(COL_GOLD, 1.3), "UpgradeCounterGlassFinial")
	if desk_level >= 2:
		# Caisse Haute Performance : deuxième écran et grande arche dorée lumineuse.
		# L'arche monte à ~3,3 m (plus haut que la cloison de 1,67 m de la coque Accueil) pour rester
		# lisible à la caméra par défaut.
		_add_counter_screen(root, Vector3(-w * 0.40, 0.94, 0.06), color)
		var arch_x := w * 0.5 + 0.11
		for sx in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.13, 1.27, 0.13), Vector3(float(sx) * arch_x, 1.575, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchPost")
			PropFactory.box(root, Vector3(0.22, 0.09, 0.22), Vector3(float(sx) * arch_x, 0.985, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchBase")
			PropFactory.sphere(root, 0.085, Vector3(float(sx) * 1.24, 2.43, 0.0), Color(0.35, 0.80, 0.98), Vector3.ONE, PropFactory.mat(Color(0.35, 0.80, 0.98), 1.5), "UpgradeCounterArchLight")
		PropFactory.box(root, Vector3(w + 0.48, 0.18, 0.18), Vector3(0, 2.30, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchBeam")
		PropFactory.box(root, Vector3(w + 0.10, 0.055, 0.045), Vector3(0, 2.20, -0.095), Color(0.25, 0.74, 0.94), Vector3.ZERO, led_bright, "UpgradeCounterArchLed")
		PropFactory.box(root, Vector3(0.075, 0.24, 0.075), Vector3(0, 2.50, -0.03), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchStem")
		_add_sign_star(root, 0.0, 2.78, -0.03, 0.20, PropFactory.mat(Color(0.92, 0.68, 0.24), 0.8, 0.36, 0.50))
	return root

func _add_counter_screen(root: Node3D, pos: Vector3, color: Color) -> void:
	## Petit écran de caisse orienté vers la façade (-Z) : socle, mât, cadre sombre, dalle lumineuse.
	var dark := Color(0.08, 0.10, 0.13)
	PropFactory.box(root, Vector3(0.32, 0.05, 0.24), pos + Vector3(0, 0.025, 0), dark)
	PropFactory.box(root, Vector3(0.12, 0.14, 0.10), pos + Vector3(0, 0.12, -0.01), dark)
	PropFactory.box(root, Vector3(0.44, 0.30, 0.05), pos + Vector3(0, 0.30, 0.02), dark, Vector3(-8, 0, 0))
	PropFactory.box(root, Vector3(0.37, 0.23, 0.014), pos + Vector3(0, 0.30, -0.012), color.lightened(0.30), Vector3(-8, 0, 0), PropFactory.mat(color.lightened(0.30), 1.8))

func _create_office_desk() -> Node3D:
	## Bureau administratif : plateau bois, caissons laqués, tiroirs à poignées dorées.
	var root := Node3D.new()
	root.name = "OfficeDesk"
	var w := 1.88
	var d := 0.92
	var body := COL_NAVY.lightened(0.06)
	PropFactory.box(root, Vector3(w, 0.07, d), Vector3(0, 0.78, 0), Color(0.68, 0.46, 0.27))
	PropFactory.box(root, Vector3(w + 0.08, 0.04, d + 0.08), Vector3(0, 0.835, 0), Color(0.78, 0.56, 0.34))
	PropFactory.box(root, Vector3(0.46, 0.72, d - 0.14), Vector3(-w * 0.5 + 0.29, 0.38, 0), body)
	for i in 3:
		var ty := 0.21 + float(i) * 0.225
		PropFactory.box(root, Vector3(0.40, 0.19, 0.03), Vector3(-w * 0.5 + 0.29, ty, -(d - 0.14) * 0.5 - 0.015), body.lightened(0.10))
		PropFactory.box(root, Vector3(0.14, 0.025, 0.035), Vector3(-w * 0.5 + 0.29, ty, -(d - 0.14) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(0.46, 0.72, d - 0.14), Vector3(w * 0.5 - 0.29, 0.38, 0), body)
	PropFactory.box(root, Vector3(0.40, 0.64, 0.03), Vector3(w * 0.5 - 0.29, 0.38, -(d - 0.14) * 0.5 - 0.015), body.lightened(0.10))
	PropFactory.box(root, Vector3(0.025, 0.16, 0.035), Vector3(w * 0.5 - 0.42, 0.40, -(d - 0.14) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(w - 0.94, 0.56, 0.05), Vector3(0, 0.47, 0.26), body.darkened(0.05))
	PropFactory.box(root, Vector3(w - 0.94, 0.16, 0.04), Vector3(0, 0.60, 0.20), body.lightened(0.10))
	PropFactory.box(root, Vector3(0.16, 0.025, 0.04), Vector3(0, 0.60, 0.17), COL_GOLD)
	# Sous-main, chemises et lampe de bureau
	PropFactory.box(root, Vector3(0.48, 0.012, 0.34), Vector3(0.28, 0.862, 0.04), Color(0.16, 0.20, 0.27), Vector3(0, -6, 0))
	PropFactory.box(root, Vector3(0.30, 0.014, 0.40), Vector3(0.24, 0.872, 0.04), Color(0.94, 0.94, 0.90), Vector3(0, 10, 0))
	PropFactory.cyl(root, 0.06, 0.075, 0.03, Vector3(-0.62, 0.872, -0.18), COL_GOLD, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.02, 0.02, 0.30, Vector3(-0.62, 1.02, -0.18), COL_GOLD, Vector3.ZERO, null, 8)
	PropFactory.sphere(root, 0.09, Vector3(-0.56, 1.18, -0.14), Color(1.0, 0.9, 0.68), Vector3(1.0, 0.8, 1.0), PropFactory.mat(Color(1.0, 0.86, 0.55), 1.3))
	return root

func _create_showcase_pedestal(sc: Vector3) -> Node3D:
	## Présentoir de la Salle d'exposition : modèle généré avec Sculta (source dans sculpta/,
	## GLB dans assets/sculpta/), repli procédural (socle laqué, vitrine, appareil vedette).
	var root := Node3D.new()
	root.name = "ShowcasePedestal"
	var k := clampf(sc.x, 1.0, 1.25)
	var sculpted := SC.fitted("showcase_pedestal", 1.24 * k, 0.84 * k, 1.68 * k, 180.0)
	if sculpted != null:
		root.add_child(sculpted)
		return root
	var w := 1.02 * k
	PropFactory.box(root, Vector3(w + 0.22, 0.14, w * 0.82), Vector3(0, 0.07, 0), COL_NAVY)
	PropFactory.box(root, Vector3(w, 0.72, w * 0.70), Vector3(0, 0.50, 0), Color(0.86, 0.88, 0.92))
	PropFactory.box(root, Vector3(w * 0.72, 0.34, 0.03), Vector3(0, 0.52, -w * 0.36), COL_GOLD)
	PropFactory.box(root, Vector3(w + 0.20, 0.10, w * 0.80), Vector3(0, 0.91, 0), COL_NAVY.lightened(0.08))
	var glass := PropFactory.unique_mat(Color(0.72, 0.88, 0.98, 0.26), 0.0, 0.1)
	PropFactory.box(root, Vector3(w * 0.82, 0.62, w * 0.58), Vector3(0, 1.28, 0), Color.WHITE, Vector3.ZERO, glass)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.045, 0.64, 0.045), Vector3(sx * w * 0.41, 1.28, sz * w * 0.29), COL_GOLD)
	PropFactory.box(root, Vector3(w * 0.86, 0.045, w * 0.62), Vector3(0, 1.61, 0), COL_GOLD)
	PropFactory.box(root, Vector3(0.22, 0.04, 0.36), Vector3(0, 0.99, 0), Color(0.14, 0.17, 0.22))
	PropFactory.box(root, Vector3(0.18, 0.013, 0.31), Vector3(0, 1.016, 0), Color(0.36, 0.82, 0.95), Vector3.ZERO, PropFactory.mat(Color(0.36, 0.82, 0.95), 1.0))
	PropFactory.cyl(root, 0.07, 0.07, 0.03, Vector3(0, 1.64, 0), Color.WHITE, Vector3.ZERO, PropFactory.mat(Color(1.0, 0.86, 0.5), 1.6), 14)
	return root

func _make_kenney_workstation(parent: Node3D, color: Color, sc: Vector3, with_tower: bool = false) -> bool:
	## Poste informatique sobre : bureau, écran et clavier Kenney (aucun APK), tour discrète.
	var k := clampf(sc.x, 0.90, 1.15)
	var wdesk := KN.fitted("furniture", "desk", 1.36 * k, 0.68 * k, 0.86, 180.0)
	if wdesk == null:
		return false
	parent.add_child(wdesk)
	var screen := KN.fitted("furniture", "computerScreen", 0.68 * k, 0.14, 0.46, 180.0)
	if screen != null:
		screen.position = Vector3(0.0, 0.62, 0.08)
		parent.add_child(screen)
	var keyboard := KN.fitted("furniture", "computerKeyboard", 0.50 * k, 0.22, 0.06, 180.0)
	if keyboard != null:
		keyboard.position = Vector3(0.0, 0.625, -0.09)
		parent.add_child(keyboard)
	if with_tower:
		PropFactory.box(parent, Vector3(0.22, 0.44, 0.36), Vector3(0.84 * k, 0.22, 0.10), Color(0.18, 0.21, 0.25), Vector3.ZERO, null, "WorkstationTower")
		PropFactory.box(parent, Vector3(0.012, 0.24, 0.10), Vector3(0.84 * k - 0.116, 0.27, 0.10), color.lightened(0.18), Vector3.ZERO, PropFactory.mat(color.lightened(0.18), 0.9, 0.35), "WorkstationTowerLed")
	return true

func _make_procedural_sofa(parent: Node3D, color: Color) -> void:
	var wood := Color(0.32, 0.24, 0.17)
	var fabric := color.lightened(0.08)
	PropFactory.box(parent, Vector3(2.0, 0.28, 0.86), Vector3(0, 0.26, 0), wood, Vector3.ZERO, null, "SofaBase")
	PropFactory.box(parent, Vector3(1.84, 0.20, 0.78), Vector3(0, 0.49, -0.04), fabric, Vector3.ZERO, null, "SofaSeat")
	PropFactory.box(parent, Vector3(1.92, 0.55, 0.20), Vector3(0, 0.78, 0.36), fabric.darkened(0.08), Vector3.ZERO, null, "SofaBack")
	for sx in [-0.98, 0.98]:
		PropFactory.box(parent, Vector3(0.18, 0.56, 0.86), Vector3(float(sx), 0.56, 0.0), fabric.darkened(0.04), Vector3.ZERO, null, "SofaArm")
	for i in 2:
		PropFactory.box(parent, Vector3(0.82, 0.10, 0.62), Vector3(-0.43 + float(i) * 0.86, 0.62, -0.08), fabric.lightened(0.10), Vector3.ZERO, null, "SofaCushion")

func _make_microscope(parent: Node3D, color: Color, sc: Vector3) -> void:
	var metal := Color(0.24, 0.27, 0.31)
	var holder := Node3D.new()
	holder.name = "PremiumMicroscope"
	holder.scale = Vector3.ONE * clampf(sc.x, 1.0, 1.20)
	parent.add_child(holder)
	PropFactory.box(holder, Vector3(0.62, 0.10, 0.54), Vector3(0, 0.05, 0), metal, Vector3.ZERO, null, "MicroscopeBase")
	PropFactory.box(holder, Vector3(0.16, 0.72, 0.18), Vector3(0.16, 0.46, 0.10), color.darkened(0.25), Vector3.ZERO, null, "MicroscopeColumn")
	PropFactory.box(holder, Vector3(0.48, 0.08, 0.40), Vector3(-0.02, 0.38, -0.04), Color(0.50, 0.54, 0.58), Vector3.ZERO, null, "MicroscopeStage")
	PropFactory.box(holder, Vector3(0.26, 0.22, 0.26), Vector3(-0.04, 0.70, -0.06), color.lightened(0.10), Vector3.ZERO, null, "MicroscopeHead")
	PropFactory.cyl(holder, 0.055, 0.075, 0.30, Vector3(-0.04, 0.93, -0.06), metal, Vector3.ZERO, null, 12, "MicroscopeTube")
	PropFactory.cyl(holder, 0.065, 0.065, 0.05, Vector3(-0.04, 1.08, -0.06), Color(0.14, 0.16, 0.20), Vector3.ZERO, null, 12, "MicroscopeEyepiece")
	PropFactory.cyl(holder, 0.085, 0.085, 0.035, Vector3(-0.04, 0.60, -0.06), color.lightened(0.25), Vector3.ZERO, PropFactory.mat(color.lightened(0.25), 0.9, 0.35), 12, "MicroscopeLensLight")
	PropFactory.box(holder, Vector3(0.20, 0.04, 0.16), Vector3(0.10, 0.26, -0.02), Color(0.30, 0.34, 0.38), Vector3.ZERO, null, "MicroscopeKnob")

func _make_lab_machine(parent: Node3D, color: Color, diagnostic: bool, sc: Vector3) -> void:
	var holder := Node3D.new()
	holder.name = "LabDiagnosticMachine" if diagnostic else "LabMachine"
	holder.scale = Vector3.ONE * (0.82 if diagnostic else 0.90) * lerpf(1.0, clampf(sc.x, 0.95, 1.12), 0.35)
	parent.add_child(holder)
	var shell := Color(0.74, 0.78, 0.80)
	var dark := Color(0.20, 0.23, 0.27)
	PropFactory.box(holder, Vector3(1.02, 1.34, 0.86), Vector3(0, 0.67, 0), shell, Vector3.ZERO, null, "Cabinet")
	PropFactory.box(holder, Vector3(1.06, 0.10, 0.90), Vector3(0, 1.39, 0), dark, Vector3.ZERO, null, "Top")
	PropFactory.box(holder, Vector3(0.92, 0.16, 0.86), Vector3(0, 0.08, 0), dark.lightened(0.10), Vector3.ZERO, null, "Plinth")
	PropFactory.box(holder, Vector3(0.58, 0.36, 0.035), Vector3(-0.12, 0.96, -0.445), Color(0.10, 0.13, 0.16), Vector3.ZERO, null, "ScreenFrame")
	PropFactory.box(holder, Vector3(0.50, 0.28, 0.02), Vector3(-0.12, 0.96, -0.47), color.lightened(0.15), Vector3.ZERO, PropFactory.mat(color.lightened(0.15), 1.1, 0.3), "Screen")
	for i in 3:
		PropFactory.cyl(holder, 0.045, 0.045, 0.04, Vector3(0.32, 1.16 - float(i) * 0.16, -0.445), Color(0.24, 0.26, 0.30).lerp(color, 0.25 * float(i)), Vector3(90, 0, 0), null, 10, "Dial_%d" % i)
	for i in 4:
		PropFactory.box(holder, Vector3(0.10, 0.045, 0.03), Vector3(-0.32 + float(i) * 0.15, 0.46, -0.445), [Color(0.45, 0.68, 0.65), Color(0.78, 0.64, 0.42), Color(0.56, 0.62, 0.70), Color(0.75, 0.50, 0.45)][i], Vector3.ZERO, null, "Button_%d" % i)
	if diagnostic:
		PropFactory.cyl(holder, 0.055, 0.055, 0.50, Vector3(0.24, 1.69, 0.0), dark, Vector3.ZERO, null, 10, "SensorMast")
		PropFactory.sphere(holder, 0.09, Vector3(0.24, 1.96, 0.0), color.lightened(0.25), Vector3.ONE, PropFactory.mat(color.lightened(0.25), 1.2, 0.35), "SensorHead")
	else:
		PropFactory.box(holder, Vector3(0.38, 0.30, 0.30), Vector3(0.0, 1.59, 0.0), color.darkened(0.25), Vector3.ZERO, null, "TopModule")
		PropFactory.box(holder, Vector3(0.16, 0.035, 0.03), Vector3(-0.65, 0.95, -0.30), color.lightened(0.20), Vector3.ZERO, PropFactory.mat(color.lightened(0.20), 0.9, 0.35), "StatusLed")

func _create_room_item_prop(item: Dictionary) -> Node3D:
	## Mobilier acheté : un module s'achète une seule fois, sans niveau.
	return _create_room_item_base(item)

func _create_room_item_base(item: Dictionary) -> Node3D:
	## Mobilier acheté : priorité Sculta puis Kenney (Furniture Kit), repli procédural.
	## Aucun modèle 3D APK n'est chargé ici.
	var type := str(item.type)
	var id := str(item.id)
	var color: Color = item.color
	var sc: Vector3 = item.scale
	var root := Node3D.new()
	root.name = "Item_" + id
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	match type:
		"bench":
			# Etabli premium genere avec Sculta (sculpta/premium_bench.sculta), laque recolorée.
			var premium := SC.fitted("premium_bench", 0.0, 0.0, 1.83, 180.0)
			if premium != null:
				SC.apply_palette(premium, {"bench_lacquer": color.darkened(0.35), "bench_mat": color.darkened(0.62)})
				root.add_child(premium)
				return root
		"shelf":
			if id == "storage_shelves":
				_make_storage_rack(root, Vector3.ZERO, 180.0, color, 7, 1.58 * clampf(sc.x, 1.0, 1.20), 0.55, 1.80)
				return root
			var bookcase := KN.fitted("furniture", "bookcaseClosedWide" if absi(id.hash()) % 2 == 0 else "bookcaseClosed", 1.58, 0.60, 1.86, 180.0)
			if bookcase != null:
				root.add_child(bookcase)
				return root
			root.add_child(PropFactory.create_room_prop("shelf", color, sc))
			return root
		"cabinet":
			if id == "break_coffee":
				var base := KN.fitted("furniture", "kitchenCabinet", 1.0, 0.82, 0.95, 180.0)
				if base != null:
					root.add_child(base)
					var base_h: float = (base.get_meta("model_size", Vector3(0, 0.82, 0)) as Vector3).y
					var coffee := KN.fitted("furniture", "kitchenCoffeeMachine", 0.52, 0.56, 0.62, 180.0)
					if coffee != null:
						coffee.position = Vector3(-0.08, base_h, 0.02)
						root.add_child(coffee)
						return root
					PropFactory.box(root, Vector3(0.42, 0.46, 0.34), Vector3(-0.08, base_h + 0.23, 0.0), Color(0.20, 0.22, 0.25), Vector3.ZERO, null, "CoffeeMachineBody")
					PropFactory.box(root, Vector3(0.30, 0.05, 0.18), Vector3(-0.08, base_h + 0.04, -0.13), Color(0.10, 0.11, 0.13), Vector3.ZERO, null, "CoffeeMachineDrip")
					return root
				PropFactory.box(root, Vector3(1.0, 0.90, 0.72), Vector3(0, 0.45, 0), Color(0.46, 0.40, 0.34), Vector3.ZERO, null, "BreakCoffeeCabinet")
				PropFactory.box(root, Vector3(0.46, 0.56, 0.42), Vector3(0, 1.18, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, "BreakCoffeeMachine")
				return root
			var cabinet_k := KN.fitted("furniture", "bookcaseClosedDoors" if id == "tool_cabinet" else "bookcaseClosed", 1.02, 0.60, 1.88, 180.0)
			if cabinet_k != null:
				root.add_child(cabinet_k)
				return root
			root.add_child(PropFactory.create_room_prop("cabinet", color, sc))
			return root
		"counter":
			root.add_child(_create_shop_counter(sc, color, game.cash_desk_level if game != null else 0))
			return root
		"table":
			if id == "showcase_pedestal":
				root.add_child(_create_showcase_pedestal(sc))
				return root
			if id == "office_desk":
				root.add_child(_create_office_desk())
				return root
			if id == "break_sofa":
				var sofa := KN.fitted("furniture", "loungeSofa", 2.05, 0.94, 0.98, 180.0)
				if sofa != null:
					root.add_child(sofa)
					return root
				_make_procedural_sofa(root, color)
				return root
			if id == "break_table":
				var table_k := KN.fitted("furniture", "tableCloth", 1.72, 1.06, 0.86, 180.0)
				if table_k != null:
					root.add_child(table_k)
					for side in [-1.0, 1.0]:
						var chair_side := SC.fitted("waiting_chair", 0.56, 0.56, 0.86, 90.0 if float(side) < 0.0 else -90.0)
						if chair_side != null:
							chair_side.position = Vector3(float(side) * 0.92, 0.0, 0.08)
							root.add_child(chair_side)
						else:
							_place_kenney_fit(root, "furniture", "chairDesk", 0.56, 0.56, 0.86, 90.0 if float(side) < 0.0 else -90.0, Vector3(float(side) * 0.92, 0.0, 0.08))
					return root
				root.add_child(PropFactory.create_room_prop("table", color, sc))
				return root
			var worktable := KN.fitted("furniture", "table" if id == "storage_worktable" else "desk", 1.74, 0.90, 1.00, 180.0)
			if worktable != null:
				root.add_child(worktable)
				return root
			root.add_child(PropFactory.create_room_prop("table", color, sc))
			return root
		"monitor":
			if id == "premium_microscope":
				_make_microscope(root, color, sc)
				return root
			if _make_kenney_workstation(root, color, sc, id == "office_computer"):
				return root
			root.add_child(PropFactory.create_room_prop("monitor", color, sc))
			return root
		"machine":
			_make_lab_machine(root, color, id == "lab_diagnostic", sc)
			return root
		"chair":
			var chair_sc := SC.fitted("waiting_chair", 0.62, 0.60, 0.90, 180.0)
			if chair_sc != null:
				root.add_child(chair_sc)
				return root
			var chair_k := KN.fitted("furniture", "chairDesk", 0.64, 0.60, 0.98, 180.0)
			if chair_k != null:
				root.add_child(chair_k)
				return root
			root.add_child(PropFactory.create_room_prop("chair", color, sc))
			return root
		"box":
			var b1 := KN.fitted("furniture", "cardboardBoxClosed", 0.95, 0.86, 0.86, 6.0)
			if b1 != null:
				b1.position = Vector3(-0.16, 0.0, 0.06)
				root.add_child(b1)
				var b2 := KN.fitted("furniture", "cardboardBoxOpen", 0.74, 0.68, 0.66, -18.0)
				if b2 != null:
					b2.position = Vector3(0.52, 0.0, -0.28)
					root.add_child(b2)
				var b3 := KN.fitted("furniture", "cardboardBoxClosed", 0.56, 0.54, 0.52, 32.0)
				if b3 != null:
					b3.position = Vector3(0.10, 0.0, 0.62)
					root.add_child(b3)
				return root
			root.add_child(PropFactory.create_room_prop("box", color, sc))
			return root
		"plant":
			root.add_child(_make_potted_plant(color, clampf(sc.x, 0.72, 1.10), absi(id.hash()) % 3))
			return root
	root.add_child(PropFactory.create_room_prop(type, color, sc))
	return root
