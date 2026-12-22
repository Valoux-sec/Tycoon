extends SceneTree
## Outil de génération des aperçus 3D des pièces verrouillées (panneau « CONSTRUIRE »).
## Rend chaque pièce verrouillable meublée (tous ses modules installés) dans un
## SubViewport transparent 720×300, avec une caméra orthographique isolée.
## Usage :
##   godot --path Godot --rendering-driver vulkan --script res://tools/room_preview_gen.gd
## Sortie : assets/ui/room_previews/<room_id>.png (10 pièces verrouillables).
## Relancer puis `godot --headless --path Godot --import` si les modèles de pièce changent.

const OUT_DIR := "res://assets/ui/room_previews/"
const SHOT_W := 720
const SHOT_H := 300
const ROOM_IDS := ["reception", "storage", "laboratory", "office", "premium_lab", "showroom", "break_room", "parking_part_1", "parking_part_2", "delivery_zone"]
## Vue isométrique prise face à la façade (long axe horizontal, plongée 36°) :
## la pièce 14 × 8 m remplit le cadre large de l'aperçu comme la référence PET.
const VIEW_DIR := Vector3(0.12, 0.72, -1.0)
const ORTHO_SIZE := 7.55
const CAM_TARGET := Vector3(0.0, 0.88, 0.10)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var game := TycoonGame.new()
	root.add_child(game)
	game.setup()
	game.start_fresh(false)
	for room in game.c.rooms:
		var rid := str(room.id)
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
	for rid in ROOM_IDS:
		var err := await _render_room(world, game, rid)
		if err != OK:
			errors += 1
			printerr("Aperçu échoué : ", rid)
	print("Aperçus de pièces : ", ROOM_IDS.size() - errors, " / ", ROOM_IDS.size())
	quit(0 if errors == 0 else 1)

func _render_room(world: ShopWorld, game: TycoonGame, rid: String) -> int:
	var room := game.room_def(rid)
	if room.is_empty():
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
	var path := OUT_DIR + rid + ".png"
	var err := img.save_png(path) if img != null else FAILED
	print("  ", rid, " -> ", path, " err=", err)
	vp.queue_free()
	await process_frame
	return err
