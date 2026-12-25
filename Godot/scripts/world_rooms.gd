extends "res://scripts/world_room_passages.gd"
## Pièces (coques, marquages au sol, décor sparse) et synchronisation des salles.
## La construction propre à chaque salle est déléguée aux modules de res://scripts/rooms/.

const DEFAULT_ROOM_MODULE := preload("res://scripts/rooms/room_module.gd")
## Pictogrammes blancs originaux des marquages au sol (générés par tools/gen_room_icons.py).
const ROOM_ICON_TEXTURES := {
	"room_default": preload("res://assets/ui/room_icons/room_default.png"),
	"room_workshop": preload("res://assets/ui/room_icons/room_workshop.png"),
	"room_reception": preload("res://assets/ui/room_icons/room_reception.png"),
	"room_office": preload("res://assets/ui/room_icons/room_office.png"),
	"room_break": preload("res://assets/ui/room_icons/room_break.png"),
	"room_lab": preload("res://assets/ui/room_icons/room_lab.png"),
	"room_premium_lab": preload("res://assets/ui/room_icons/room_premium_lab.png"),
	"room_showroom": preload("res://assets/ui/room_icons/room_showroom.png"),
	"room_storage": preload("res://assets/ui/room_icons/room_storage.png"),
	"room_delivery": preload("res://assets/ui/room_icons/room_delivery.png"),
	"room_parking": preload("res://assets/ui/room_icons/room_parking.png"),
}
const ROOM_MODULES := {
	"main_workshop": preload("res://scripts/rooms/room_workshop.gd"),
	"reception": preload("res://scripts/rooms/room_reception.gd"),
	"showroom": preload("res://scripts/rooms/room_showroom.gd"),
	"office": preload("res://scripts/rooms/room_office.gd"),
	"laboratory": preload("res://scripts/rooms/room_laboratory.gd"),
	"premium_lab": preload("res://scripts/rooms/room_premium_lab.gd"),
	"break_room": preload("res://scripts/rooms/room_break_room.gd"),
	"storage": preload("res://scripts/rooms/room_storage.gd"),
	"parking_part_1": preload("res://scripts/rooms/room_parking_part_1.gd"),
	"parking_part_2": preload("res://scripts/rooms/room_parking_part_2.gd"),
	"delivery_zone": preload("res://scripts/rooms/room_delivery_zone.gd"),
}

func _room_module(room_id: String):
	## Instance sans état du module de salle ; module de base si la salle est inconnue.
	var module_script = ROOM_MODULES.get(room_id, DEFAULT_ROOM_MODULE)
	return module_script.new()

# ───────────────────────────── Pièces, sols et marquages ─────────────────────────────

## Emprises des pièces pour la hauteur du sol (voir _floor_y_at dans shop_world.gd).
var _floor_room_bounds: Array = []


func _refresh_floor_room_bounds() -> void:
	## Emprises (min x, min z, max x, max z) des pièces annexes pour _floor_y_at.
	_floor_room_bounds.clear()
	if game == null or game.c.is_empty():
		return
	for room in game.c.rooms:
		if str(room.id) == "reception":
			continue
		var rp: Vector2 = room.pos
		_floor_room_bounds.append(Vector4(rp.x - 7.0, rp.y - 4.0, rp.x + 7.0, rp.y + 4.0))

func _sync_rooms(force: bool = false) -> void:
	if force:
		floor_markings.clear()
		_open_portal_keys.clear()
		_open_contour_keys.clear()
		_floor_room_bounds.clear()
		for id in room_nodes.keys():
			if is_instance_valid(room_nodes[id]):
				# Retiré de l'arbre avant la libération différée : le nœud reconstruit garde son nom « Room_<id> ».
				rooms_root.remove_child(room_nodes[id])
				room_nodes[id].queue_free()
		room_nodes.clear()
	for room in game.c.rooms:
		# L'Accueil est la pièce de base, toujours rendue par la coque Sculta map_shop à (0, 0).
		if str(room.id) == "reception":
			continue
		if room_nodes.has(room.id):
			continue
		var node := _build_room_node(room)
		rooms_root.add_child(node)
		room_nodes[room.id] = node
	_sync_room_passages(force)
	_apply_flat_shadow_policy(rooms_root)


const LOCKED_BASE := Color(0.30, 0.33, 0.37)
const LOCKED_DECK := Color(0.77, 0.79, 0.79)
const LOCKED_DECK_LOT := Color(0.34, 0.37, 0.41)
const LOCKED_CURB := Color(0.48, 0.52, 0.56)
const LOCKED_GLASS := Color(0.74, 0.86, 0.90, 0.20)

