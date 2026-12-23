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

func _build_locked_room_shell(root: Node3D, accent: Color) -> void:
	## Repli procédural de coque de pièce verrouillée vide dans l'emprise stricte 14 × 8
	## (plinthe, dalle, murs clairs, bandeau d'accent) : le marquage au sol verrouillé
	## couvre ensuite toute la dalle (dessus de dalle à 0,103 m).
	var wall_dark := Color(0.30, 0.32, 0.34)
	var base_col := Color(0.60, 0.62, 0.62)
	var wall_col := Color(0.84, 0.82, 0.76)
	PropFactory.box(root, Vector3(13.9, 0.10, 7.9), Vector3(0, -0.05, 0), wall_dark)
	PropFactory.box(root, Vector3(13.9, 0.103, 7.9), Vector3(0, 0.0515, 0), base_col)
	PropFactory.box(root, Vector3(0.06, 0.004, 7.46), Vector3(0, 0.105, 0), wall_dark)
	for sx in [-3.365, 3.365]:
		PropFactory.box(root, Vector3(6.67, 0.004, 0.06), Vector3(sx, 0.105, 0), wall_dark)
	PropFactory.box(root, Vector3(14.0, 1.536, 0.20), Vector3(0, 0.871, 3.90), wall_col)
	PropFactory.box(root, Vector3(13.6, 0.22, 0.07), Vector3(0, 0.213, 3.765), wall_dark)
	PropFactory.box(root, Vector3(14.0, 0.18, 0.12), Vector3(0, 1.549, 3.74), accent)
	for sx in [-6.90, 6.90]:
		PropFactory.box(root, Vector3(0.20, 0.72, 7.60), Vector3(sx, 0.463, 0), wall_col)
	PropFactory.box(root, Vector3(14.0, 0.24, 0.20), Vector3(0, 0.223, -3.90), wall_col)
	for sx in [-6.88, 6.88]:
		PropFactory.box(root, Vector3(0.24, 0.10, 7.60), Vector3(sx, 0.873, 0), accent)

func _add_apk_room_shell(root: Node3D, room_id: String) -> bool:
	## Coque de salle TV Empire ajustée à l'emprise 14 × 8 m (murs clairs, sol et accents
	## d'origine). Verrouillée, la pièce garde cette coque vide et reçoit le marquage au sol.
	var model_key: String = str(APK_ROOM_SHELLS.get(room_id, ""))
	if model_key == "":
		return false
	var shell := APK.boxed_model("tv:" + model_key, 14.0, 8.0, 2.0, 0.0)
	if shell == null:
		return false
	shell.name = "ApkRoomShell"
	root.add_child(shell)
	_complete_apk_room_shell_walls(root, room_id)
	return true

func _complete_apk_room_shell_walls(root: Node3D, room_id: String) -> void:
	## Complète les coques TV Empire dont le GLB n'a que les murs sud et ouest (Bureau,
	## Salle de pause) : murs nord et est pleine hauteur dans la bande extérieure du sol.
	if not APK_ROOM_SHELL_WALL_FILL.has(room_id):
		return
	var wall_color: Color = APK_ROOM_SHELL_WALL_FILL[room_id]
	var cap_color := wall_color.lightened(0.10)
	var base_color := wall_color.darkened(0.22)
	# Mur nord (z = +4) et mur est (x = +7) : épaisseur 0,23 m, hauteur 2 m.
	PropFactory.box(root, Vector3(14.0, 2.0, 0.23), Vector3(0.0, 1.0, 3.885), wall_color)
	PropFactory.box(root, Vector3(0.23, 2.0, 7.77), Vector3(6.885, 1.0, -0.115), wall_color)
	# Plinthes et couronnement côté intérieur, alignés sur les murs d'origine.
	PropFactory.box(root, Vector3(13.80, 0.14, 0.03), Vector3(0.0, 0.19, 3.755), base_color)
	PropFactory.box(root, Vector3(0.03, 0.14, 7.54), Vector3(6.755, 0.19, -0.115), base_color)
	PropFactory.box(root, Vector3(14.0, 0.08, 0.25), Vector3(0.0, 1.96, 3.875), cap_color)
	PropFactory.box(root, Vector3(0.25, 0.08, 7.77), Vector3(6.875, 1.96, -0.115), cap_color)

