extends "res://scripts/world_furniture.gd"
## Passages, portiques et contours lumineux au sol des pièces.

## Racine des ouvertures visibles entre pièces voisines (encadrements, seuils, liserés).
var _passages_root: Node3D = null
## Contours lumineux au sol des pièces ouvertes (Accueil compris).
var _glow_root: Node3D = null
var _room_contours: Dictionary = {}
var _open_portal_keys: Dictionary = {}
var _open_contour_keys: Dictionary = {}
const ROOM_GLOW_SHADER := preload("res://shaders/room_glow_pulse.gdshader")
const ROOM_CONTOUR_SHADER := preload("res://shaders/room_contour.gdshader")

func _passage_room_open(room_id: String) -> bool:
	## L'Accueil (base) est toujours ouvert ; une annexe l'est après déblocage.
	if room_id == "reception":
		return true
	return game != null and game.unlocked_rooms.has(room_id)

func _make_glow_material(color: Color, intensity: float, base_alpha: float, phase: float, pulse_speed: float = 1.65, pulse_amount: float = 0.14, flow_speed: float = 0.18, flow_amount: float = 0.30) -> ShaderMaterial:
	## Matériau lumineux animé des portiques et guides (shader room_glow_pulse).
	var mat := ShaderMaterial.new()
	mat.shader = ROOM_GLOW_SHADER
	mat.render_priority = 3
	mat.set_shader_parameter("glow_color", color)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("base_alpha", base_alpha)
	mat.set_shader_parameter("phase", phase)
	mat.set_shader_parameter("pulse_speed", pulse_speed)
	mat.set_shader_parameter("pulse_amount", pulse_amount)
	mat.set_shader_parameter("flow_speed", flow_speed)
	mat.set_shader_parameter("flow_amount", flow_amount)
	mat.set_shader_parameter("boost", 0.0)
	return mat

func _set_portal_boost(value: float, mat: ShaderMaterial) -> void:
	if mat != null:
		mat.set_shader_parameter("boost", value)

func _set_contour_focus(value: float, mat: ShaderMaterial) -> void:
	if mat != null:
		mat.set_shader_parameter("focus", value)

func _sync_room_passages(instant: bool = false) -> void:
	## Reconstruit les ouvertures visibles des passages logiques : chaque arête adjacente
	## (ACTOR_PASSAGES) reçoit un portique complet seulement si ses deux pièces sont ouvertes.
	## `instant` évite l'animation d'ouverture au chargement/à la réinitialisation.
	if rooms_root == null or game == null or game.c.is_empty():
		return
	if _passages_root == null or not is_instance_valid(_passages_root):
		_passages_root = rooms_root.get_node_or_null("RoomPassages") as Node3D
	if _passages_root == null:
		_passages_root = Node3D.new()
		_passages_root.name = "RoomPassages"
		rooms_root.add_child(_passages_root)
	for ch in _passages_root.get_children():
		_passages_root.remove_child(ch)
		ch.queue_free()
	var open_keys: Dictionary = {}
	for raw in ACTOR_PASSAGES:
		var passage: Dictionary = raw
		if not _passage_room_open(str(passage.a)) or not _passage_room_open(str(passage.b)):
			continue
		var key := "%s__%s" % [str(passage.a), str(passage.b)]
		open_keys[key] = true
		var is_new := not instant and not _open_portal_keys.has(key)
		var portal := _build_passage_portal(passage)
		_passages_root.add_child(portal)
		if is_new:
			_play_portal_open_fx(portal)
	_open_portal_keys = open_keys
	_sync_room_contours(instant)

func _sync_room_contours(instant: bool = false) -> void:
	## Contours lumineux au sol des pièces ouvertes (Accueil, annexes et parcelles débloquées).
	if rooms_root == null or game == null or game.c.is_empty():
		return
	if _glow_root == null or not is_instance_valid(_glow_root):
		_glow_root = rooms_root.get_node_or_null("RoomGlow") as Node3D
	if _glow_root == null:
		_glow_root = Node3D.new()
		_glow_root.name = "RoomGlow"
		rooms_root.add_child(_glow_root)
	for ch in _glow_root.get_children():
		_glow_root.remove_child(ch)
		ch.queue_free()
	_room_contours.clear()
	var open_keys: Dictionary = {}
	for room in game.c.rooms:
		var rid := str(room.get("id", ""))
		if rid == "" or not _passage_room_open(rid):
			continue
		open_keys[rid] = true
		var is_new := not instant and not _open_contour_keys.has(rid)
		var contour := _build_room_contour(room, room.get("accent", COL_ACCENT))
		_glow_root.add_child(contour)
		if is_new:
			_play_contour_open_fx(contour)
	_open_contour_keys = open_keys

