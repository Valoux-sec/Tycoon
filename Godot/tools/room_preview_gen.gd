extends SceneTree
## Outil de génération des aperçus 3D des pièces verrouillées (panneau « CONSTRUIRE »).
## Rend chaque pièce verrouillable meublée (tous ses modules installés) dans un
## SubViewport transparent 720×300, avec une caméra orthographique isolée.
## Usage :
##   godot --path Godot --rendering-driver vulkan --script res://tools/room_preview_gen.gd
## Sortie : assets/ui/room_previews/<room_id>.png (10 pièces verrouillables).
## Contrôle de sortie : 10 images 720×300 strictement distinctes deux à deux (les deux
## parkings doivent rester visuellement identifiables) ; code de sortie 1 sinon.
## Relancer puis `godot --headless --path Godot --import` si les modèles de pièce changent.

const OUT_DIR := "res://assets/ui/room_previews/"
const SHOT_W := 720
const SHOT_H := 300
## Vue isométrique prise face à la façade (long axe horizontal, plongée 36°) :
## la pièce 14 × 8 m remplit le cadre large de l'aperçu comme la référence PET.
const VIEW_DIR := Vector3(0.12, 0.72, -1.0)
const ORTHO_SIZE := 7.55
const CAM_TARGET := Vector3(0.0, 0.88, 0.10)

## Pixels RGBA rendus par pièce, conservés pour comparer les images deux à deux.
var _rendered_pixels: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_rendered_pixels.clear()
	var game := TycoonGame.new()
	root.add_child(game)
	game.setup()
	game.start_fresh(false)
	var room_ids: Array[String] = []
	for room in game.c.rooms:
		var rid := str(room.id)
		if not game.unlocked_rooms.has(rid):
			room_ids.append(rid)
		game.unlocked_rooms[rid] = true
		var owned: Dictionary = {}
		for raw in game.room_build_items(rid):
			owned[str((raw as Dictionary).get("id", ""))] = true
		game.room_items[rid] = owned
	var world := ShopWorld.new()
	world.game = game
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await process_frame
	var errors := 0
	for rid in room_ids:
		var err := await _render_room(world, game, rid)
		if err != OK:
			errors += 1
			printerr("Aperçu échoué : ", rid)
	# Contrôle d'unicité : deux pièces différentes ne doivent jamais produire le même PNG.
	var duplicate_pairs: Array = []
	for i in room_ids.size():
		var rid_a: String = room_ids[i]
		if not _rendered_pixels.has(rid_a):
			continue
		for j in range(i + 1, room_ids.size()):
			var rid_b: String = room_ids[j]
			if _rendered_pixels.has(rid_b) and _rendered_pixels[rid_a] == _rendered_pixels[rid_b]:
				duplicate_pairs.append([rid_a, rid_b])
	for pair in duplicate_pairs:
		printerr("Aperçus identiques : ", pair[0], " et ", pair[1], " produisent exactement les mêmes pixels.")
	var rendered_count := _rendered_pixels.size()
	var unique_count := rendered_count - duplicate_pairs.size()
	print("Aperçus de pièces : ", rendered_count, " / ", room_ids.size(), " rendus, ", unique_count, " uniques (", SHOT_W, "×", SHOT_H, ")")
	if errors == 0 and duplicate_pairs.is_empty():
		print("Vérification OK : ", room_ids.size(), " aperçus ", SHOT_W, "×", SHOT_H, " distincts deux à deux.")
	quit(0 if errors == 0 and duplicate_pairs.is_empty() else 1)

func _render_room(world: ShopWorld, game: TycoonGame, rid: String) -> int:
	var room := game.room_def(rid)
	if room.is_empty():
		printerr("Aperçu ", rid, " : pièce introuvable dans le contenu.")
		return FAILED
	var vp := SubViewport.new()
	vp.size = Vector2i(SHOT_W, SHOT_H)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.90)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var node: Node3D = world._build_room_node(room)
	node.position = Vector3.ZERO
	# Les établis sont normalement ajoutés par le monde, en dehors du nœud de salle.
	for sid in room.slots:
		var local: Vector2 = game.slot_world_pos(sid) - room.pos
		var bench := BenchVisual.new()
		bench.position = Vector3(local.x, game.slot_floor_y(sid), local.y)
		var tier: Dictionary = game.c.bench_tiers[0]
		bench.set_tier(0, tier.name, tier.color)
		node.add_child(bench)
	vp.add_child(node)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ORTHO_SIZE
	cam.near = 0.05
	cam.far = 120.0
	cam.position = CAM_TARGET + VIEW_DIR.normalized() * 44.0
	vp.add_child(cam)
	cam.look_at(CAM_TARGET, Vector3.UP)
	cam.current = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if img == null:
		printerr("Aperçu ", rid, " : lecture du rendu impossible.")
		vp.queue_free()
		await process_frame
		return FAILED
	if img.get_used_rect().get_area() == 0 or img.get_width() != SHOT_W or img.get_height() != SHOT_H:
		printerr("Aperçu ", rid, " : dimensions inattendues ", img.get_width(), "×", img.get_height(), " (attendu ", SHOT_W, "×", SHOT_H, ").")
		vp.queue_free()
		await process_frame
		return FAILED
	var path := OUT_DIR + rid + ".png"
	var err := img.save_png(path)
	if err != OK:
		printerr("Aperçu ", rid, " : écriture impossible de ", path, " (code ", err, ").")
	else:
		_rendered_pixels[rid] = img.get_data()
		print("  ", rid, " -> ", path, " (", SHOT_W, "×", SHOT_H, ")")
	vp.queue_free()
	await process_frame
	return err