func _room_look_for(room: Dictionary) -> Dictionary:
	## Fusionne le thème de salle de content.gd avec des valeurs par défaut sûres.
	## Les modules sont indexés par identifiant de salle.
	var floor_col: Color = room.get("floor", Color(0.23, 0.27, 0.33))
	var accent: Color = room.get("accent", COL_ACCENT)
	var raw: Variant = room.get("look", {})
	var look: Dictionary = raw if raw is Dictionary else {}
	return {
		"floor": floor_col,
		"floor_alt": look.get("floor_alt", floor_col.lightened(0.08)),
		"wall": look.get("wall", floor_col.lightened(0.35)),
		"trim": look.get("trim", accent),
		"light": look.get("light", Color(1.0, 0.90, 0.76)),
		"light_energy": float(look.get("light_energy", 0.62)),
	}

func _build_locked_room_shell(root: Node3D, accent: Color, is_lot: bool = false) -> void:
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
	root.set_meta("room_accent", accent)
	var exterior: bool = bool(room.exterior)
	var look := _room_look_for(room)
	var unlock_now := unlocked and had_state and not was_unlocked
	if not unlocked:
		# Salle verrouillée sobre : dalle bornée + marquage diégétique, sans coque Sculta.
		_build_locked_room_shell(root, accent, exterior)
		_build_locked_floor_marking(root, room, 0.110, exterior)
		if unlock_now:
			_arm_unlock_fx(root)
		return root
	if exterior:
		_build_lot_slab(root, rid, look)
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
		# L'établi de l'Atelier est déjà porté par bench_visuals (évite un doublon visuel).
		if rid == "main_workshop" and str(item.id) == "workbench":
			continue
		var prop := _create_room_item_base(item)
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
	var trim: Color = look.get("trim", COL_ACCENT)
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