func _build_room_contour(room: Dictionary, accent: Color) -> Node3D:
	## Quatre rails fins + quatre diamants d'angle au ras du sol, teintés de l'accent de la pièce.
	## Le shader fait pulser et voyager la lumière autour du contour, même la nuit.
	var rid := str(room.get("id", ""))
	var rp: Vector2 = room.get("pos", Vector2.ZERO)
	var exterior := bool(room.get("exterior", false))
	var root := Node3D.new()
	root.name = "RoomContour_" + rid
	root.position = Vector3(rp.x, 0.0, rp.y)
	var base_y := 0.0 if rid == "reception" else 0.11
	var rail_y := base_y + 0.037
	var hx := 6.55
	var hz := 3.55
	var col := accent.lightened(0.34)
	var mat := ShaderMaterial.new()
	mat.shader = ROOM_CONTOUR_SHADER
	mat.render_priority = 3
	mat.set_shader_parameter("contour_color", col)
	mat.set_shader_parameter("intensity", 0.95)
	mat.set_shader_parameter("base_alpha", 0.34 if exterior else 0.44)
	mat.set_shader_parameter("focus", 1.0 if _focus_room_id == rid else 0.0)
	mat.set_shader_parameter("pulse_speed", 1.30)
	mat.set_shader_parameter("pulse_amount", 0.10)
	mat.set_shader_parameter("wave_speed", 0.16)
	mat.set_shader_parameter("wave_amount", 0.42)
	mat.set_shader_parameter("center", Vector2(rp.x, rp.y))
	mat.set_shader_parameter("phase", float(absi(rid.hash()) % 628) * 0.01)
	var rails := [
		["ContourRailN", Vector3(hx * 2.0 + 0.075, 0.014, 0.065), Vector3(0.0, rail_y, hz)],
		["ContourRailS", Vector3(hx * 2.0 + 0.075, 0.014, 0.065), Vector3(0.0, rail_y, -hz)],
		["ContourRailW", Vector3(0.065, 0.014, hz * 2.0 + 0.075), Vector3(-hx, rail_y, 0.0)],
		["ContourRailE", Vector3(0.065, 0.014, hz * 2.0 + 0.075), Vector3(hx, rail_y, 0.0)],
	]
	for raw in rails:
		var spec: Array = raw
		_flat_box(root, spec[1] as Vector3, spec[2] as Vector3, Color.WHITE, mat, str(spec[0]))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_flat_box(root, Vector3(0.17, 0.016, 0.17), Vector3(float(sx) * hx, rail_y + 0.004, float(sz) * hz), Color.WHITE, mat, "ContourCorner", Vector3(0.0, 45.0, 0.0))
	root.set_meta("room_id", rid)
	root.set_meta("contour_mat", mat)
	_room_contours[rid] = {"node": root, "mat": mat}
	return root

func _play_contour_open_fx(contour: Node3D) -> void:
	## Allumage progressif du contour lorsqu'une pièce vient d'être débloquée.
	var raw_mat: Variant = contour.get_meta("contour_mat", null)
	if not (raw_mat is ShaderMaterial):
		return
	var mat: ShaderMaterial = raw_mat
	var rid := str(contour.get_meta("room_id", ""))
	var target_focus := 1.0 if _focus_room_id == rid else 0.0
	mat.set_shader_parameter("focus", target_focus + 1.20)
	var tw := contour.create_tween()
	tw.tween_method(_set_contour_focus.bind(mat), target_focus + 1.20, target_focus, 1.05).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