func _build_room_node(room: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Room_" + str(room.id)
	root.position = Vector3(room.pos.x, 0.0, room.pos.y)
	var unlocked: bool = game.unlocked_rooms.has(room.id)
	var accent: Color = room.accent
	var exterior: bool = bool(room.exterior)
	if not unlocked:
		# Pièce non débloquée façon PET : coque vide normale + marquage au sol bleu
		# translucide à panneau turquoise, pictogramme et nom peint (aucun cadenas flottant).
		var room_id := str(room.id)
		if exterior:
			_build_lot_slab(root, room_id, accent, false)
			_build_locked_floor_marking(root, room, 0.148, true)
		elif _add_apk_room_shell(root, room_id):
			_build_locked_floor_marking(root, room, 0.145, false, true)
		else:
			var sc_locked: Node3D = SC.raw("room_locked")
			if sc_locked != null:
				root.add_child(sc_locked)
				SC.apply_palette(sc_locked, {"accent": {"color": accent, "roughness": 0.5}})
				_build_locked_floor_marking(root, room, 0.145, false)
			else:
				_build_locked_room_shell(root, accent)
				_build_locked_floor_marking(root, room, 0.108, false)
		return root
	# Pièce débloquée
	if exterior:
		_build_lot_slab(root, str(room.id), accent, true)
		return root
	# Coque de pièce TV Empire (APK), repli Sculta puis procédural.
	var floor_col: Color = room.floor
	var wall_col := Color(0.34, 0.40, 0.47).lerp(floor_col.lightened(0.2), 0.20)
	var apk_shell := _add_apk_room_shell(root, str(room.id))
	var shell: Node3D = null if apk_shell else SC.raw("room_shell")
	if apk_shell:
		pass
	elif shell != null:
		root.add_child(shell)
		SC.apply_palette(shell, {
			"floor_base": floor_col.darkened(0.55),
			"floor_a": {"color": floor_col.lightened(0.15), "metallic": 0.0, "roughness": 0.48},
			"floor_b": {"color": floor_col.lightened(0.05), "metallic": 0.0, "roughness": 0.48},
			"accent": {"color": accent.darkened(0.10), "roughness": 0.5},
			"accent_band": {"color": accent.darkened(0.05), "roughness": 0.5},
			"wall": {"color": wall_col, "roughness": 0.8},
			"wall_dark": {"color": wall_col.darkened(0.30), "roughness": 0.8},
		})
	else:
		# Repli procédural identique à room_shell.sculta : emprise stricte 14 × 8, plinthe,
		# dalle, damier 8 × 4, bordures d'accent, murs bas, plinthe murale et bandeau.
		var shell_wall_dark := wall_col.darkened(0.30)
		PropFactory.box(root, Vector3(13.9, 0.10, 7.9), Vector3(0, -0.05, 0), shell_wall_dark)
		PropFactory.box(root, Vector3(13.9, 0.103, 7.9), Vector3(0, 0.0515, 0), floor_col.darkened(0.55))
		var tile_a_mat := PropFactory.mat(floor_col.lightened(0.15), 0.0, 0.48)
		var tile_b_mat := PropFactory.mat(floor_col.lightened(0.05), 0.0, 0.48)
		for ix in 8:
			for iz in 4:
				var tx := -5.95 + float(ix) * 1.70
				var tz := -2.85 + float(iz) * 1.90
				var is_a := (ix + iz) % 2 == 0
				PropFactory.box(root, Vector3(1.56, 0.016, 1.76), Vector3(tx, 0.111, tz), Color.WHITE, Vector3.ZERO, tile_a_mat if is_a else tile_b_mat)
		for sx in [-6.765, 6.765]:
			PropFactory.box(root, Vector3(0.07, 0.020, 7.46), Vector3(sx, 0.113, 0), accent.darkened(0.10))
		PropFactory.box(root, Vector3(13.46, 0.020, 0.07), Vector3(0, 0.113, -3.765), accent.darkened(0.10))
		PropFactory.box(root, Vector3(14.0, 1.536, 0.20), Vector3(0, 0.871, 3.90), wall_col)
		PropFactory.box(root, Vector3(13.6, 0.22, 0.07), Vector3(0, 0.213, 3.765), shell_wall_dark)
		PropFactory.box(root, Vector3(14.0, 0.18, 0.12), Vector3(0, 1.549, 3.74), accent.darkened(0.05))
		for sx in [-6.90, 6.90]:
			PropFactory.box(root, Vector3(0.20, 0.72, 7.60), Vector3(sx, 0.463, 0), wall_col)
		PropFactory.box(root, Vector3(14.0, 0.24, 0.20), Vector3(0, 0.223, -3.90), wall_col)
		for sx in [-6.88, 6.88]:
			PropFactory.box(root, Vector3(0.24, 0.10, 7.60), Vector3(sx, 0.873, 0), accent.darkened(0.05))
	# Cadres muraux réservés aux coques de repli (Sculta / procédural), sans plaque texte 3D.
	if not apk_shell:
		var art_models := ["P00_office_picture_02", "P08_maintenance_poster", "P07_visitroom_picture_06_lvl_04-05"]
		var art_pick := absi(str(room.id).hash()) % art_models.size()
		_place_apk_fit(root, str(art_models[art_pick]), 0.82, 0.09, 0.70, 180.0, Vector3(-4.95, 0.95, 3.75))
		_place_apk_fit(root, str(art_models[(art_pick + 1) % art_models.size()]), 0.82, 0.09, 0.70, 180.0, Vector3(4.95, 0.95, 3.75))
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.9, 0.2)
	l.light_color = Color(1.0, 0.90, 0.76).lerp(accent.lightened(0.25), 0.25)
	l.light_energy = 0.62
	l.omni_range = 10.0
	l.shadow_enabled = false
	root.add_child(l)
	# Décor fixe léger propre à la pièce (2 à 4 pièces APK, sans surcharge)
	_add_sparse_room_decor(root, str(room.id), accent)
	# Mobilier acheté (APK quand un modèle adapté existe, sinon procédural)
	var owned: Dictionary = game.room_items.get(room.id, {})
	for item in game.room_build_items(room.id):
		if not owned.has(item.id):
			continue
		var prop := _create_room_item_prop(item)
		prop.position = Vector3(item.local.x, 0.12, item.local.y)
		root.add_child(prop)
	if not exterior:
		# La boutique principale (coque shop) garde ses propres tapis et son enseigne ;
		# le marquage au sol ne s'applique qu'aux pièces annexes débloquées.
		_build_room_floor_marking(root, room, accent, 0.145 if apk_shell else 0.135)
	return root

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
	var mat := _make_floor_plane(marking, Vector2(half_w * 2.0, half_d * 2.0), Vector3(0, y, 0), Color(0.075, 0.20, 0.43, 0.78), "LockedFloorMat")
	var mat_override := mat.material_override as StandardMaterial3D
	if mat_override != null:
		mat_override.render_priority = 1
	var cx := 0.0
	if rid == "reception" and apk_shell:
		# Le muret du comptoir (coque APK tv_cleaners_zone_01) occupe le côté droit :
		# le marquage décale de 3 cases vers la gauche, la zone dégagée de la pièce.
		cx = float(RECEPTION_MARKING_OFFSET_CELLS) * cell
	_make_floor_rounded_rect(marking, 7.0 * cell, 5.0 * cell, 0.95 * cell, Vector3(cx, y + 0.006, 0.0), Color(0.22, 0.74, 0.66, 0.18), "LockedFloorHalo", 2)
	_make_floor_rounded_rect(marking, 6.0 * cell, 4.0 * cell, 0.62 * cell, Vector3(cx, y + 0.012, 0.0), Color(0.17, 0.57, 0.54, 0.66), "LockedFloorPanel", 3)
	# Petits pixels blancs aux centres des cases autour du panneau, comme sur la référence PET.
	var pixel_mat := _floor_gfx_material(Color(0.94, 1.0, 1.0, 0.86))
	pixel_mat.render_priority = 4
	var pixels := [[-4.5, 0.5, 0.30], [3.5, -0.5, 0.24], [-2.5, 2.5, 0.22], [2.5, 2.5, 0.26], [1.5, -2.5, 0.20], [-1.5, -2.5, 0.24]]
	for raw_px in pixels:
		var px: Array = raw_px
		_make_floor_plane(marking, Vector2(float(px[2]) * cell, float(px[2]) * cell), Vector3(float(px[0]) * cell, y + 0.016, float(px[1]) * cell), Color.WHITE, "LockedFloorPixel", pixel_mat)
	var green_mat := _floor_gfx_material(Color(0.32, 0.82, 0.62, 0.55))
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
	_make_floor_rounded_rect(marking, 2.0 * cell, 2.0 * cell, 0.42 * cell, Vector3(cx, y + 0.018, 1.0 * cell), Color(0.42, 0.86, 0.82, 0.55), "LockedFloorPictoPlate", 4)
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