func _add_room_lighting(root: Node3D, look: Dictionary, accent: Color, rid: String) -> void:
	## Lumière principale par pièce + appoint d'accent maîtrisé (showroom, labos).
	var light_col: Color = look.get("light", Color(1.0, 0.90, 0.76))
	var l := OmniLight3D.new()
	l.name = "RoomLight"
	l.position = Vector3(0, 2.9, 0.2)
	l.light_color = light_col.lerp(accent.lightened(0.20), 0.15)
	l.light_energy = float(look.get("light_energy", 0.62))
	l.omni_range = 10.0
	l.omni_attenuation = 0.68
	l.light_specular = 0.30
	l.shadow_enabled = false
	root.add_child(l)
	var trim: Color = look.get("trim", accent)
	var accent_positions: Array = _room_module(rid).accent_light_positions()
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
	# Éclat lumineux bref au déblocage : la pièce s'allume avant de se stabiliser.
	var accent: Color = root.get_meta("room_accent", COL_ACCENT)
	var flash := OmniLight3D.new()
	flash.name = "UnlockLightFlash"
	flash.position = Vector3(0.0, 2.2, 0.0)
	flash.light_color = accent.lightened(0.32).lerp(Color(1.0, 0.90, 0.72), 0.38)
	flash.light_energy = 0.0
	flash.omni_range = 9.5
	flash.omni_attenuation = 1.25
	flash.shadow_enabled = false
	root.add_child(flash)
	var flash_tw := root.create_tween()
	flash_tw.tween_property(flash, "light_energy", 1.05, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash_tw.tween_property(flash, "light_energy", 0.0, 0.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flash_tw.tween_callback(flash.queue_free)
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

func _build_locked_floor_marking(root: Node3D, room: Dictionary, floor_y: float, is_lot: bool) -> void:
	## Pièce non débloquée façon PET : sol teinté bleu nuit translucide, panneau turquoise
	## à coins blancs et pictogramme blanc de la pièce (aucun texte 3D). Tout le gabarit est
	## exprimé en cases de la grille invisible et multiplié par cell_size (1 m actuellement) :
	## tapis 13 × 7 cases (12,8 × 6,8 pour les parcelles), halo 7 × 5, panneau 6 × 4 centré sur
	## le nœud de la pièce, plaque 2 × 2 centrée en (0, +1) case, coins aux angles du panneau,
	## pixels et taches de 0,5 case aux centres de cases. Seuls les décalages verticaux de
	## superposition restent en mètres. Le marquage reste sous le nom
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
	_make_floor_rounded_rect(marking, 7.0 * cell, 5.0 * cell, 0.95 * cell, Vector3(0, y + 0.006, 0.0), Color(0.50, 0.70, 0.72, 0.14), "LockedFloorHalo", 2)
	_make_floor_rounded_rect(marking, 6.0 * cell, 4.0 * cell, 0.62 * cell, Vector3(0, y + 0.012, 0.0), Color(0.24, 0.44, 0.47, 0.58), "LockedFloorPanel", 3)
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
		_make_floor_plane(marking, Vector2(0.5 * cell, 0.5 * cell), Vector3(float(gx) * cell, y + 0.015, 1.5 * cell), Color.WHITE, "LockedFloorPatch", green_mat)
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
			var px := float(sx) * hx
			var pz := float(sz) * hz
			_make_floor_box(frame, Vector3(arm, 0.02, thick), Vector3(px - float(sx) * (arm * 0.5 - thick * 0.5), fy, pz), corner_col, corner_mat)
			_make_floor_box(frame, Vector3(thick, 0.02, arm), Vector3(px, fy, pz - float(sz) * (arm * 0.5 - thick * 0.5)), corner_col, corner_mat)
	# Pictogramme blanc de la pièce, grand, sur une plaque 2 × 2 cases.
	var icon_tex: Texture2D = _room_floor_icon(rid)
	var icon_pos := Vector3(0, y + 0.024, 1.0 * cell)
	_make_floor_rounded_rect(marking, 2.0 * cell, 2.0 * cell, 0.42 * cell, Vector3(0, y + 0.018, 1.0 * cell), Color(0.42, 0.66, 0.66, 0.50), "LockedFloorPictoPlate", 4)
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
	var picto_local: Vector2 = _room_module(rid).floor_picto_local()
	var icon_tex: Texture2D = _room_floor_icon(rid)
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
	var frame_mat := ShaderMaterial.new()
	frame_mat.shader = ROOM_GLOW_SHADER
	frame_mat.render_priority = 3
	frame_mat.set_shader_parameter("glow_color", accent.lightened(0.42).lerp(Color(1.0, 0.97, 0.88), 0.35))
	frame_mat.set_shader_parameter("intensity", 1.25)
	frame_mat.set_shader_parameter("base_alpha", 0.82)
	frame_mat.set_shader_parameter("pulse_speed", 1.55)
	frame_mat.set_shader_parameter("pulse_amount", 0.10)
	frame_mat.set_shader_parameter("flow_speed", 0.20)
	frame_mat.set_shader_parameter("flow_amount", 0.30)
	frame_mat.set_shader_parameter("phase", float(absi(rid.hash()) % 628) * 0.01)
	frame_mat.set_shader_parameter("boost", 0.0)
	var by := y + 0.024
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = cx + sx * half
			var pz: float = cz + sz * half
			_flat_box(frame, Vector3(arm, 0.02, thick), Vector3(px - sx * (arm * 0.5 - thick * 0.5), by, pz), Color.WHITE, frame_mat, "FocusCornerH")
			_flat_box(frame, Vector3(thick, 0.02, arm), Vector3(px, by, pz - sz * (arm * 0.5 - thick * 0.5)), Color.WHITE, frame_mat, "FocusCornerV")
	floor_markings[rid] = marking

func _set_floor_focus(focused_id: String) -> void:
	## Affiche les coins blancs du marquage au sol de la pièce inspectée uniquement,
	## ainsi que le cadre de sélection doré autour de son emprise.
	for rid in floor_markings.keys():
		var marking = floor_markings[rid]
		if marking == null or not is_instance_valid(marking):
			continue
		var frame := (marking as Node).get_node_or_null("FocusFrame") as Node3D
		if frame != null:
			frame.visible = str(rid) == focused_id
	_update_room_contour_focus(focused_id)
	_update_selection_outline(focused_id)

func _ensure_selection_outline() -> void:
	## Cadre de sélection partagé (4 rails fins au ras du sol), construit à la demande.
	if selection_outline != null and is_instance_valid(selection_outline):
		return
	selection_outline = Node3D.new()
	selection_outline.name = "RoomSelectionOutline"
	selection_outline.visible = false
	add_child(selection_outline)
	_selection_outline_mat = ShaderMaterial.new()
	_selection_outline_mat.shader = SELECTION_SHADER
	_selection_outline_mat.render_priority = 3
	_selection_outline_mat.set_shader_parameter("outline_color", COL_GOLD)
	var rail_y := 1.02
	_selection_outline_mat.set_shader_parameter("pulse_speed", 1.75)
	_selection_outline_mat.set_shader_parameter("flow_speed", 0.12)
	_selection_outline_mat.set_shader_parameter("flow_amount", 0.26)
	for spec in [
		[Vector3(13.52, 0.075, 0.075), Vector3(0, rail_y, 3.75), "RailNorth"],
		[Vector3(13.52, 0.075, 0.075), Vector3(0, rail_y, -3.75), "RailSouth"],
		[Vector3(0.075, 0.075, 7.40), Vector3(-6.76, rail_y, 0), "RailWest"],
		[Vector3(0.075, 0.075, 7.40), Vector3(6.76, rail_y, 0), "RailEast"],
	]:
		var rail := PropFactory.box(selection_outline, spec[0], spec[1], Color.WHITE, Vector3.ZERO, _selection_outline_mat, str(spec[2]))
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Quatre éclats d'angle pour souligner la sélection sans alourdir le cadre.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner := PropFactory.box(selection_outline, Vector3(0.20, 0.085, 0.20), Vector3(float(sx) * 6.72, rail_y + 0.006, float(sz) * 3.72), Color.WHITE, Vector3(0.0, 45.0, 0.0), _selection_outline_mat, "SelectionCorner")
			corner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _update_selection_outline(focused_id: String) -> void:
	var room: Dictionary = game.room_def(focused_id) if (game != null and focused_id != "") else {}
	if room.is_empty():
		if selection_outline != null and is_instance_valid(selection_outline):
			selection_outline.visible = false
		return
	_ensure_selection_outline()
	var rp: Vector2 = room.pos
	selection_outline.position = Vector3(rp.x, 0.0, rp.y)
	var accent: Color = room.get("accent", COL_ACCENT)
	_selection_outline_mat.set_shader_parameter("outline_color", accent.lightened(0.40).lerp(COL_GOLD, 0.42))
	_selection_outline_mat.set_shader_parameter("base_alpha", 0.56)
	_selection_outline_mat.set_shader_parameter("strength", 0.94)
	selection_outline.visible = true

func get_selection_outline() -> Node3D:
	return selection_outline

func _room_floor_icon(room_id: String) -> Texture2D:
	## Pictogramme original blanc de la pièce (assets/ui/room_icons) pour le marquage au sol.
	return ROOM_ICON_TEXTURES.get(GameContent.room_icon_key(room_id), null) as Texture2D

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

func _build_lot_slab(root: Node3D, room_id: String, look: Dictionary) -> void:
	## Parcelles extérieures débloquées : dalle 13,9 × 7,9 m teintée et mobilée par le module de la salle.
	var module = ROOM_MODULES.get(room_id, ROOM_MODULES["delivery_zone"]).new()
	var colors: Dictionary = module.lot_slab_colors()
	var base_col: Color = colors.get("base", Color(0.27, 0.29, 0.32))
	var deck_col: Color = colors.get("deck", Color(0.40, 0.43, 0.46))
	_flat_box(root, Vector3(13.9, 0.14, 7.9), Vector3(0, 0.035, 0), base_col.darkened(0.15), null, "LotBase")
	_flat_box(root, Vector3(13.3, 0.03, 7.3), Vector3(0, 0.095, 0), deck_col, null, "LotDeck")
	module.build_lot(self, root, look)

func _floor_paint_rot(root: Node3D, w: float, d: float, x: float, z: float, color: Color, node_name: String, angle_deg: float) -> MeshInstance3D:
	return _flat_box(root, Vector3(w, 0.007, d), Vector3(x, 0.122, z), color, null, node_name, Vector3(0, angle_deg, 0))

func _add_wall_panel(root: Node3D, x: float, y: float, w: float, h: float, fill: Color, frame: Color, node_name: String, z: float = 3.69) -> void:
	_flat_box(root, Vector3(w + 0.12, h + 0.12, 0.06), Vector3(x, y, z), frame, null, node_name + "_Frame")
	_flat_box(root, Vector3(w, h, 0.07), Vector3(x, y, z - 0.025), fill, null, node_name)

func _add_wall_screen(root: Node3D, x: float, y: float, w: float, h: float, glow: Color, node_name: String) -> void:
	_flat_box(root, Vector3(w + 0.16, h + 0.16, 0.06), Vector3(x, y, 3.68), Color(0.11, 0.13, 0.16), null, node_name + "_Frame")
	_flat_box(root, Vector3(w, h, 0.075), Vector3(x, y, 3.645), glow, PropFactory.mat(glow, 0.9, 0.3), node_name)

func _make_back_console(root: Node3D, x: float, z: float, w: float, d: float, h: float, body: Color, top: Color, accent: Color, prefix: String, base_y: float = 0.12) -> void:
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

func _place_sculta_plant(root: Node3D, pos: Vector3, leaf: Color, sc: float, variant: int) -> void:
	var plant := _make_potted_plant(leaf, sc, variant)
	plant.position = pos
	root.add_child(plant)

func _build_room_architecture(root: Node3D, rid: String, look: Dictionary, accent: Color) -> void:
	## Traitement architectural propre à la salle, construit par son module dans scripts/rooms/.
	_room_module(rid).build_architecture(self, root, look, accent)

func _add_sparse_room_decor(root: Node3D, rid: String, accent: Color) -> void:
	## Décor fixe léger (tapis, liserés, éléments Sculta/Kenney), construit par le module de la salle.
	_room_module(rid).build_decor(self, root, accent)
