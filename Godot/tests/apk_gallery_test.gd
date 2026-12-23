extends SceneTree
## Test headless de la galerie ApkGallery : 7 jeux (5 types d'onglets chacun), compteurs,
## TextAssets, interfaces, aperçus GLB et sprite TV Empire, onglet Audio (lecture des
## 772 clips OGG/MP3 et aperçu des 20 polices), sélecteurs de jeu et de type.
## La galerie lit le dataset local ignoré apk_local/ (racine du dépôt) ; si ce dossier
## est absent (clone neuf), le test est ignoré proprement (sortie 0).
## Lancer : godot --headless --path Godot --script res://tests/apk_gallery_test.gd

const APK_GALLERY := preload("res://scripts/apk_gallery.gd")

var _checks := 0
var _fails := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("[FAIL] ", label)


func _wait(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _tree_count(item: TreeItem) -> int:
	var n := 1
	for c in item.get_children():
		n += _tree_count(c)
	return n


func _find_item(item: TreeItem, needle: String) -> TreeItem:
	if item.get_text(0).to_lower() == needle.to_lower():
		return item
	for c in item.get_children():
		var r := _find_item(c, needle)
		if r != null:
			return r
	return null


func _mesh_stats(node: Node) -> Dictionary:
	var tris := 0
	var verts := 0
	var surfaces := 0
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			verts += v.size()
			var idx_value = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX else null
			var tri_count := 0
			if idx_value is PackedInt32Array:
				tri_count = int((idx_value as PackedInt32Array).size() / 3)
			if tri_count == 0:
				tri_count = int(v.size() / 3)
			tris += tri_count
			surfaces += 1
	return {"triangles": tris, "vertices": verts, "surfaces": surfaces}


func _finish() -> void:
	print("=== %d vérifications, %d échec(s) ===" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _run() -> void:
	var local_manifest := APK_GALLERY.resolve_apk_root().path_join("prison_empire").path_join("manifest.json")
	if not FileAccess.file_exists(local_manifest):
		print("=== Test ApkGallery ignoré : assets APK locaux absents (apk_local/ à la racine du dépôt) ===")
		_finish()
		return
	var packed: PackedScene = load("res://scenes/ApkGallery.tscn")
	_check(packed != null, "scène ApkGallery chargeable")
	if packed == null:
		_finish()
		return
	var g = packed.instantiate()
	root.add_child(g)
	await _wait(5)
	_check(g._game_buttons.size() == 7 and g._kind_buttons.size() == 5, "7 jeux, 5 types d'onglets")
	_check(g._hierarchies.is_empty(), "hiérarchies chargées à la demande")

	# --- Compteurs des onglets 2D/UI et modèles ---
	g._on_tab_selected("ui_prison")
	await _wait(3)
	_check(g._items.size() == 2222, "Prison 2D/UI = 2222")
	g._on_tab_selected("models_prison")
	await _wait(3)
	_check(g._items.size() == 10118 and g._model_buttons.size() == 24, "Prison modèles = 10118, 24 par page")
	g._on_tab_selected("ui_lumber")
	await _wait(3)
	_check(g._items.size() == 115, "Lumber 2D/UI = 115")
	g._on_tab_selected("models_lumber")
	await _wait(3)
	_check(g._items.size() == 13, "Lumber modèles = 13")

	# --- Nouveaux jeux : Hotel Empire Tycoon, Idle Police Tycoon, Police Chief ---
	g._on_tab_selected("ui_hotel")
	await _wait(3)
	_check(g._items.size() == 913, "Hotel 2D/UI = 913")
	g._on_tab_selected("models_hotel")
	await _wait(3)
	_check(g._items.size() == 7670, "Hotel modèles = 7670")
	g._on_tab_selected("ui_idlepolice")
	await _wait(3)
	_check(g._items.size() == 856, "Idle Police 2D/UI = 856")
	g._on_tab_selected("models_idlepolice")
	await _wait(3)
	_check(g._items.size() == 3406, "Idle Police modèles = 3406")
	g._on_tab_selected("ui_policechief")
	await _wait(3)
	_check(g._items.size() == 4096, "Police Chief 2D/UI = 4096")
	g._on_tab_selected("models_policechief")
	await _wait(3)
	_check(g._items.size() == 1494, "Police Chief modèles = 1494")
	g._on_tab_selected("ui_empiretv")
	await _wait(3)
	_check(g._items.size() == 1587, "Empire TV 2D/UI = 1587")
	g._on_tab_selected("models_empiretv")
	await _wait(3)
	_check(g._items.size() == 13, "Empire TV modèles = 13")
	g._on_tab_selected("ui_tvempire")
	await _wait(3)
	_check(g._items.size() == 672, "TV Empire 2D/UI = 672")
	g._on_tab_selected("models_tvempire")
	await _wait(3)
	_check(g._items.size() == 3540, "TV Empire modèles = 3540")
	# Sélecteurs de jeu et de type
	g._on_game_selected("hotel")
	await _wait(3)
	_check(g._tab == "models_hotel" and g._items.size() == 7670, "sélecteur de jeu garde le type")
	g._on_kind_selected("ui")
	await _wait(3)
	_check(g._tab == "ui_hotel" and g._items.size() == 913, "sélecteur de type garde le jeu")

	# --- Textes Prison ---
	g._on_tab_selected("texts_prison")
	await _wait(3)
	_check(g._items.size() == 532, "Prison textes = 532")
	var all_ok := true
	for item in g._items:
		g._load_text_preview(item)
		if g._text_editor.text.is_empty() and int(item.get("bytes", 0)) > 0:
			all_ok = false
	_check(all_ok, "les 532 textes Prison se chargent")
	g._search_edit.text = "EN_TUTORIAL"
	g._search = "EN_TUTORIAL"
	g._apply_search()
	await _wait(2)
	_check(g._items.size() == 1 and str(g._items[0].get("name", "")) == "EN_TUTORIAL", "recherche texte EN_TUTORIAL")
	g._search_edit.text = ""
	g._search = ""
	g._apply_search()
	await _wait(2)
	g._on_text_button(g._items[0])
	g._on_next_page()
	await _wait(3)
	var start: int = g._page * g.PAGE_TEXTS
	var end: int = mini(start + g.PAGE_TEXTS, g._items.size())
	var text_on_page := false
	for i in range(start, end):
		if str(g._items[i].get("file", "")) == g._selected_text_file:
			text_on_page = true
	_check(text_on_page, "sélection texte conservée sur la page 2")

	# --- Textes Lumber ---
	g._on_tab_selected("texts_lumber")
	await _wait(3)
	_check(g._items.size() == 7, "Lumber textes = 7")
	var lumber_texts_ok := true
	for item in g._items:
		g._load_text_preview(item)
		if g._text_editor.text.is_empty() and int(item.get("bytes", 0)) > 0:
			lumber_texts_ok = false
	_check(lumber_texts_ok, "les 7 textes Lumber se chargent")

	# --- Textes des nouveaux jeux ---
	for case in [["texts_hotel", 523, "Hotel"], ["texts_idlepolice", 395, "Idle Police"], ["texts_policechief", 2309, "Police Chief"], ["texts_empiretv", 13, "Empire TV"], ["texts_tvempire", 342, "TV Empire"]]:
		g._on_tab_selected(case[0])
		await _wait(3)
		_check(g._items.size() == case[1], "%s textes = %d" % [case[2], case[1]])
		var game_texts_ok := true
		for item in g._items:
			g._load_text_preview(item)
			if g._text_editor.text.is_empty() and int(item.get("bytes", 0)) > 0:
				game_texts_ok = false
		_check(game_texts_ok, "les %d textes %s se chargent" % [case[1], case[2]])

	# --- Interface Prison ---
	g._on_tab_selected("hierarchy_prison")
	await _wait(4)
	_check(g._hierarchy_view.size() == 8 and g._hierarchy_matches == 276, "Prison interface = 8 Canvas, 276 nœuds")
	_check(g._hierarchy_lines == 276, "Prison interface = 276 lignes")
	var root_item: TreeItem = g._hierarchy_tree.get_root()
	_check(root_item.get_child_count() == 8, "arbre Prison = 8 racines Canvas")
	var total := 0
	for c in root_item.get_children():
		total += _tree_count(c)
	_check(total == 276, "arbre Prison = 276 items")
	var canvas0 := root_item.get_child(0)
	_check(canvas0.get_text(0) == "UI Container", "premier Canvas = UI Container")
	canvas0.select(0)
	g._on_hierarchy_item_selected()
	await _wait(2)
	_check(g._hierarchy_canvas_label.visible and g._hierarchy_canvas_label.text.contains("path_id"), "Canvas : path_id affiché")
	_check(g._hierarchy_json.text.contains("\"canvas\""), "JSON du Canvas : bloc canvas")
	var leaf := _find_item(root_item, "YesButton")
	_check(leaf != null, "nœud YesButton présent dans l'arbre")
	if leaf != null:
		leaf.select(0)
		g._on_hierarchy_item_selected()
		await _wait(2)
		_check(g._hierarchy_title.text == "YesButton", "détail YesButton")
		_check(g._hierarchy_path_label.text.contains("NewVersionPopup"), "chemin YesButton")
		_check(g._hierarchy_rect.text.contains("RectTransform"), "RectTransform YesButton")
		_check(g._hierarchy_json.text.contains("rect_transform") and g._hierarchy_json.text.contains("YesLabel"), "JSON YesButton")
		_check(not g._hierarchy_canvas_label.visible, "pas de ligne Canvas sur un enfant")
		var leaf_path := "UI Container / NewVersionPopup / Content / YesButton"
		_check(g._selected_hierarchy_path == leaf_path, "chemin mémorisé")
		g._search_edit.text = "Popup"
		g._search = "Popup"
		g._apply_search()
		await _wait(3)
		_check(g._hierarchy_matches == 20 and g._hierarchy_view.size() == 6, "filtre Popup = 20 trouvés sur 6 Canvas")
		var froot: TreeItem = g._hierarchy_tree.get_root()
		var fcount := 0
		for c in froot.get_children():
			fcount += _tree_count(c)
		_check(fcount == 103 and g._hierarchy_lines == 103, "filtre Popup = 103 lignes affichées")
		_check(g._count_label.text.contains("trouvé") and g._count_label.text.contains("ligne"), "compteur filtre : trouvés + lignes")
		g._search_edit.text = "zzzz"
		g._search = "zzzz"
		g._apply_search()
		await _wait(2)
		_check(g._hierarchy_view.is_empty() and g._content_child is Label, "filtre sans résultat = Label")
		g._search_edit.text = ""
		g._search = ""
		g._apply_search()
		await _wait(3)
		_check(g._selected_hierarchy_path == leaf_path, "sélection restaurée après filtre")
		_check(g._hierarchy_title.text == "YesButton", "détail YesButton restauré")

	# --- Interface Lumber ---
	g._on_tab_selected("hierarchy_lumber")
	await _wait(4)
	_check(g._hierarchy_view.size() == 4 and g._hierarchy_matches == 27, "Lumber interface = 4 Canvas, 27 nœuds")
	var lroot: TreeItem = g._hierarchy_tree.get_root()
	_check(lroot.get_child_count() == 4, "arbre Lumber = 4 racines Canvas")
	var note_found := false
	for node in g._content_child.find_children("*", "Label", true, false):
		var label := node as Label
		if label and label.text.contains("Addressables"):
			note_found = true
	_check(note_found, "note Addressables visible pour Lumber")

	# --- Interfaces des nouveaux jeux ---
	g._on_tab_selected("hierarchy_hotel")
	await _wait(4)
	_check(g._hierarchy_view.size() == 73 and g._hierarchy_matches == 10132, "Hotel interface = 73 Canvas, 10 132 nœuds")
	g._on_tab_selected("hierarchy_idlepolice")
	await _wait(4)
	_check(g._hierarchy_view.size() == 56 and g._hierarchy_matches == 4951, "Idle Police interface = 56 Canvas, 4 951 nœuds")
	g._on_tab_selected("hierarchy_policechief")
	await _wait(4)
	_check(g._hierarchy_view.size() == 1072 and g._hierarchy_matches == 43642, "Police Chief interface = 1 072 Canvas, 43 642 nœuds")
	g._on_tab_selected("hierarchy_tvempire")
	await _wait(4)
	_check(g._hierarchy_view.size() == 54 and g._hierarchy_matches == 6278, "TV Empire interface = 54 Canvas, 6 278 nœuds")
	g._on_tab_selected("hierarchy_empiretv")
	await _wait(4)
	_check(g._hierarchy_view.is_empty() and g._content_child is Label, "Empire TV interface = aucune arborescence (0 Canvas)")

	# --- Aperçu tronqué des TextAssets géants (Hotel gameData : 1,43 Mo sur une ligne) ---
	g._on_tab_selected("texts_hotel")
	await _wait(3)
	var big_item: Dictionary = {}
	for item in g._items:
		if str(item.get("name", "")).begins_with("hotel-gameData"):
			big_item = item
			break
	_check(not big_item.is_empty(), "TextAsset géant hotel-gameData présent")
	if not big_item.is_empty():
		g._load_text_preview(big_item)
		_check(g._text_info.text.contains("aperçu tronqué") and g._text_editor.text.length() <= g.TEXT_PREVIEW_MAX_CHARS + 400, "aperçu tronqué pour hotel-gameData")

	# --- Overlay et Échap ---
	g._on_tab_selected("ui_prison")
	await _wait(3)
	g._show_overlay(g._items[0])
	await _wait(2)
	_check(g._overlay.visible, "overlay image ouvert")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(3)
	_check(not g._overlay.visible, "Échap ferme l'overlay")

	# --- Aperçu GLB TV Empire ---
	g._on_tab_selected("models_tvempire")
	await _wait(3)
	var tv_first: Dictionary = g._items[0]
	_check(g._selected_model_file == str(tv_first.get("file", "")) and not g._model_info.text.contains("Impossible"), "TV Empire : modèle chargé automatiquement à l'ouverture de l'onglet")
	var auto_stats: Dictionary = _mesh_stats(g._holder)
	_check(g._holder.get_child_count() == 1 and int(auto_stats.get("surfaces", 0)) > 0 and int(auto_stats.get("triangles", 0)) > 0, "aperçu GLB TV Empire : maillage chargé sans clic")
	var arrow: Dictionary = {}
	for item in g._items:
		if str(item.get("name", "")) == "Arrow":
			arrow = item
			break
	_check(not arrow.is_empty() and g._model_buttons.has(str(arrow.get("file", ""))), "TV Empire : bouton du modèle Arrow présent")
	if not arrow.is_empty() and g._model_buttons.has(str(arrow.get("file", ""))):
		var arrow_button: Button = g._model_buttons[str(arrow.get("file", ""))]
		arrow_button.pressed.emit()
		await _wait(2)
		_check(g._selected_model_file == "models/Arrow.glb" and g._model_info.text.contains("Arrow") and g._model_info.text.contains("6 triangles") and g._model_info.text.contains("tv_resources_atlas_interior"), "aperçu GLB TV Empire : le bouton Arrow change le modèle")
		var arrow_stats: Dictionary = _mesh_stats(g._holder)
		var arrow_scene: Node = g._holder.get_child(0) if g._holder.get_child_count() == 1 else null
		var framing_ok := false
		if arrow_scene != null:
			# Le présentoir tourne dans _process : on remet sa rotation à zéro pour
			# retrouver l'AABB calculée par _load_model au chargement.
			g._holder.rotation = Vector3.ZERO
			var box: AABB = g._combined_aabb(arrow_scene)
			var radius := maxf(box.size.length() * 0.5, 0.05)
			framing_ok = absf(g._cam.size - radius * 2.15) < 0.01 and absf(g._cam.position.length() - radius * 4.0) < 0.01
		_check(g._holder.get_child_count() == 1 and int(arrow_stats.get("surfaces", 0)) > 0 and int(arrow_stats.get("triangles", 0)) == int(arrow.get("triangles", 0)) and int(arrow_stats.get("vertices", 0)) > 0 and framing_ok, "aperçu GLB TV Empire : géométrie réelle, matériau et cadrage")

	# --- Aperçu sprite TV Empire ---
	g._on_tab_selected("ui_tvempire")
	await _wait(3)
	var tv_sprite_index := -1
	for i in g._items.size():
		var item: Dictionary = g._items[i]
		if item.get("kind") == "sprite" and str(item.get("name", "")) == "quest_toy":
			tv_sprite_index = i
			break
	_check(tv_sprite_index >= 0, "TV Empire : sprite quest_toy présent")
	var tv_card: Control = null
	if tv_sprite_index >= 0:
		var page_start: int = g._page * g.PAGE_UI
		if tv_sprite_index >= page_start and tv_sprite_index < page_start + g.PAGE_UI and g._content_child.get_child_count() > 0:
			var tv_grid: GridContainer = g._content_child.get_child(0) as GridContainer
			if tv_grid != null and tv_sprite_index - page_start < tv_grid.get_child_count():
				tv_card = tv_grid.get_child(tv_sprite_index - page_start) as Control
	_check(tv_card != null, "TV Empire : carte du sprite quest_toy présente dans la grille")
	if tv_card != null:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		tv_card.gui_input.emit(click)
		await _wait(2)
		var tex: Texture2D = g._overlay_image.texture
		_check(g._overlay.visible and g._overlay_title.text == "quest_toy" and tex != null and tex.get_size() == Vector2(340, 403), "aperçu sprite TV Empire : clic sur la carte ouvre l'image 340×403")
		_check(g._overlay_info.text.contains("Sprite UI") and g._overlay_info.text.contains("340×403") and g._overlay_info.text.contains("TV Empire Tycoon"), "aperçu sprite TV Empire : fiche du sprite")
		g._on_overlay_input(click)
		await _wait(2)
		_check(not g._overlay.visible, "clic ferme l'overlay du sprite TV Empire")

	# --- Onglet Audio & polices ---
	var audio_expected := {"prison": 210, "lumber": 0, "hotel": 116, "idlepolice": 111, "policechief": 189, "empiretv": 0, "tvempire": 146}
	var font_expected := {"prison": 2, "lumber": 6, "hotel": 4, "idlepolice": 1, "policechief": 2, "empiretv": 1, "tvempire": 4}
	_check(g._kind_buttons.has("audio"), "onglet Audio présent dans le sélecteur de type")
	var audio_total := 0
	var font_total := 0
	for game in audio_expected:
		g._on_tab_selected("audio_" + str(game))
		await _wait(3)
		audio_total += g._items.size()
		font_total += g._font_items.size()
		_check(g._items.size() == int(audio_expected[game]) and g._font_items.size() == int(font_expected[game]), "Audio %s = %d clip(s), %d police(s)" % [str(game), int(audio_expected[game]), int(font_expected[game])])
	_check(audio_total == 772 and font_total == 20, "Audio : 772 clips et 20 polices sur les 7 jeux")

	# Prison : pagination, sélection, lecture OGG, pause, reprise, arrêt
	g._on_tab_selected("audio_prison")
	await _wait(3)
	_check(g._audio_buttons.size() == 20 and g._page_label.text == "Page 1 / 11" and g._font_buttons.size() == 2, "Prison audio : 20 clips par page (11 pages) et 2 polices")
	var first_clip: Dictionary = g._items[0]
	_check(g._selected_audio_file == str(first_clip.get("file", "")) and g._audio_stream != null and g._audio_player.stream == g._audio_stream and not g._audio_player.playing, "Prison audio : premier clip chargé sans lecture automatique")
	_check(g._audio_title.text == str(first_clip.get("name", "")) and g._audio_info.text.contains("OGG") and g._audio_info.text.contains("Hz") and g._audio_info.text.contains("stéréo") and g._audio_time_label.text == "0:00 / " + g._fmt_time(g._audio_stream.get_length()), "Prison audio : fiche du clip et durée affichée")
	_check(not g._audio_play_button.disabled and not g._audio_stop_button.disabled and g._audio_play_button.text == "▶ Écouter", "Prison audio : boutons de lecture actifs")
	var clip_btn: Button = g._audio_buttons[str(first_clip.get("file", ""))]
	clip_btn.pressed.emit()
	await _wait(3)
	var first_len: float = g._audio_stream.get_length() if g._audio_stream != null else -1.0
	_check(g._audio_player.playing and g._audio_stream is AudioStreamOggVorbis and absf(first_len - float(first_clip.get("duration", 0.0))) < 0.2 and g._audio_play_button.text == "Pause", "Prison audio : clic sur %s lance la lecture OGG (%.3f s)" % [str(first_clip.get("name", "")), first_len])
	await _wait_ms(300)
	var prog_pos: float = g._audio_player.get_playback_position()
	_check(prog_pos > 0.05 and g._audio_progress.value > 0.05 and absf(g._audio_progress.value - prog_pos) < 0.2 and g._audio_progress.max_value >= 37.0, "Prison audio : la barre de progression avance pendant la lecture (%.2f s)" % prog_pos)
	g._audio_play_button.pressed.emit()
	await _wait(2)
	_check(not g._audio_player.playing and g._audio_player.stream_paused and g._audio_play_button.text == "▶ Reprendre", "Prison audio : pause")
	g._audio_play_button.pressed.emit()
	await _wait(2)
	_check(g._audio_player.playing and not g._audio_player.stream_paused and g._audio_play_button.text == "Pause", "Prison audio : reprise après pause")
	g._audio_stop_button.pressed.emit()
	await _wait(2)
	_check(not g._audio_player.playing and not g._audio_player.stream_paused and g._audio_play_button.text == "▶ Écouter" and g._audio_progress.value == 0.0 and g._audio_time_label.text.begins_with("0:00 / "), "Prison audio : arrêt remet la lecture à zéro")
	# Recherche pendant la lecture : un filtre qui garde le clip ne coupe pas la lecture
	g._on_audio_button(first_clip)
	await _wait(3)
	g._search_edit.text = "music"
	g._search = "music"
	g._apply_search()
	await _wait(3)
	var music_count := 0
	for a in g._manifests["prison"].get("audio", []):
		if str(a.get("name", "")).to_lower().contains("music") or str(a.get("file", "")).to_lower().contains("music"):
			music_count += 1
	_check(music_count > 0 and g._items.size() == music_count and g._audio_buttons.size() == mini(music_count, 20) and g._count_label.text.contains("clip(s) audio") and g._count_label.text.contains("police(s)") and g._count_label.text.contains("filtre"), "recherche audio « music » = %d clip(s)" % music_count)
	_check(g._selected_audio_file == str(first_clip.get("file", "")) and g._audio_player.playing and not g._audio_play_button.disabled and g._audio_title.text == str(first_clip.get("name", "")), "recherche « music » : le clip en cours reste sélectionné et continue de jouer")
	_check(g._font_items.is_empty() and g._font_buttons.is_empty() and g._font_title.text == "Aucune police" and g._font_info.text.contains("filtre") and g._font_info.text.contains("music"), "filtre clip seul : message de filtre pour les polices")
	# Filtre sans résultat : la lecture s'arrête et la page vide remplace les contrôles
	g._search_edit.text = "zzzz"
	g._search = "zzzz"
	g._apply_search()
	await _wait(3)
	_check(g._content_child is Label and g._items.is_empty() and g._font_items.is_empty() and not g._audio_player.playing and g._audio_stream == null and g._audio_player.stream == null and g._audio_buttons.is_empty() and g._font_buttons.is_empty(), "filtre sans résultat : lecture arrêtée, flux libéré, boutons oubliés")
	_check(g._count_label.text.contains("0 clip(s) audio") and g._count_label.text.contains("0 police(s)") and g._count_label.text.contains("filtre"), "filtre sans résultat : compteur à zéro")
	# Filtre police seule : 0 clip, message de filtre
	g._search_edit.text = "LiberationSans"
	g._search = "LiberationSans"
	g._apply_search()
	await _wait(3)
	_check(g._items.is_empty() and g._font_items.size() == 1 and g._audio_buttons.is_empty() and g._audio_stream == null and g._audio_info.text.contains("Aucun clip audio") and g._audio_info.text.contains("filtre") and g._audio_info.text.contains("LiberationSans") and g._font_title.text == "LiberationSans", "filtre police seule : message de filtre pour les clips")
	g._search_edit.text = ""
	g._search = ""
	g._apply_search()
	await _wait(3)
	_check(g._selected_audio_file == str(first_clip.get("file", "")) and g._audio_stream != null and not g._audio_player.playing and g._audio_info.text.contains("audio/gacha_music.ogg"), "retour sans filtre : premier clip rechargé sans lecture")

	# Polices Prison : aperçu et changement par bouton
	_check(g._font_buttons.size() == 2 and g._font_items.size() == 2, "Prison polices : 2 boutons")
	var lib_item: Dictionary = {}
	var fff_item: Dictionary = {}
	for f in g._font_items:
		if str(f.get("name", "")) == "LiberationSans":
			lib_item = f
		elif str(f.get("name", "")) == "FFF Forward":
			fff_item = f
	_check(not lib_item.is_empty() and g._selected_font_file == str(lib_item.get("file", "")) and g._font_title.text == "LiberationSans", "Prison polices : LiberationSans sélectionnée automatiquement")
	_check(g._font_font is FontFile and g._font_preview.get_theme_font("font") == g._font_font and g._font_preview.text.contains("ABCDEFGHIJKLMNOPQRSTUVWXYZ") and g._font_preview.text.contains("Économie") and g._font_info.text.contains("TTF") and g._font_info.text.contains("fonts/LiberationSans.ttf"), "Prison polices : aperçu rendu avec la police chargée")
	if not fff_item.is_empty() and g._font_buttons.has(str(fff_item.get("file", ""))):
		var fff_btn: Button = g._font_buttons[str(fff_item.get("file", ""))]
		_check(fff_btn.get_theme_font("font") == g._load_font(fff_item), "bouton de police rendu avec sa propre police")
		fff_btn.pressed.emit()
		await _wait(2)
		_check(g._selected_font_file == str(fff_item.get("file", "")) and g._font_title.text == "FFF Forward" and g._font_font is FontFile and g._font_preview.get_theme_font("font") == g._font_font, "clic sur FFF Forward change l'aperçu")
	# Pagination pendant la lecture : le clip reste sélectionné et continue de jouer
	g._on_audio_button(first_clip)
	await _wait(3)
	g._on_next_page()
	await _wait(3)
	_check(g._page == 1 and g._page_label.text == "Page 2 / 11" and g._audio_buttons.size() == 20 and g._selected_audio_file == str(first_clip.get("file", "")) and g._audio_player.playing and g._audio_stream != null, "Prison audio : page 2 garde le clip sélectionné et la lecture continue")
	g._on_prev_page()
	await _wait(3)
	_check(g._page == 0 and g._selected_audio_file == str(first_clip.get("file", "")) and g._audio_player.playing and g._audio_buttons.has(str(first_clip.get("file", ""))), "Prison audio : retour page 1, le clip est toujours sélectionné et lu")
	g._on_audio_stop_pressed()

	# Police Chief : les 6 clips MP3 se lisent
	g._on_tab_selected("audio_policechief")
	await _wait(3)
	var mp3_item: Dictionary = {}
	for a in g._manifests["policechief"].get("audio", []):
		if str(a.get("format", "")) == "mp3":
			mp3_item = a
			break
	_check(not mp3_item.is_empty(), "Police Chief : un clip MP3 présent")
	if not mp3_item.is_empty():
		g._on_audio_button(mp3_item)
		await _wait(3)
		var mp3_len: float = g._audio_stream.get_length() if g._audio_stream != null else -1.0
		_check(g._audio_stream is AudioStreamMP3 and g._audio_player.playing and absf(mp3_len - float(mp3_item.get("duration", 0.0))) < 0.2 and g._audio_info.text.contains("MP3") and g._audio_title.text == str(mp3_item.get("name", "")), "Police Chief : le clip MP3 %s se lit (%.3f s)" % [str(mp3_item.get("name", "")), mp3_len])
		g._on_audio_stop_pressed()

	# Jeux sans clip audio : seules les polices sont listées
	g._on_tab_selected("audio_lumber")
	await _wait(3)
	_check(g._items.is_empty() and g._font_items.size() == 6 and g._font_buttons.size() == 6 and g._audio_buttons.is_empty(), "Lumber audio : 0 clip, 6 polices listées")
	_check(g._audio_stream == null and g._audio_player.stream == null and g._audio_play_button.disabled and g._audio_stop_button.disabled and g._audio_title.text == "Aucun clip audio", "Lumber audio : lecteur vide et boutons désactivés")
	_check(g._font_title.text == "PerfectDOSVGA437" and g._font_font is FontFile and g._font_preview.get_theme_font("font") == g._font_font and g._count_label.text.contains("0 clip(s) audio") and g._count_label.text.contains("6 police(s)"), "Lumber audio : première police PerfectDOSVGA437 et compteur")
	g._on_tab_selected("audio_empiretv")
	await _wait(3)
	_check(g._items.is_empty() and g._font_items.size() == 1 and g._font_title.text == "Arial" and g._font_font is FontFile and g._font_preview.get_theme_font("font") == g._font_font, "Empire TV audio : 0 clip, police Arial affichée")

	# Sélecteurs de jeu et de type depuis l'onglet Audio
	g._on_kind_selected("audio")
	await _wait(3)
	_check(g._tab == "audio_empiretv" and g._items.is_empty() and g._font_items.size() == 1, "sélecteur de type Audio garde le jeu")
	g._on_game_selected("hotel")
	await _wait(3)
	_check(g._tab == "audio_hotel" and g._items.size() == 116 and g._font_items.size() == 4 and g._audio_buttons.size() == 20, "sélecteur de jeu garde le type Audio")
	g._on_kind_selected("ui")
	await _wait(3)
	_check(g._tab == "ui_hotel" and g._items.size() == 913, "sélecteur de type garde le jeu depuis Audio")

	# Tous les clips et toutes les polices se décodent
	var clips_loaded := 0
	var clips_bad := 0
	for game in audio_expected:
		if int(audio_expected[game]) == 0:
			continue
		g._on_tab_selected("audio_" + str(game))
		await _wait(2)
		for a in g._manifests[str(game)].get("audio", []):
			var stream: AudioStream = g._load_audio_stream(a)
			if stream != null and stream.get_length() > 0.01:
				clips_loaded += 1
			else:
				clips_bad += 1
	_check(clips_loaded == 772 and clips_bad == 0, "les 772 clips audio se décodent (OGG/MP3)")
	var fonts_loaded := 0
	var fonts_bad := 0
	for game in font_expected:
		g._on_tab_selected("audio_" + str(game))
		await _wait(2)
		for f in g._manifests[str(game)].get("fonts", []):
			var font: Font = g._load_font(f)
			if font is FontFile and (font as FontFile).get_face_count() >= 1:
				fonts_loaded += 1
			else:
				fonts_bad += 1
	_check(fonts_loaded == 20 and fonts_bad == 0, "les 20 polices se chargent (TTF/OTF)")

	# Changer d'onglet arrête la lecture
	g._on_tab_selected("audio_prison")
	await _wait(3)
	g._on_audio_button(g._items[0])
	await _wait(3)
	_check(g._audio_player.playing, "lecture lancée avant changement d'onglet")
	g._on_tab_selected("ui_prison")
	await _wait(2)
	_check(not g._audio_player.playing and g._audio_stream == null and g._audio_player.stream == null, "changer d'onglet arrête la lecture audio")

	_finish()