func _play_portal_open_fx(portal: Node3D) -> void:
	## Transition lumineuse à l'ouverture d'un passage : lueur des liserés et halos qui montent
	## puis se stabilisent, avec un léger pic de lumière au-dessus du seuil.
	var mats: Array = portal.get_meta("glow_mats", [])
	for raw_mat in mats:
		if raw_mat is ShaderMaterial:
			var mat: ShaderMaterial = raw_mat
			mat.set_shader_parameter("boost", 1.30)
			var tw := portal.create_tween()
			tw.tween_method(_set_portal_boost.bind(mat), 1.30, 0.0, 0.95).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var raw_light: Variant = portal.get_meta("passage_light", null)
	if raw_light is OmniLight3D and is_instance_valid(raw_light):
		var omni: OmniLight3D = raw_light
		var base_energy := float(portal.get_meta("base_light_energy", 0.34))
		omni.light_energy = 0.0
		var twl := portal.create_tween()
		twl.tween_interval(0.04)
		twl.tween_property(omni, "light_energy", base_energy * 1.55, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		twl.tween_property(omni, "light_energy", base_energy, 0.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _update_room_contour_focus(focused_id: String) -> void:
	## Intensifie le contour de la pièce inspectée sans reconstruire les nœuds.
	for rid in _room_contours.keys():
		var entry: Variant = _room_contours[rid]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var raw_mat: Variant = (entry as Dictionary).get("mat", null)
		if raw_mat is ShaderMaterial:
			(raw_mat as ShaderMaterial).set_shader_parameter("focus", 1.0 if str(rid) == focused_id else 0.0)

func _build_passage_portal(passage: Dictionary) -> Node3D:
	## Portique de passage lisible en isométrique : deux montants, linteau, ouverture sombre
	## qui masque la paroi monolithique, seuil, liserés et guides lumineux animés teintés de
	## la pièce d'arrivée, plus une lumière douce de seuil.
	var a := str(passage.a)
	var b := str(passage.b)
	var pt: Vector2 = passage.point
	var dir: Vector2 = passage.dir
	var root := Node3D.new()
	root.name = "RoomPassage_%s_%s" % [a, b]
	root.position = Vector3(pt.x, 0.0, pt.y)
	# Le portique est construit avec sa largeur en X local et son épaisseur en Z local :
	# un passage est-ouest traverse un mur orienté nord-sud, donc rotation de 90°.
	if absf(dir.x) > 0.5:
		root.rotation_degrees.y = 90.0
	var target_room: Dictionary = game.room_def(b)
	var accent: Color = target_room.get("accent", COL_ACCENT)
	var accent_glow := accent.lightened(0.35)
	var phase := float(absi((a + b).hash()) % 628) * 0.01
	var frame_col := Color(0.24, 0.29, 0.36)
	var frame_light := Color(0.46, 0.52, 0.60)
	var void_col := Color(0.035, 0.060, 0.105)
	var glow_mat := _make_glow_material(accent_glow, 1.28, 0.78, phase, 1.65, 0.14, 0.18, 0.32)
	var guide_mat := _make_glow_material(accent_glow.lerp(Color(1.0, 0.90, 0.72), 0.28), 0.95, 0.42, phase + 1.15, 1.25, 0.10, 0.34, 0.45)
	var gold_mat := PropFactory.mat(COL_GOLD, 0.35, 0.32, 0.45)
	# Montants et leurres de base (traversent la double paroi de 0,40 m).
	for sx in [-1.0, 1.0]:
		var px := float(sx) * 1.09
		PropFactory.box(root, Vector3(0.20, 1.72, 0.58), Vector3(px, 0.98, 0.0), frame_col, Vector3.ZERO, null, "PassagePost")
		PropFactory.box(root, Vector3(0.30, 0.16, 0.68), Vector3(px, 0.20, 0.0), frame_col.darkened(0.18), Vector3.ZERO, null, "PassagePostBase")
		PropFactory.box(root, Vector3(0.06, 1.50, 0.60), Vector3(px - float(sx) * 0.125, 0.98, 0.0), frame_light, Vector3.ZERO, null, "PassagePostInlay")
		PropFactory.box(root, Vector3(0.24, 0.08, 0.64), Vector3(px, 1.80, 0.0), accent.darkened(0.10), Vector3.ZERO, null, "PassagePostCap")
	# Linteau, plaque de faîte et clous lumineux.
	PropFactory.box(root, Vector3(2.62, 0.22, 0.62), Vector3(0.0, 1.95, 0.0), frame_col, Vector3.ZERO, null, "PassageLintel")
	PropFactory.box(root, Vector3(2.30, 0.07, 0.67), Vector3(0.0, 2.075, 0.0), frame_light, Vector3.ZERO, null, "PassageLintelCap")
	PropFactory.box(root, Vector3(1.10, 0.13, 0.66), Vector3(0.0, 1.95, 0.0), accent.darkened(0.28), Vector3.ZERO, null, "PassageLintelPlate")
	PropFactory.box(root, Vector3(0.72, 0.045, 0.68), Vector3(0.0, 1.95, 0.0), Color.WHITE, Vector3.ZERO, glow_mat, "PassageLintelGlow")
	for sx in [-1.0, 1.0]:
		PropFactory.sphere(root, 0.045, Vector3(float(sx) * 0.85, 1.95, -0.32), Color.WHITE, Vector3.ONE, glow_mat, "PassageLintelDot")
		PropFactory.sphere(root, 0.045, Vector3(float(sx) * 0.85, 1.95, 0.32), Color.WHITE, Vector3.ONE, glow_mat, "PassageLintelDot")
	# Ouverture sombre : masque la paroi monolithique du room_shell et rend le passage lisible.
	_flat_box(root, Vector3(1.98, 1.66, 0.42), Vector3(0.0, 0.95, 0.0), void_col, null, "PassageVoid")
	# Cadre lumineux intérieur (montants + imposte) et reflet bas.
	for sx in [-1.0, 1.0]:
		_flat_box(root, Vector3(0.05, 1.58, 0.45), Vector3(float(sx) * 0.925, 0.95, 0.0), Color.WHITE, glow_mat, "PassageGlowJamb")
	_flat_box(root, Vector3(1.90, 0.045, 0.45), Vector3(0.0, 1.765, 0.0), Color.WHITE, glow_mat, "PassageGlowHead")
	# Seuil traversant au sol (franchit la marche Accueil 0 / annexe 0,11), liseré d'accent
	# et chevrons discrets posés à la bonne hauteur de chaque côté du mur.
	_flat_box(root, Vector3(2.30, 0.118, 0.72), Vector3(0.0, 0.065, 0.0), Color(0.34, 0.39, 0.46), null, "PassageThreshold")
	_flat_box(root, Vector3(2.04, 0.012, 0.52), Vector3(0.0, 0.130, 0.0), Color.WHITE, glow_mat, "PassageThresholdGlow")
	var floor_a := 0.0 if a == "reception" else 0.11
	var floor_b := 0.0 if b == "reception" else 0.11
	for sz in [-1.0, 1.0]:
		var side_floor := floor_a if sz < 0.0 else floor_b
		var side_y := side_floor + 0.038
		_flat_box(root, Vector3(0.62, 0.012, 0.075), Vector3(-0.16, side_y, float(sz) * 0.62), accent.darkened(0.05), null, "PassageFloorChevron", Vector3(0.0, 35.0 * float(sz), 0.0))
		_flat_box(root, Vector3(0.62, 0.012, 0.075), Vector3(0.16, side_y, float(sz) * 0.62), accent.darkened(0.05), null, "PassageFloorChevron", Vector3(0.0, -35.0 * float(sz), 0.0))
		# Guide lumineux prolongé dans chaque pièce jusqu'au seuil du portique.
		var guide_y := side_floor + 0.041
		_flat_box(root, Vector3(0.09, 0.010, 1.72), Vector3(0.0, guide_y, float(sz) * 1.64), Color.WHITE, guide_mat, "PassageGuideGlow")
		_flat_box(root, Vector3(0.21, 0.008, 0.21), Vector3(0.0, guide_y + 0.004, float(sz) * 2.62), Color.WHITE, glow_mat, "PassageGuideNode", Vector3(0.0, 45.0, 0.0))
	# Pastille dorée de repère au-dessus du linteau (rappel des accents de la boutique).
	PropFactory.box(root, Vector3(0.16, 0.16, 0.70), Vector3(0.0, 2.12, 0.0), COL_GOLD, Vector3(0, 0, 45), gold_mat, "PassageCrest")
	# Lumière douce de seuil : accentue la transition entre les deux ambiances de pièce.
	var passage_light := OmniLight3D.new()
	passage_light.name = "PassageLight"
	passage_light.position = Vector3(0.0, 1.42, 0.0)
	passage_light.light_color = accent_glow.lerp(Color(1.0, 0.86, 0.66), 0.32)
	passage_light.light_energy = 0.34
	passage_light.omni_range = 4.2
	passage_light.omni_attenuation = 1.35
	passage_light.shadow_enabled = false
	root.add_child(passage_light)
	root.set_meta("glow_mats", [glow_mat, guide_mat])
	root.set_meta("passage_light", passage_light)
	root.set_meta("base_light_energy", 0.34)
	return root