func _build_lot_slab(root: Node3D, room_id: String, accent: Color, unlocked: bool) -> float:
	## Parcelles extérieures épurées : dalle de parking ou de livraison, sans véhicule.
	## Verrouillée, la parcelle ne peint ni lignes blanches ni bande jaune : le tapis bleu nuit
	## du marquage ne laisse rien transparaître. Renvoie la hauteur de référence (1,92 m).
	var is_parking := room_id.begins_with("parking")
	var base_col := Color(0.24, 0.27, 0.32) if is_parking else Color(0.36, 0.39, 0.43)
	PropFactory.box(root, Vector3(13.9, 0.14, 7.9), Vector3(0, 0.035, 0), accent.darkened(0.38 if unlocked else 0.48))
	# Dalle propre : parking (verrouillé ou non) et livraison.
	PropFactory.box(root, Vector3(13.3, 0.03, 7.3), Vector3(0, 0.095, 0), base_col if unlocked else base_col.darkened(0.22))
	if is_parking:
		if unlocked:
			# Lignes blanches des places, ligne centrale et bande jaune de rive :
			# masquées sous le marquage bleu nuit quand la parcelle est verrouillée.
			for i in 4:
				PropFactory.box(root, Vector3(5.75, 0.010, 0.10), Vector3(-3.575, 0.116, [-3.7, -1.225, 1.225, 3.7][i]), Color(0.88, 0.90, 0.93), Vector3.ZERO, null, "LotStallLine_%d" % i)
			PropFactory.box(root, Vector3(0.10, 0.010, 7.50), Vector3(-0.70, 0.116, 0.0), Color(0.88, 0.90, 0.93), Vector3.ZERO, null, "LotCenterLine")
			PropFactory.box(root, Vector3(0.45, 0.016, 7.3), Vector3(-6.42, 0.116, 0.0), Color(0.98, 0.74, 0.24), Vector3.ZERO, null, "LotYellowBand")
	else:
		if unlocked:
			# Bande jaune et bandes noires du quai : masquées sous le marquage bleu nuit verrouillé.
			PropFactory.box(root, Vector3(13.2, 0.022, 0.22), Vector3(0, 0.118, -3.42), Color(0.98, 0.74, 0.24), Vector3.ZERO, null, "LotDockStrip")
			for i in 9:
				PropFactory.box(root, Vector3(0.60, 0.012, 0.23), Vector3(-5.8 + float(i) * 1.45, 0.134, -3.42), Color(0.10, 0.11, 0.14), Vector3(0, 28, 0), null, "LotDockHatch_%d" % i)
			# Deux palettes et un carton APK suffisent à identifier la zone de livraison.
			_place_apk_fit(root, "P06_building_brick_pallet", 1.05, 0.95, 0.92, 0.0, Vector3(2.55, 0.11, 1.9))
			_place_apk_fit(root, "P00_building_cement_pallet_b", 1.0, 0.78, 0.70, 0.0, Vector3(2.5, 0.11, 0.45))
			_place_apk_fit(root, "police:ps_01_obj_box_big", 0.78, 0.74, 0.72, 12.0, Vector3(-1.8, 0.11, 1.6))
	return 1.92

func _add_sparse_room_decor(root: Node3D, room_id: String, accent: Color) -> void:
	## Décor fixe léger : tapis d'accent, liserés de sol et 2 à 4 pièces APK par salle.
	## Les coques TV Empire fournissent déjà murs, portes et sol.
	match room_id:
		"main_workshop":
			_make_room_rug(root, Vector3(0.0, 0, -2.55), 2.6, 1.15, Color(0.86, 0.44, 0.14), Color(1.0, 0.82, 0.32))
			_make_room_rug(root, Vector3(3.9, 0, 1.35), 3.2, 1.7, accent.darkened(0.40), accent.lightened(0.32))
			PropFactory.box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.55), accent.lightened(0.22))
			return
		"reception":
			_make_room_rug(root, Vector3(2.0, 0, -1.35), 4.6, 2.2, accent.darkened(0.38), accent.lightened(0.30))
			PropFactory.box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22))
		_:
			_make_room_rug(root, Vector3(0.0, 0, -1.45), 4.8, 2.2, accent.darkened(0.42), accent.lightened(0.30))
			PropFactory.box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22))
	match room_id:
		"reception":
			_place_plant_choice(root, "hotel:hq_construction_plant_02", 0.92, 0.92, 1.45, 25.0, Vector3(-5.9, 0.12, 2.95), Color(0.25, 0.63, 0.35), 0.95, 0)
			if _place_apk_fit(root, "hotel:hq_interior_armchair_2", 2.0, 0.94, 0.96, 180.0, Vector3(-3.9, 0.12, 3.25)) == null:
				_place_kenney_fit(root, "furniture", "loungeSofa", 2.0, 0.94, 0.96, 180.0, Vector3(-3.9, 0.12, 3.25))
			if _place_apk_fit(root, "police:ps_01_obj_bookcase_03", 1.05, 0.58, 1.86, 180.0, Vector3(4.4, 0.12, 3.35)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(4.4, 0.12, 3.35))
			if _place_apk_fit(root, "hotel:hq_marketing_lowtable_01", 0.98, 0.62, 0.48, 0.0, Vector3(1.45, 0.12, -1.45)) == null:
				_place_kenney_fit(root, "furniture", "tableCoffeeGlass", 0.95, 0.62, 0.46, 0.0, Vector3(1.45, 0.12, -1.45))
		"office":
			_place_plant_choice(root, "hotel:h1_plant_1", 1.0, 1.0, 1.45, 30.0, Vector3(-6.0, 0.12, 2.9), Color(0.26, 0.64, 0.36), 0.88, 1)
			if _place_apk_fit(root, "police:ps_01_obj_labshelf_02", 1.55, 0.60, 1.86, 180.0, Vector3(-4.5, 0.12, 3.25)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosedWide", 1.62, 0.60, 1.86, 180.0, Vector3(-4.5, 0.12, 3.25))
			if _place_apk_uniform(root, "tv:tv_office_trophy_01", 0.34, 0.34, 0.44, 180.0, Vector3(-4.5, 1.98, 3.25)) == null:
				PropFactory.cyl(root, 0.07, 0.05, 0.24, Vector3(-4.5, 2.10, 3.25), COL_GOLD, Vector3.ZERO, null, 12)
		"break_room":
			_place_plant_choice(root, "police:ps_01_obj_plant_c_01", 0.92, 0.92, 1.35, 20.0, Vector3(-6.0, 0.12, 2.9), Color(0.27, 0.65, 0.37), 0.86, 2)
			if _place_apk_fit(root, "tv:tv_dressing_fridge_01_01", 1.0, 0.85, 2.02, 180.0, Vector3(5.85, 0.12, 3.05)) == null:
				_place_kenney_fit(root, "furniture", "kitchenFridgeLarge", 1.0, 0.85, 2.05, 180.0, Vector3(5.85, 0.12, 3.05))
			if _place_apk_uniform(root, "hotel:hq_construction_water", 0.52, 0.50, 0.52, 15.0, Vector3(4.7, 0.12, 2.6)) == null:
				PropFactory.box(root, Vector3(0.44, 0.28, 0.36), Vector3(4.7, 0.26, 2.6), Color(0.34, 0.62, 0.88))
			_place_apk_screen(root, "empire_show_comedy", 1.30, 0.78, Vector3(0.0, 1.32, 3.62))
		"showroom":
			_place_plant_choice(root, "hotel:h1_plant_1", 1.05, 1.05, 1.5, 20.0, Vector3(-6.0, 0.12, 2.95), Color(0.25, 0.66, 0.38), 0.95, 0)
			if _place_apk_fit(root, "police:ps_01_obj_sofa", 2.2, 0.95, 0.92, 180.0, Vector3(-3.8, 0.12, 3.25)) == null:
				_place_kenney_fit(root, "furniture", "loungeDesignSofa", 2.2, 0.95, 0.95, 180.0, Vector3(-3.8, 0.12, 3.25))
			_place_apk_screen(root, "empire_show_news", 1.36, 0.88, Vector3(2.0, 1.34, 3.62))
			_place_apk_screen(root, "empire_show_award", 1.36, 0.88, Vector3(4.1, 1.34, 3.62))
		"laboratory":
			_place_plant_choice(root, "hotel:h2_room_deco_lvl_03_plant", 0.92, 0.92, 1.35, 40.0, Vector3(-6.0, 0.12, 2.95), Color(0.24, 0.62, 0.36), 0.90, 1)
			if _place_apk_fit(root, "police:ps_01_obj_labshelf_02", 1.05, 0.58, 1.86, 180.0, Vector3(6.15, 0.12, -2.2)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(6.15, 0.12, -2.2))
			if _place_apk_uniform(root, "hotel:hq_laboratory_weldingmachine", 0.55, 0.55, 0.92, 25.0, Vector3(6.0, 0.12, 2.0)) == null:
				_place_apk_fit(root, "P07_workshop_lab_science_lvl_09", 0.62, 0.55, 0.92, 25.0, Vector3(6.0, 0.12, 2.0))
		"premium_lab":
			_place_plant_choice(root, "hotel:h1_plant_1", 0.95, 0.95, 1.4, 0.0, Vector3(-6.0, 0.12, 2.95), Color(0.27, 0.62, 0.38), 0.9, 2)
			if _place_apk_fit(root, "police:ps_01_obj_locker_06_01", 0.92, 0.64, 1.86, 180.0, Vector3(5.1, 0.12, 3.2)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 0.92, 0.64, 1.86, 180.0, Vector3(5.1, 0.12, 3.2))
			_place_apk_screen(root, "empire_show_award", 1.20, 0.80, Vector3(0.6, 1.30, 3.62))
		"storage":
			_place_plant_choice(root, "police:ps_01_obj_plant_c_01", 0.86, 0.86, 1.25, 10.0, Vector3(-6.0, 0.12, 2.95), Color(0.26, 0.60, 0.34), 0.84, 0)
			if _place_apk_fit(root, "police:ps_01_obj_box_big", 0.92, 0.86, 0.88, 8.0, Vector3(-6.1, 0.12, 1.25)) == null:
				_place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.92, 0.86, 0.88, 8.0, Vector3(-6.1, 0.12, 1.25))
			if _place_apk_fit(root, "police:ps_01_obj_locker_06_01", 0.82, 0.64, 1.86, 180.0, Vector3(6.15, 0.12, -1.75)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 0.82, 0.64, 1.86, 180.0, Vector3(6.15, 0.12, -1.75))
			if _place_apk_fit(root, "chief:props_armory_cabinet_1_1", 0.98, 0.62, 1.86, 180.0, Vector3(6.15, 0.12, -0.45)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosedDoors", 0.98, 0.62, 1.86, 180.0, Vector3(6.15, 0.12, -0.45))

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

func _make_apk_workstation(desk_name: String, desk_w: float, desk_d: float, desk_h: float, monitor_name: String, mon_w: float, mon_d: float, mon_h: float, tower_name: String = "") -> Node3D:
	## Poste de travail assemblé : bureau APK + écran/clavier posé dessus + tour au sol.
	## Renvoie null si le bureau manque (l'appelant garde son repli Kenney / Prison).
	var desk := APK.boxed_model(desk_name, desk_w, desk_d, desk_h, 180.0)
	if desk == null:
		return null
	var root := Node3D.new()
	root.name = "ApkWorkstation"
	root.add_child(desk)
	var screen := APK.fitted_model(monitor_name, mon_w, mon_d, mon_h, 180.0)
	if screen != null:
		screen.position = Vector3(0.0, desk_h - 0.02, 0.06)
		root.add_child(screen)
	if tower_name != "":
		var tower := APK.fitted_model(tower_name, 0.26, 0.34, 0.46, 180.0)
		if tower != null:
			tower.position = Vector3(desk_w * 0.5 + 0.18, 0.0, 0.12)
			root.add_child(tower)
	return root

func _create_room_item_prop(item: Dictionary) -> Node3D:
	## Mobilier acheté : un module s'achète une seule fois, sans niveau.
	return _create_room_item_base(item)

func _create_room_item_base(item: Dictionary) -> Node3D:
	## Mobilier acheté : modèles Kenney (Furniture Kit) ou APK adaptés (matériel de labo),
	## repli procédural si aucun GLB n'est disponible.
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
				var rack := APK.boxed_model("P01_warehouse_shelving", 1.55 * clampf(sc.x, 1.0, 1.15), 0.55, 1.78, 180.0)
				if rack != null:
					root.add_child(rack)
					return root
				var wide := KN.fitted("furniture", "bookcaseClosedWide", 1.85, 0.62, 1.78, 180.0)
				if wide != null:
					root.add_child(wide)
					return root
			var apk_shelf := APK.boxed_model("police:ps_01_obj_labshelf_02", 1.50, 0.58, 1.86, 180.0)
			if apk_shelf != null:
				root.add_child(apk_shelf)
				return root
			var bookcase := KN.fitted("furniture", "bookcaseClosedWide" if absi(id.hash()) % 2 == 0 else "bookcaseClosed", 1.55, 0.62, 1.86, 180.0)
			if bookcase != null:
				root.add_child(bookcase)
				return root
			var apk: Node3D = null
			var picks := ["P07_mantainance_shelf_lvl_5-6", "P08_mantainance_shelf_lvl_04_part_01"]
			apk = APK.boxed_model(str(picks[absi(id.hash()) % picks.size()]), 1.22, 0.56, 1.86, 90.0)
			if apk != null:
				root.add_child(apk)
				return root
		"cabinet":
			if id == "break_coffee":
				var base := KN.fitted("furniture", "kitchenCabinet", 1.0, 0.82, 0.95, 180.0)
				if base != null:
					root.add_child(base)
					var base_h: float = (base.get_meta("model_size", Vector3(0, 0.82, 0)) as Vector3).y
					var coffee_apk := APK.boxed_model("hotel:hq_construction_coffeemaker", 0.56, 0.46, 0.60, 180.0)
					if coffee_apk != null:
						coffee_apk.position = Vector3(-0.10, base_h, 0.0)
						root.add_child(coffee_apk)
						return root
					var coffee := KN.fitted("furniture", "kitchenCoffeeMachine", 0.52, 0.56, 0.62, 180.0)
					if coffee != null:
						coffee.position = Vector3(0.0, base_h, 0.02)
						root.add_child(coffee)
					return root
				var cafe := APK.boxed_model("P08_reception_decoration_vendingmachine", 0.85, 0.78, 1.88, 180.0)
				if cafe != null:
					root.add_child(cafe)
					return root
			var cabinet_apk_name := "chief:props_armory_cabinet_1_1" if id == "tool_cabinet" else "police:ps_01_obj_locker_06_01"
			var cabinet_apk := APK.boxed_model(cabinet_apk_name, 0.98, 0.60, 1.88, 180.0)
			if cabinet_apk != null:
				root.add_child(cabinet_apk)
				return root
			var cabinet_k := KN.fitted("furniture", "bookcaseClosedDoors" if id == "tool_cabinet" else "bookcaseClosed", 1.02, 0.60, 1.88, 180.0)
			if cabinet_k != null:
				root.add_child(cabinet_k)
				return root
			var locker := APK.boxed_model("P08_jail_locker_lvl_04", 0.98, 0.55, 1.78, 180.0)
			if locker != null:
				root.add_child(locker)
				return root
		"counter":
			root.add_child(_create_shop_counter(sc, color, game.cash_desk_level if game != null else 0))
			return root
		"table":
			if id == "showcase_pedestal":
				root.add_child(_create_showcase_pedestal(sc))
				return root
			if id == "office_desk":
				var hq_desk := APK.boxed_model("hotel:hq_management_desk", 1.95, 0.92, 0.92, 180.0)
				if hq_desk != null:
					root.add_child(hq_desk)
					return root
				root.add_child(_create_office_desk())
				return root
			if id == "break_sofa":
				var apk_sofa := APK.boxed_model("police:ps_01_obj_sofa_02", 2.05, 0.86, 0.88, 180.0)
				if apk_sofa != null:
					root.add_child(apk_sofa)
					return root
				var sofa := KN.fitted("furniture", "loungeSofa", 2.05, 0.94, 0.98, 180.0)
				if sofa != null:
					root.add_child(sofa)
					return root
				var couch := APK.boxed_model("P07_visitroom_couch_lvl_04", 2.05, 0.86, 0.86, 180.0)
				if couch != null:
					root.add_child(couch)
					return root
			elif id == "break_table":
				var apk_table := APK.boxed_model("hotel:h1_rte_table", 1.55, 0.92, 0.84, 180.0)
				if apk_table != null:
					root.add_child(apk_table)
					if _place_apk_uniform(root, "hotel:h1_rte_chair", 0.56, 0.56, 0.86, 90.0, Vector3(-0.92, 0.0, 0.08)) == null:
						_place_kenney_fit(root, "furniture", "chairDesk", 0.56, 0.56, 0.86, 90.0, Vector3(-0.92, 0.0, 0.08))
					if _place_apk_uniform(root, "hotel:h1_rte_chair", 0.56, 0.56, 0.86, -90.0, Vector3(0.92, 0.0, 0.08)) == null:
						_place_kenney_fit(root, "furniture", "chairDesk", 0.56, 0.56, 0.86, -90.0, Vector3(0.92, 0.0, 0.08))
					return root
				var table_k := KN.fitted("furniture", "tableCloth", 1.72, 1.06, 0.86, 180.0)
				if table_k != null:
					root.add_child(table_k)
					return root
				var desk := APK.boxed_model("P08_jail_desk_lvl_05", 1.62, 0.94, 1.10, 180.0)
				if desk != null:
					root.add_child(desk)
					return root
			else:
				var apk_worktable := APK.boxed_model("police:ps_01_obj_lab_desk_01", 1.74, 0.90, 0.92, 180.0)
				if apk_worktable != null:
					root.add_child(apk_worktable)
					return root
				var worktable := KN.fitted("furniture", "table" if id == "storage_worktable" else "desk", 1.74, 0.90, 1.00, 180.0)
				if worktable != null:
					root.add_child(worktable)
					return root
				var lab_desk := APK.boxed_model("P07_workshop_lab_desk_lvl_03", 1.72, 0.88, 1.04, 180.0)
				if lab_desk != null:
					root.add_child(lab_desk)
					return root
		"monitor":
			if id == "premium_microscope":
				var micro_apk := APK.boxed_model("police:ps_01_obj_microscope_02_01", 0.76, 0.72, 1.22, 180.0)
				if micro_apk != null:
					root.add_child(micro_apk)
					return root
				var micro := APK.boxed_model("P07_workshop_lab_science_lvl_09", 0.76, 0.76, 1.22, 180.0)
				if micro != null:
					root.add_child(micro)
					return root
			var ws: Node3D = null
			if id == "reception_register":
				ws = _make_apk_workstation("hotel:hq_management_desk", 1.38, 0.72, 0.86, "hotel:h5_reception_computer_lvl_01", 0.62, 0.38, 0.46, "")
			elif id == "office_computer":
				ws = _make_apk_workstation("police:ps_01_obj_desk_01", 1.46, 0.72, 0.88, "hotel:hq_laboratory_computer_05", 0.64, 0.38, 0.48, "police:ps_01_obj_computer_lvl_03_tower")
			else:
				ws = _make_apk_workstation("police:ps_01_obj_lab_desk_01", 1.55, 0.80, 0.90, "hotel:hq_laboratory_computer_05", 0.60, 0.36, 0.46, "police:ps_01_obj_computer_lvl_03_tower")
			if ws != null:
				root.add_child(ws)
				return root
			## Poste informatique Kenney : bureau, écran et clavier.
			var wdesk := KN.fitted("furniture", "desk", 1.30, 0.66, 0.86, 180.0)
			if wdesk != null:
				root.add_child(wdesk)
				var screen := KN.fitted("furniture", "computerScreen", 0.66, 0.14, 0.46, 180.0)
				if screen != null:
					screen.position = Vector3(0.0, 0.62, 0.05)
					root.add_child(screen)
				var keyboard := KN.fitted("furniture", "computerKeyboard", 0.50, 0.22, 0.06, 180.0)
				if keyboard != null:
					keyboard.position = Vector3(0.0, 0.625, -0.09)
					root.add_child(keyboard)
				return root
			var console_model := APK.boxed_model("P07_workshop_lab_supercomputer_lvl_03", 1.34 if id == "reception_register" else 1.52, 0.60, 1.02, 180.0)
			if console_model != null:
				root.add_child(console_model)
				return root
		"machine":
			var sci := APK.boxed_model("P07_workshop_lab_science_lvl_10" if id == "lab_diagnostic" else "P07_workshop_lab_science_lvl_09", 1.02, 0.92, 1.56, 180.0)
			if sci != null:
				root.add_child(sci)
				return root
		"chair":
			var chair_apk := APK.boxed_model("hotel:h2_office_armchair", 0.66, 0.64, 0.98, 180.0)
			if chair_apk != null:
				root.add_child(chair_apk)
				return root
			var chair_k := KN.fitted("furniture", "chairDesk", 0.64, 0.60, 0.98, 180.0)
			if chair_k != null:
				root.add_child(chair_k)
				return root
			var chair := APK.boxed_model("P08_visitroom_chair_lvl_01", 0.62, 0.60, 0.94, 180.0)
			if chair != null:
				root.add_child(chair)
				return root
		"box":
			var big_box := APK.boxed_model("police:ps_01_obj_box_big", 0.92, 0.82, 0.86, 6.0)
			if big_box != null:
				big_box.position = Vector3(-0.16, 0.0, 0.06)
				root.add_child(big_box)
				var tv_box := APK.boxed_model("tv:tv_breakroom_box", 0.56, 0.50, 0.52, -18.0)
				if tv_box != null:
					tv_box.position = Vector3(0.52, 0.0, -0.28)
					root.add_child(tv_box)
				var tv_box2 := APK.boxed_model("tv:tv_maintenance_box_01_01", 0.48, 0.44, 0.42, 32.0)
				if tv_box2 != null:
					tv_box2.position = Vector3(0.10, 0.0, 0.62)
					root.add_child(tv_box2)
				return root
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
			var pal := APK.boxed_model("P06_building_brick_pallet", 1.0, 0.86, 0.9, 0.0)
			if pal != null:
				root.add_child(pal)
				return root
		"plant":
			var plant_picks := ["hotel:hq_construction_plant_02", "hotel:h1_plant_1", "hotel:h2_room_deco_lvl_03_plant", "police:ps_01_obj_plant_c_01", "tv:tv_office_plant_01"]
			var pick := str(plant_picks[absi(id.hash()) % plant_picks.size()])
			var plant_sc := clampf(sc.x, 0.72, 1.1)
			if _place_apk_uniform(root, pick, 0.95 * plant_sc, 0.95 * plant_sc, 1.4 * clampf(plant_sc, 0.72, 1.05), float((absi(id.hash()) / 3) % 4) * 45.0, Vector3.ZERO) != null:
				return root
			root.add_child(_make_potted_plant(color, clampf(sc.x, 0.72, 1.0), absi(id.hash()) % 3))
			return root
	root.add_child(PropFactory.create_room_prop(type, color, sc))
	return root
