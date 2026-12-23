extends Control
## Galerie des assets extraits des APK (Prison Empire Tycoon, Idle Lumber Empire,
## Hotel Empire Tycoon, Idle Police Tycoon, Police Chief, Empire TV Tycoon, TV Empire Tycoon).
## Scène autonome : res://scenes/ApkGallery.tscn. Elle lit directement les PNG, GLB,
## TextAssets, fichiers audio (OGG/MP3), polices (TTF/OTF) et ui/hierarchy.json du
## dossier local ignoré par Git apk_local/ à la racine du dépôt,
## sans dépendre de l'import Godot, avec pagination et recherche.

const APK_LOCAL_DIR := "apk_local"
const PAGE_UI := 30
const PAGE_MODELS := 24
const PAGE_TEXTS := 24
const TEXT_PREVIEW_MAX_CHARS := 200000
const TEXT_PREVIEW_MAX_LINE := 2000
const PAGE_AUDIO := 20
const FONT_PREVIEW_SIZE := 22
const FONT_PREVIEW_TEXT := "ABCDEFGHIJKLMNOPQRSTUVWXYZ\nabcdefghijklmnopqrstuvwxyz\n0123456789 € $ ! ? & @ # % ( ) [ ] { }\nÉconomie : 1 234 € — Hôtel, police, prison, télévision.\nThe quick brown fox jumps over the lazy dog."
const COLORS := {
	"bg": Color("0b1428"),
	"panel": Color("101d38"),
	"panel_light": Color("172b50"),
	"border": Color("274472"),
	"accent": Color("ffb347"),
	"text": Color("e8f0ff"),
	"muted": Color("9fb3d4"),
}

const GAMES := [
	{"id": "prison", "label": "Prison Empire Tycoon", "short": "Prison Empire", "dir": "prison_empire"},
	{"id": "lumber", "label": "Idle Lumber Empire", "short": "Idle Lumber", "dir": "lumber_inc"},
	{"id": "hotel", "label": "Hotel Empire Tycoon", "short": "Hotel Empire", "dir": "hotel_empire_tycoon"},
	{"id": "idlepolice", "label": "Idle Police Tycoon", "short": "Idle Police", "dir": "idle_police_tycoon"},
	{"id": "policechief", "label": "Police Chief", "short": "Police Chief", "dir": "police_chief"},
	{"id": "empiretv", "label": "Empire TV Tycoon", "short": "Empire TV", "dir": "empire_tv_tycoon"},
	{"id": "tvempire", "label": "TV Empire Tycoon", "short": "TV Empire", "dir": "tv_empire_tycoon"},
]
const KINDS := [
	{"id": "ui", "label": "2D / UI"},
	{"id": "models", "label": "Modèles 3D"},
	{"id": "texts", "label": "Textes"},
	{"id": "hierarchy", "label": "Interface"},
	{"id": "audio", "label": "Audio & polices"},
]

var _apk_root := ""
var _manifests: Dictionary = {}
var _hierarchies: Dictionary = {}
var _tab := "ui_prison"
var _page := 0
var _search := ""
var _items: Array = []
var _game_buttons: Dictionary = {}
var _kind_buttons: Dictionary = {}

var _search_edit: LineEdit
var _count_label: Label
var _page_label: Label
var _prev_button: Button
var _next_button: Button
var _content_host: PanelContainer
var _content_child: Control
var _search_timer: Timer

var _overlay: Control
var _overlay_title: Label
var _overlay_image: TextureRect
var _overlay_info: Label

var _stage: Node3D
var _holder: Node3D
var _cam: Camera3D
var _model_info: Label
var _selected_model_file := ""
var _model_buttons: Dictionary = {}

var _selected_text_file := ""
var _text_buttons: Dictionary = {}
var _text_info: Label
var _text_editor: TextEdit

var _selected_hierarchy_path := ""
var _hierarchy_view: Array = []
var _hierarchy_matches := 0
var _hierarchy_lines := 0
var _hierarchy_building := false
var _hierarchy_tree: Tree
var _hierarchy_title: Label
var _hierarchy_path_label: Label
var _hierarchy_canvas_label: Label
var _hierarchy_meta: Label
var _hierarchy_rect: Label
var _hierarchy_json: TextEdit
var _mono_font: Font

var _font_items: Array = []
var _selected_font_file := ""
var _font_buttons: Dictionary = {}
var _fonts: Dictionary = {}
var _font_font: Font
var _font_title: Label
var _font_info: Label
var _font_preview: Label

var _audio_player: AudioStreamPlayer
var _audio_stream: AudioStream
var _audio_buttons: Dictionary = {}
var _selected_audio_file := ""
var _audio_title: Label
var _audio_info: Label
var _audio_play_button: Button
var _audio_stop_button: Button
var _audio_progress: ProgressBar
var _audio_time_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apk_root = resolve_apk_root()
	_load_manifests()
	_build_base()
	_build_overlay()
	_refresh_tab_buttons()
	_on_tab_selected(_tab)


func _process(delta: float) -> void:
	if _holder and is_instance_valid(_holder) and _holder.visible:
		_holder.rotate_y(delta * 0.6)
	if _audio_player and is_instance_valid(_audio_player) and _audio_stream != null and (_audio_player.playing or _audio_player.stream_paused):
		_update_audio_progress()


func _unhandled_input(event: InputEvent) -> void:
	if _overlay and _overlay.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_overlay.visible = false
		get_viewport().set_input_as_handled()


static func resolve_apk_root() -> String:
	## Dossier local ignoré par Git : apk_local/ à la racine du dépôt (à côté de Godot/).
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path().path_join(APK_LOCAL_DIR)


func _load_manifests() -> void:
	for g in GAMES:
		var path := _apk_root.path_join(str(g.dir)).path_join("manifest.json")
		var txt := FileAccess.get_file_as_string(path)
		if txt.is_empty():
			continue
		var parsed = JSON.parse_string(txt)
		if parsed is Dictionary:
			_manifests[str(g.id)] = parsed
	if _manifests.is_empty():
		push_warning("Assets APK locaux absents : %s (dossier ignoré par Git ; voir Godot/README.md)" % _apk_root)


func _ensure_hierarchy(game: String) -> Dictionary:
	# Chargée à la demande : l'arborescence de Police Chief pèse plusieurs mégaoctets.
	if _hierarchies.has(game):
		return _hierarchies[game]
	var meta: Dictionary = _manifests.get(game, {})
	var hier_rel := str(meta.get("ui", {}).get("hierarchy", {}).get("file", "ui/hierarchy.json"))
	var path := _apk_root.path_join(str(_game_meta(game).get("dir", ""))).path_join(hier_rel)
	var htxt := FileAccess.get_file_as_string(path)
	var hparsed = JSON.parse_string(htxt)
	if hparsed is Dictionary:
		_hierarchies[game] = hparsed
		return hparsed
	push_error("Hiérarchie UI introuvable : " + path)
	_hierarchies[game] = {}
	return {}


func _style(color: Color, radius: int = 10, border: int = 0, border_color: Color = COLORS.border) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_color
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _get_mono_font() -> Font:
	if _mono_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Courier New", "monospace"])
		_mono_font = f
	return _mono_font


func _make_button(text: String, min_width: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", COLORS.text)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", COLORS.accent)
	b.add_theme_stylebox_override("normal", _style(COLORS.panel_light, 8, 1))
	b.add_theme_stylebox_override("hover", _style(Color("213c6c"), 8, 1, COLORS.accent))
	b.add_theme_stylebox_override("pressed", _style(Color("2b4b84"), 8, 2, COLORS.accent))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if min_width > 0.0:
		b.custom_minimum_size.x = min_width
	return b


func _make_readonly_text(min_size: Vector2, font_size: int = 12) -> TextEdit:
	var te := TextEdit.new()
	te.editable = false
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.scroll_smooth = true
	te.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	te.size_flags_vertical = Control.SIZE_EXPAND_FILL
	te.custom_minimum_size = min_size
	te.add_theme_font_override("font", _get_mono_font())
	te.add_theme_font_size_override("font_size", font_size)
	te.add_theme_color_override("font_color", COLORS.text)
	te.add_theme_stylebox_override("normal", _style(Color("0c1830"), 8, 1))
	te.add_theme_stylebox_override("read_only", _style(Color("0c1830"), 8, 1))
	te.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return te


func _apply_tree_style(tree: Tree) -> void:
	tree.add_theme_font_size_override("font_size", 12)
	tree.add_theme_font_size_override("title_button_font_size", 12)
	tree.add_theme_color_override("font_color", COLORS.text)
	tree.add_theme_color_override("font_hovered_color", Color.WHITE)
	tree.add_theme_color_override("font_selected_color", COLORS.text)
	tree.add_theme_color_override("title_button_color", COLORS.muted)
	tree.add_theme_color_override("guide_color", COLORS.border)
	tree.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tree.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	tree.add_theme_stylebox_override("selected", _style(Color("2b4b84"), 6, 1, COLORS.accent))
	tree.add_theme_stylebox_override("selected_focus", _style(Color("2b4b84"), 6, 1, COLORS.accent))
	tree.add_theme_stylebox_override("cursor", _style(Color("213c6c"), 6, 1))
	tree.add_theme_stylebox_override("cursor_unfocused", _style(Color("213c6c"), 6, 1))


func _make_asset_list(parent: VBoxContainer) -> GridContainer:
	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(list_scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(grid)
	return grid


func _add_asset_button(grid: GridContainer, button_map: Dictionary, item: Dictionary, tooltip: String, callback: Callable) -> void:
	var full_name := str(item.get("name", "sans nom"))
	var short := full_name if full_name.length() <= 26 else full_name.substr(0, 25) + "…"
	var b := _make_button(short, 195)
	b.custom_minimum_size.y = 30
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.tooltip_text = tooltip
	b.pressed.connect(callback.bind(item))
	grid.add_child(b)
	button_map[str(item.get("file", ""))] = b


func _highlight_asset_buttons(button_map: Dictionary, selected_file: String) -> void:
	for file in button_map:
		var btn: Button = button_map[file]
		if btn == null or not is_instance_valid(btn):
			continue
		if file == selected_file:
			btn.add_theme_stylebox_override("normal", _style(Color("2b4b84"), 8, 2, COLORS.accent))
		else:
			btn.add_theme_stylebox_override("normal", _style(COLORS.panel_light, 8, 1))


func _build_base() -> void:
	var bg := ColorRect.new()
	bg.color = COLORS.bg
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	# En-tête
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)
	var title := Label.new()
	title.text = "ASSETS DES APK"
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", COLORS.accent)
	header.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "7 jeux décompilés — images, textes, interfaces, modèles 3D, audio et polices"
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", COLORS.muted)
	header.add_child(subtitle)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_btn := _make_button("FERMER", 96)
	close_btn.pressed.connect(func(): get_tree().quit())
	header.add_child(close_btn)

	# Sélecteur de jeu
	var game_bar := HBoxContainer.new()
	game_bar.add_theme_constant_override("separation", 6)
	root_vbox.add_child(game_bar)
	for g in GAMES:
		var game_btn := _make_button(str(g.short))
		game_btn.add_theme_font_size_override("font_size", 12)
		game_btn.toggle_mode = true
		game_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		game_btn.tooltip_text = str(g.label)
		game_btn.pressed.connect(_on_game_selected.bind(g.id))
		game_bar.add_child(game_btn)
		_game_buttons[str(g.id)] = game_btn

	# Type d'assets
	var tabs_bar := HBoxContainer.new()
	tabs_bar.add_theme_constant_override("separation", 6)
	root_vbox.add_child(tabs_bar)
	for k in KINDS:
		var btn := _make_button(str(k.label))
		btn.add_theme_font_size_override("font_size", 12)
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_kind_selected.bind(k.id))
		tabs_bar.add_child(btn)
		_kind_buttons[str(k.id)] = btn

	# Barre d'outils
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	root_vbox.add_child(toolbar)
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Rechercher un nom (ex. button, ch_, tx_)…"
	_search_edit.custom_minimum_size = Vector2(340, 32)
	_search_edit.add_theme_font_size_override("font_size", 13)
	_search_edit.add_theme_color_override("font_color", COLORS.text)
	_search_edit.add_theme_color_override("placeholder_color", COLORS.muted)
	_search_edit.add_theme_stylebox_override("normal", _style(COLORS.panel, 8, 1))
	_search_edit.add_theme_stylebox_override("focus", _style(COLORS.panel_light, 8, 1, COLORS.accent))
	_search_edit.text_changed.connect(_on_search_changed)
	toolbar.add_child(_search_edit)
	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 13)
	_count_label.add_theme_color_override("font_color", COLORS.muted)
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(_count_label)
	_prev_button = _make_button("◀ Précédent")
	_prev_button.pressed.connect(_on_prev_page)
	toolbar.add_child(_prev_button)
	_page_label = Label.new()
	_page_label.add_theme_font_size_override("font_size", 13)
	_page_label.add_theme_color_override("font_color", COLORS.text)
	_page_label.custom_minimum_size.x = 110
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toolbar.add_child(_page_label)
	_next_button = _make_button("Suivant ▶")
	_next_button.pressed.connect(_on_next_page)
	toolbar.add_child(_next_button)

	# Conteneur de contenu
	_content_host = PanelContainer.new()
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.add_theme_stylebox_override("panel", _style(COLORS.panel, 12, 1))
	root_vbox.add_child(_content_host)

	_search_timer = Timer.new()
	_search_timer.one_shot = true
	_search_timer.wait_time = 0.22
	_search_timer.timeout.connect(_apply_search)
	add_child(_search_timer)

	_audio_player = AudioStreamPlayer.new()
	_audio_player.finished.connect(_update_audio_controls)
	add_child(_audio_player)


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.gui_input.connect(_on_overlay_input)
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(COLORS.panel, 14, 2, COLORS.accent))
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)
	_overlay_title = Label.new()
	_overlay_title.add_theme_font_size_override("font_size", 19)
	_overlay_title.add_theme_color_override("font_color", COLORS.accent)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_overlay_title)
	_overlay_image = TextureRect.new()
	_overlay_image.custom_minimum_size = Vector2(900, 540)
	_overlay_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overlay_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox.add_child(_overlay_image)
	_overlay_info = Label.new()
	_overlay_info.add_theme_font_size_override("font_size", 13)
	_overlay_info.add_theme_color_override("font_color", COLORS.muted)
	_overlay_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_overlay_info)


func _refresh_tab_buttons() -> void:
	var info := _tab_info()
	for id in _game_buttons:
		_game_buttons[id].set_pressed_no_signal(id == str(info.game))
	for id in _kind_buttons:
		_kind_buttons[id].set_pressed_no_signal(id == str(info.kind))


func _on_game_selected(game_id: String) -> void:
	_on_tab_selected("%s_%s" % [str(_tab_info().kind), game_id])


func _on_kind_selected(kind_id: String) -> void:
	_on_tab_selected("%s_%s" % [kind_id, str(_tab_info().game)])


func _on_tab_selected(tab_id: String) -> void:
	_tab = tab_id
	_page = 0
	_selected_model_file = ""
	_selected_text_file = ""
	_selected_hierarchy_path = ""
	_clear_audio()
	_selected_font_file = ""
	_font_font = null
	_search = ""
	_search_edit.text = ""
	_search_timer.stop()
	match _tab_kind():
		"texts":
			_search_edit.placeholder_text = "Rechercher un texte (ex. FR_, UI, Atlas)…"
		"hierarchy":
			_search_edit.placeholder_text = "Rechercher un nœud (ex. Button, Popup, Panel)…"
		"audio":
			_search_edit.placeholder_text = "Rechercher un clip ou une police…"
		_:
			_search_edit.placeholder_text = "Rechercher un nom (ex. button, ch_, tx_)…"
	_refresh_tab_buttons()
	_rebuild_items()


func _on_search_changed(new_text: String) -> void:
	_search = new_text
	_search_timer.start()


func _apply_search() -> void:
	_page = 0
	_rebuild_items()


func _on_prev_page() -> void:
	if _page > 0:
		_page -= 1
		_update_page()


func _on_next_page() -> void:
	var page_size := _page_size()
	var pages := maxi(1, int(ceil(float(_items.size()) / float(page_size))))
	if _page < pages - 1:
		_page += 1
		_update_page()


func _game_meta(game: String) -> Dictionary:
	for g in GAMES:
		if str(g.id) == game:
			return g
	return GAMES[0]


func _tab_info() -> Dictionary:
	var parts := _tab.split("_")
	var kind := parts[0] if parts.size() > 0 else "ui"
	var game := parts[1] if parts.size() > 1 else "prison"
	return {"id": _tab, "kind": kind, "game": game}


func _tab_kind() -> String:
	return str(_tab_info().kind)


func _page_size() -> int:
	match _tab_kind():
		"ui":
			return PAGE_UI
		"models":
			return PAGE_MODELS
		"texts":
			return PAGE_TEXTS
		"audio":
			return PAGE_AUDIO
	return 1


func _game_dir() -> String:
	return str(_game_meta(str(_tab_info().game)).get("dir", "prison_empire"))


func _game_label() -> String:
	return str(_game_meta(str(_tab_info().game)).get("label", ""))


func _as_dict(value) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _rebuild_items() -> void:
	_items = []
	_font_items = []
	_hierarchy_view = []
	_hierarchy_matches = 0
	_hierarchy_lines = 0
	var info := _tab_info()
	var manifest: Dictionary = _manifests.get(info.game, {})
	if manifest.is_empty():
		_update_page()
		return
	var needle := _search.strip_edges().to_lower()
	match _tab_kind():
		"ui":
			var ui: Dictionary = manifest.get("ui", {})
			for s in ui.get("sprites", []):
				var item: Dictionary = s.duplicate()
				item["kind"] = "sprite"
				if needle.is_empty() or str(item.get("name", "")).to_lower().contains(needle):
					_items.append(item)
			for t in ui.get("textures", []):
				var item: Dictionary = t.duplicate()
				item["kind"] = "texture"
				if needle.is_empty() or str(item.get("name", "")).to_lower().contains(needle):
					_items.append(item)
		"models":
			for m in manifest.get("models", []):
				if needle.is_empty() or str(m.get("name", "")).to_lower().contains(needle):
					_items.append(m)
		"texts":
			var ui: Dictionary = manifest.get("ui", {})
			for t in ui.get("texts", []):
				if not (t is Dictionary):
					continue
				if needle.is_empty() or str(t.get("name", "")).to_lower().contains(needle) or str(t.get("file", "")).to_lower().contains(needle):
					_items.append(t)
		"audio":
			for a in manifest.get("audio", []):
				if not (a is Dictionary):
					continue
				if needle.is_empty() or str(a.get("name", "")).to_lower().contains(needle) or str(a.get("file", "")).to_lower().contains(needle):
					_items.append(a)
			for f in manifest.get("fonts", []):
				if not (f is Dictionary):
					continue
				if needle.is_empty() or str(f.get("name", "")).to_lower().contains(needle) or str(f.get("file", "")).to_lower().contains(needle):
					_font_items.append(f)
		"hierarchy":
			var hier: Dictionary = _ensure_hierarchy(str(info.game))
			for c in hier.get("canvases", []):
				if not (c is Dictionary):
					continue
				var canvas: Dictionary = c
				var full_tree := _as_dict(canvas.get("tree"))
				if needle.is_empty():
					_hierarchy_view.append(canvas)
					_hierarchy_matches += int(canvas.get("node_count", _count_all_nodes(full_tree)))
					_hierarchy_lines += _count_all_nodes(full_tree)
					continue
				if full_tree.is_empty():
					continue
				var filtered := _filter_hierarchy_node(full_tree, needle)
				if filtered.is_empty():
					continue
				var n := _count_hierarchy_matches(filtered, needle)
				if n <= 0:
					continue
				_hierarchy_view.append({"name": str(canvas.get("name", "")), "path_id": canvas.get("path_id", 0), "node_count": int(canvas.get("node_count", 0)), "tree": filtered})
				_hierarchy_matches += n
				_hierarchy_lines += _count_all_nodes(filtered)
	_update_page()


func _update_page() -> void:
	var kind := _tab_kind()
	var filter_txt := _search.strip_edges()
	var filter_suffix := (" — filtre « %s »" % filter_txt) if not filter_txt.is_empty() else ""
	if kind == "hierarchy":
		_page = 0
		_page_label.text = "Arborescence"
		_prev_button.disabled = true
		_next_button.disabled = true
		if filter_txt.is_empty():
			_count_label.text = "%d nœud(s) sur %d Canvas" % [_hierarchy_matches, _hierarchy_view.size()]
		else:
			_count_label.text = "%d trouvé(s) · %d ligne(s) affichée(s) sur %d Canvas%s" % [_hierarchy_matches, _hierarchy_lines, _hierarchy_view.size(), filter_suffix]
	else:
		var page_size := _page_size()
		var pages := maxi(1, int(ceil(float(_items.size()) / float(page_size))))
		_page = clampi(_page, 0, pages - 1)
		_page_label.text = "Page %d / %d" % [_page + 1, pages]
		_prev_button.disabled = _page <= 0
		_next_button.disabled = _page >= pages - 1
		if kind == "audio":
			_count_label.text = "%d clip(s) audio · %d police(s)%s" % [_items.size(), _font_items.size(), filter_suffix]
		else:
			_count_label.text = "%d élément(s)%s" % [_items.size(), filter_suffix]
	if _content_child:
		_content_child.queue_free()
		_content_child = null
	var empty_result := _items.is_empty() and _font_items.is_empty() if kind == "audio" else (_hierarchy_view.is_empty() if kind == "hierarchy" else _items.is_empty())
	if empty_result:
		if kind == "audio":
			_audio_buttons.clear()
			_font_buttons.clear()
			_clear_audio()
			_selected_font_file = ""
			_font_font = null
		var empty := Label.new()
		if _manifests.is_empty():
			empty.text = "Assets APK locaux absents de :\n%s\nCopiez ou extrayez les assets des jeux dans ce dossier local ignoré par Git (voir Godot/README.md)." % _apk_root
		elif not filter_txt.is_empty():
			empty.text = "Aucun résultat pour le filtre « %s »." % filter_txt
		elif kind == "hierarchy":
			empty.text = "Aucune arborescence d'interface. Vérifiez ui/hierarchy.json dans apk_local/."
		elif kind == "texts":
			empty.text = "Aucun texte. Vérifiez ui/text/ dans apk_local/."
		elif kind == "audio":
			empty.text = "Aucun clip audio ni police pour ce jeu. Vérifiez audio/ et fonts/ dans apk_local/."
		else:
			empty.text = "Aucun élément. Vérifiez que les fichiers sont bien extraits dans apk_local/."
		empty.add_theme_font_size_override("font_size", 17)
		empty.add_theme_color_override("font_color", COLORS.muted)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_content_host.add_child(empty)
		_content_child = empty
		return
	match kind:
		"ui":
			_build_ui_page()
		"models":
			_build_models_page()
		"texts":
			_build_texts_page()
		"hierarchy":
			_build_hierarchy_page()
		"audio":
			_build_audio_page()


# ---------------------------------------------------------------------------
# Page 2D / UI
# ---------------------------------------------------------------------------

func _build_ui_page() -> void:
	var center := CenterContainer.new()
	_content_host.add_child(center)
	_content_child = center
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	center.add_child(grid)
	var start := _page * PAGE_UI
	var end := mini(start + PAGE_UI, _items.size())
	for i in range(start, end):
		grid.add_child(_make_ui_card(_items[i], i))


func _make_ui_card(item: Dictionary, index: int) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(194, 99)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = "%s\n%s — %d×%d" % [str(item.get("name", "")), "Sprite UI" if item.get("kind") == "sprite" else "Texture", int(item.get("width", 0)), int(item.get("height", 0))]
	card.add_theme_stylebox_override("panel", _style(COLORS.panel_light, 8, 1))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_gui_input.bind(index))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)
	var texrect := TextureRect.new()
	texrect.custom_minimum_size = Vector2(174, 68)
	texrect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texrect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if int(item.get("width", 0)) <= 4 or int(item.get("height", 0)) <= 4:
		texrect.stretch_mode = TextureRect.STRETCH_SCALE
	var tex := _load_texture_thumb(item.get("file", ""))
	if tex:
		texrect.texture = tex
	vbox.add_child(texrect)
	var name_label := Label.new()
	var prefix := "▣ " if item.get("kind") == "texture" else ""
	name_label.text = prefix + str(item.get("name", "sans nom"))
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_color", COLORS.text)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_label)
	return card


func _on_card_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_show_overlay(_items[index])


func _asset_abs_path(rel_file: String) -> String:
	return _apk_root.path_join(_game_dir()).path_join(rel_file)


func _load_texture_thumb(rel_file: String, max_side: int = 320) -> ImageTexture:
	var img := Image.new()
	var err := img.load(_asset_abs_path(rel_file))
	if err != OK:
		return null
	if img.get_width() > max_side or img.get_height() > max_side:
		var f := float(max_side) / float(maxi(img.get_width(), img.get_height()))
		img.resize(maxi(1, int(img.get_width() * f)), maxi(1, int(img.get_height() * f)), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


func _show_overlay(item: Dictionary) -> void:
	var full := Image.new()
	var err := full.load(_asset_abs_path(item.get("file", "")))
	if err != OK:
		return
	_overlay_title.text = str(item.get("name", "sans nom"))
	_overlay_image.texture = ImageTexture.create_from_image(full)
	# Les bandes de 1 px (gradients) sont etirees pour rester visibles en grand.
	if full.get_width() <= 4 or full.get_height() <= 4:
		_overlay_image.stretch_mode = TextureRect.STRETCH_SCALE
	else:
		_overlay_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var kind_label := "Sprite UI" if item.get("kind") == "sprite" else "Texture"
	_overlay_info.text = "%s — %d×%d — %.1f Ko — %s\nClic ou Échap pour fermer" % [
		kind_label, int(item.get("width", full.get_width())), int(item.get("height", full.get_height())),
		float(item.get("bytes", 0)) / 1024.0, _game_label()
	]
	_overlay.visible = true


func _on_overlay_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_overlay.visible = false


# ---------------------------------------------------------------------------
# Page modèles 3D
# ---------------------------------------------------------------------------

func _build_models_page() -> void:
	_model_buttons.clear()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_content_host.add_child(hbox)
	_content_child = hbox

	# Liste paginée des modèles
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 410
	left.add_theme_constant_override("separation", 6)
	hbox.add_child(left)
	var grid := _make_asset_list(left)
	var start := _page * PAGE_MODELS
	var end := mini(start + PAGE_MODELS, _items.size())
	for i in range(start, end):
		var item: Dictionary = _items[i]
		var tip := "%s\n%d triangles — %d sommets" % [str(item.get("name", "sans nom")), int(item.get("triangles", 0)), int(item.get("vertices", 0))]
		_add_asset_button(grid, _model_buttons, item, tip, _on_model_button)

	# Aperçu 3D
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	hbox.add_child(right)
	var vp_container := SubViewportContainer.new()
	vp_container.stretch = true
	vp_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_container.custom_minimum_size = Vector2(520, 420)
	right.add_child(vp_container)
	var vp := SubViewport.new()
	vp.size = Vector2i(760, 500)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp_container.add_child(vp)
	_setup_stage(vp)
	_model_info = Label.new()
	_model_info.add_theme_font_size_override("font_size", 13)
	_model_info.add_theme_color_override("font_color", COLORS.muted)
	_model_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_model_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_model_info.custom_minimum_size.y = 42
	right.add_child(_model_info)

	if _items.is_empty():
		return
	# Sélection : modèle conservé s'il est sur la page courante, sinon premier de la page.
	var chosen: Dictionary = _items[start]
	if not _selected_model_file.is_empty():
		for i in range(start, end):
			if str(_items[i].get("file", "")) == _selected_model_file:
				chosen = _items[i]
				break
	_on_model_button(chosen)


func _setup_stage(vp: SubViewport) -> void:
	_stage = Node3D.new()
	vp.add_child(_stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("111c33")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.0
	we.environment = env
	_stage.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	_stage.add_child(light)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.current = true
	_stage.add_child(_cam)
	_holder = Node3D.new()
	_stage.add_child(_holder)


func _on_model_button(item: Dictionary) -> void:
	_selected_model_file = str(item.get("file", ""))
	_highlight_asset_buttons(_model_buttons, _selected_model_file)
	_load_model(item)


func _load_model(item: Dictionary) -> void:
	if _holder == null or not is_instance_valid(_holder):
		return
	for c in _holder.get_children():
		c.queue_free()
	_holder.rotation = Vector3.ZERO
	_holder.position = Vector3.ZERO
	var abs_path := _asset_abs_path(item.get("file", ""))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(abs_path, state)
	if err != OK:
		_model_info.text = "Impossible de charger %s (erreur %d)" % [str(item.get("name", "")), err]
		return
	var scene := doc.generate_scene(state)
	if scene == null:
		_model_info.text = "Scène vide pour " + str(item.get("name", ""))
		return
	_holder.add_child(scene)
	var box := _combined_aabb(scene)
	if box.size == Vector3.ZERO:
		_model_info.text = str(item.get("name", "")) + " — géométrie vide"
		return
	var center := box.position + box.size * 0.5
	var radius := maxf(box.size.length() * 0.5, 0.05)
	_holder.position = -center
	var dir := Vector3(1.15, 0.85, 1.7).normalized()
	_cam.look_at_from_position(dir * radius * 4.0, Vector3.ZERO, Vector3.UP)
	_cam.size = radius * 2.15
	_cam.near = radius * 0.01
	_cam.far = radius * 40.0
	var mats: Array = item.get("materials", [])
	_model_info.text = "%s — %d triangles, %d sommets, %d primitive(s), %.1f Ko%s" % [
		str(item.get("name", "sans nom")), int(item.get("triangles", 0)), int(item.get("vertices", 0)),
		int(item.get("submeshes", 1)), float(item.get("bytes", 0)) / 1024.0,
		(" — matière : " + ", ".join(mats)) if not mats.is_empty() else ""
	]


# ---------------------------------------------------------------------------
# Page TextAssets (ui/text)
# ---------------------------------------------------------------------------

func _build_texts_page() -> void:
	_text_buttons.clear()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_content_host.add_child(hbox)
	_content_child = hbox

	# Liste paginée des fichiers texte
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 410
	left.add_theme_constant_override("separation", 6)
	hbox.add_child(left)
	var grid := _make_asset_list(left)
	var start := _page * PAGE_TEXTS
	var end := mini(start + PAGE_TEXTS, _items.size())
	for i in range(start, end):
		var item: Dictionary = _items[i]
		var tip := "%s\n%s — %.1f Ko" % [str(item.get("name", "sans nom")), str(item.get("format", "txt")).to_upper(), float(item.get("bytes", 0)) / 1024.0]
		_add_asset_button(grid, _text_buttons, item, tip, _on_text_button)

	# Aperçu du texte (lecture seule, sélection et copie possibles)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	hbox.add_child(right)
	_text_info = Label.new()
	_text_info.add_theme_font_size_override("font_size", 13)
	_text_info.add_theme_color_override("font_color", COLORS.muted)
	_text_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_info.custom_minimum_size.y = 38
	right.add_child(_text_info)
	_text_editor = _make_readonly_text(Vector2(520, 380), 12)
	right.add_child(_text_editor)

	if _items.is_empty():
		return
	# Sélection : texte conservé s'il est sur la page courante, sinon premier de la page.
	var chosen: Dictionary = _items[start]
	if not _selected_text_file.is_empty():
		for i in range(start, end):
			if str(_items[i].get("file", "")) == _selected_text_file:
				chosen = _items[i]
				break
	_on_text_button(chosen)


func _on_text_button(item: Dictionary) -> void:
	_selected_text_file = str(item.get("file", ""))
	_highlight_asset_buttons(_text_buttons, _selected_text_file)
	_load_text_preview(item)


func _load_text_preview(item: Dictionary) -> void:
	if _text_editor == null or not is_instance_valid(_text_editor):
		return
	var rel_file := str(item.get("file", ""))
	var abs_path := _asset_abs_path(rel_file)
	if not FileAccess.file_exists(abs_path):
		_text_editor.text = ""
		_text_info.text = "Fichier introuvable : %s" % rel_file
		return
	var txt := FileAccess.get_file_as_string(abs_path)
	if txt.is_empty() and int(item.get("bytes", 0)) > 0:
		_text_editor.text = "(lecture impossible : contenu vide ou encodage invalide)"
		_text_info.text = "Lecture impossible : %s" % str(item.get("name", "sans nom"))
		return
	var total_chars := txt.length()
	var truncated := total_chars > TEXT_PREVIEW_MAX_CHARS
	var shown := txt.substr(0, TEXT_PREVIEW_MAX_CHARS) if truncated else txt
	shown = _wrap_long_lines(shown)
	if truncated:
		shown += "\n…\n[aperçu tronqué : %d premiers caractères sur %d — le fichier complet reste dans apk_local/]" % [TEXT_PREVIEW_MAX_CHARS, total_chars]
	_text_editor.text = shown
	_text_editor.scroll_vertical = 0
	var lines := 0 if txt.is_empty() else txt.count("\n") + (0 if txt.ends_with("\n") else 1)
	var fmt := str(item.get("format", "txt")).to_upper()
	var trunc_note := ""
	if truncated:
		trunc_note = " — aperçu tronqué (%d / %d caractères)" % [TEXT_PREVIEW_MAX_CHARS, total_chars]
	_text_info.text = "%s — %s, %d ligne(s), %.1f Ko — %s (%s)%s" % [
		str(item.get("name", "sans nom")), fmt, lines,
		float(item.get("bytes", txt.to_utf8_buffer().size())) / 1024.0, _game_label(), rel_file, trunc_note
	]


func _wrap_long_lines(txt: String) -> String:
	# Les TextAssets minifiés (JSON, ShaderVariantCollection) tiennent sur une seule ligne
	# géante que TextEdit met en forme très lentement : on la coupe en lignes de 2 000.
	var out := PackedStringArray()
	for line in txt.split("\n"):
		if line.length() <= TEXT_PREVIEW_MAX_LINE:
			out.append(line)
			continue
		var i := 0
		while i < line.length():
			out.append(line.substr(i, TEXT_PREVIEW_MAX_LINE))
			i += TEXT_PREVIEW_MAX_LINE
	return "\n".join(out)


# ---------------------------------------------------------------------------
# Page interface (ui/hierarchy.json)
# ---------------------------------------------------------------------------

func _count_all_nodes(node: Dictionary) -> int:
	if node.is_empty():
		return 0
	var n := 1
	for ch in node.get("children", []):
		if ch is Dictionary:
			n += _count_all_nodes(ch)
	return n


func _count_hierarchy_matches(node: Dictionary, needle: String) -> int:
	if node.is_empty() or needle.is_empty():
		return _count_all_nodes(node)
	var n := 1 if str(node.get("name", "")).to_lower().contains(needle) else 0
	for ch in node.get("children", []):
		if ch is Dictionary:
			n += _count_hierarchy_matches(ch, needle)
	return n


func _filter_hierarchy_node(node: Dictionary, needle: String) -> Dictionary:
	if node.is_empty():
		return {}
	var self_match := needle.is_empty() or str(node.get("name", "")).to_lower().contains(needle)
	var copy: Dictionary = {}
	for k in node.keys():
		if k != "children":
			copy[k] = node[k]
	if self_match:
		if node.has("children"):
			copy["children"] = node["children"]
		return copy
	var kids: Array = []
	for ch in node.get("children", []):
		if ch is Dictionary:
			var sub := _filter_hierarchy_node(ch, needle)
			if not sub.is_empty():
				kids.append(sub)
	if kids.is_empty():
		return {}
	copy["children"] = kids
	return copy


func _fmt_vec(v) -> String:
	if v is Array and v.size() >= 2:
		return "%.2f ; %.2f" % [float(v[0]), float(v[1])]
	if v is Array and v.size() == 1:
		return "%.2f" % float(v[0])
	return "—"


func _build_hierarchy_page() -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_content_host.add_child(hbox)
	_content_child = hbox

	var hier_meta: Dictionary = _manifests.get(_tab_info().game, {}).get("ui", {}).get("hierarchy", {})

	# Arbre des Canvas et GameObjects
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.45
	left_panel.add_theme_stylebox_override("panel", _style(Color("0c1830"), 8, 1))
	hbox.add_child(left_panel)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left_panel.add_child(left)
	var head := Label.new()
	if _search.strip_edges().is_empty():
		head.text = "%d Canvas visibles · %d nœud(s) · %d RectTransform — %s" % [
			_hierarchy_view.size(), _hierarchy_matches, int(hier_meta.get("rect_transforms", 0)),
			str(hier_meta.get("file", "ui/hierarchy.json"))
		]
	else:
		head.text = "%d Canvas visibles · %d trouvé(s) · %d ligne(s) affichée(s) · %d RectTransform — %s" % [
			_hierarchy_view.size(), _hierarchy_matches, _hierarchy_lines, int(hier_meta.get("rect_transforms", 0)),
			str(hier_meta.get("file", "ui/hierarchy.json"))
		]
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", COLORS.muted)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(head)
	if str(_tab_info().game) == "lumber":
		var note := Label.new()
		note.text = "L'APK de base ne contient que des Canvas techniques (WebView, e-mail, debug) : l'interface de jeu est dans les bundles Addressables distants, absents du XAPK."
		note.add_theme_font_size_override("font_size", 11)
		note.add_theme_color_override("font_color", COLORS.accent)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(note)
	elif str(_tab_info().game) == "empiretv":
		var note := Label.new()
		note.text = "Cet APK Unity 5.5 ne contient aucun Canvas ni RectTransform : l'interface est en sprites indépendants (onglet 2D / UI)."
		note.add_theme_font_size_override("font_size", 11)
		note.add_theme_color_override("font_color", COLORS.accent)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(note)

	_hierarchy_tree = Tree.new()
	_hierarchy_tree.columns = 2
	_hierarchy_tree.column_titles_visible = true
	_hierarchy_tree.set_column_title(0, "Objet")
	_hierarchy_tree.set_column_title(1, "Composants")
	_hierarchy_tree.set_column_expand(0, true)
	_hierarchy_tree.set_column_expand(1, true)
	_hierarchy_tree.set_column_expand_ratio(0, 1.0)
	_hierarchy_tree.set_column_expand_ratio(1, 1.25)
	_hierarchy_tree.set_column_custom_minimum_width(0, 170)
	_hierarchy_tree.set_column_custom_minimum_width(1, 150)
	_hierarchy_tree.set_column_clip_content(1, true)
	_hierarchy_tree.hide_root = true
	_hierarchy_tree.select_mode = Tree.SELECT_ROW
	_hierarchy_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hierarchy_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hierarchy_tree.custom_minimum_size = Vector2(520, 380)
	_apply_tree_style(_hierarchy_tree)
	left.add_child(_hierarchy_tree)

	_hierarchy_building = true
	var root := _hierarchy_tree.create_item()
	var items_by_path: Dictionary = {}
	var first_item: TreeItem = null
	for c in _hierarchy_view:
		var canvas: Dictionary = c
		var node := _as_dict(canvas.get("tree"))
		if node.is_empty():
			node = {"name": str(canvas.get("name", "Canvas")), "components": ["Canvas"]}
		var item := _hierarchy_tree.create_item(root)
		var canvas_info := {
			"name": str(canvas.get("name", "")), "path_id": int(canvas.get("path_id", 0)),
			"node_count": int(canvas.get("node_count", _count_all_nodes(node))),
		}
		_fill_hierarchy_item(item, node, str(node.get("name", "Canvas")), items_by_path, canvas_info)
		if first_item == null:
			first_item = item
	var chosen: TreeItem = first_item
	if not _selected_hierarchy_path.is_empty() and items_by_path.has(_selected_hierarchy_path):
		chosen = items_by_path[_selected_hierarchy_path]
	if chosen != null:
		chosen.select(0)
		_hierarchy_tree.scroll_to_item(chosen)
	_hierarchy_building = false

	# Panneau de détail du nœud sélectionné
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _style(COLORS.panel_light, 8, 1))
	hbox.add_child(right_panel)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right_panel.add_child(right)
	_hierarchy_title = Label.new()
	_hierarchy_title.add_theme_font_size_override("font_size", 18)
	_hierarchy_title.add_theme_color_override("font_color", COLORS.accent)
	_hierarchy_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_hierarchy_title)
	_hierarchy_path_label = Label.new()
	_hierarchy_path_label.add_theme_font_size_override("font_size", 11)
	_hierarchy_path_label.add_theme_color_override("font_color", COLORS.muted)
	_hierarchy_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_hierarchy_path_label)
	_hierarchy_canvas_label = Label.new()
	_hierarchy_canvas_label.visible = false
	_hierarchy_canvas_label.add_theme_font_size_override("font_size", 11)
	_hierarchy_canvas_label.add_theme_color_override("font_color", COLORS.accent)
	_hierarchy_canvas_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_hierarchy_canvas_label)
	_hierarchy_meta = Label.new()
	_hierarchy_meta.add_theme_font_size_override("font_size", 12)
	_hierarchy_meta.add_theme_color_override("font_color", COLORS.text)
	_hierarchy_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_hierarchy_meta)
	_hierarchy_rect = Label.new()
	_hierarchy_rect.add_theme_font_size_override("font_size", 12)
	_hierarchy_rect.add_theme_color_override("font_color", COLORS.muted)
	_hierarchy_rect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_hierarchy_rect)
	var json_label := Label.new()
	json_label.text = "Détail JSON du nœud"
	json_label.add_theme_font_size_override("font_size", 12)
	json_label.add_theme_color_override("font_color", COLORS.muted)
	right.add_child(json_label)
	_hierarchy_json = _make_readonly_text(Vector2(320, 240), 11)
	right.add_child(_hierarchy_json)

	if chosen != null:
		_show_hierarchy_detail(chosen, false)


func _fill_hierarchy_item(item: TreeItem, node: Dictionary, path: String, items_by_path: Dictionary, canvas_info: Dictionary = {}) -> void:
	var comps: Array = node.get("components", []) if node.get("components") is Array else []
	var comp_text := ", ".join(comps)
	if comp_text.length() > 70:
		comp_text = comp_text.substr(0, 68) + "…"
	var node_name := str(node.get("name", "(sans nom)"))
	item.set_text(0, node_name)
	item.set_text(1, comp_text)
	item.set_tooltip_text(0, path)
	var meta := {
		"path": path, "name": node_name, "components": comps, "rect": node.get("rect", null),
	}
	if not canvas_info.is_empty():
		meta["canvas"] = canvas_info
	item.set_metadata(0, meta)
	items_by_path[path] = item
	for ch in node.get("children", []):
		if ch is Dictionary:
			var child := item.create_child()
			_fill_hierarchy_item(child, ch, path + " / " + str(ch.get("name", "?")), items_by_path)


func _on_hierarchy_item_selected() -> void:
	if _hierarchy_building or _hierarchy_tree == null or not is_instance_valid(_hierarchy_tree):
		return
	var item := _hierarchy_tree.get_selected()
	if item != null:
		_show_hierarchy_detail(item, true)


func _show_hierarchy_detail(item: TreeItem, remember: bool = true) -> void:
	if _hierarchy_title == null or not is_instance_valid(_hierarchy_title):
		return
	var meta = item.get_metadata(0)
	if not (meta is Dictionary):
		return
	var m: Dictionary = meta
	var path := str(m.get("path", ""))
	if remember:
		_selected_hierarchy_path = path
	var node_name := str(m.get("name", ""))
	var comps: Array = m.get("components", []) if m.get("components") is Array else []
	var rect = m.get("rect", null)
	var canvas_info = m.get("canvas", null)
	_hierarchy_title.text = node_name if not node_name.is_empty() else "(sans nom)"
	_hierarchy_path_label.text = "Chemin : " + path
	if canvas_info is Dictionary:
		_hierarchy_canvas_label.visible = true
		_hierarchy_canvas_label.text = "Canvas — %d nœud(s) dans l'arbre, path_id %s" % [
			int(canvas_info.get("node_count", 0)), str(int(canvas_info.get("path_id", 0)))
		]
	else:
		_hierarchy_canvas_label.visible = false
	_hierarchy_meta.text = "Composants (%d) : %s" % [comps.size(), ", ".join(comps) if not comps.is_empty() else "aucun"]
	if rect is Dictionary:
		_hierarchy_rect.text = "RectTransform — ancres min (%s) → max (%s)\ntaille (%s) · position (%s)" % [
			_fmt_vec(rect.get("anchor_min")), _fmt_vec(rect.get("anchor_max")),
			_fmt_vec(rect.get("size")), _fmt_vec(rect.get("position"))
		]
	else:
		_hierarchy_rect.text = "Pas de RectTransform sur ce nœud."
	var kids: Array = []
	for child in item.get_children():
		kids.append(child.get_text(0))
	var detail := {"name": node_name, "path": path, "components": comps}
	if canvas_info is Dictionary:
		detail["canvas"] = canvas_info
	if rect is Dictionary:
		detail["rect_transform"] = rect
	detail["children"] = kids
	_hierarchy_json.text = JSON.stringify(detail, "  ")
	_hierarchy_json.scroll_vertical = 0


# ---------------------------------------------------------------------------
# Page Audio & polices (audio/ et fonts/)
# ---------------------------------------------------------------------------

func _fmt_time(seconds: float) -> String:
	var total := int(maxf(seconds, 0.0))
	return "%d:%02d" % [int(total / 60.0), total % 60]


func _audio_channel_label(channels: int) -> String:
	if channels == 2:
		return "stéréo"
	if channels == 1:
		return "mono"
	return "%d canaux" % channels


func _build_audio_page() -> void:
	_audio_buttons.clear()
	_font_buttons.clear()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_content_host.add_child(hbox)
	_content_child = hbox

	# Colonne de gauche : clips paginés puis polices du jeu, dans une seule liste défilante
	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size.x = 410
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hbox.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	left_scroll.add_child(left)
	var clips_head := Label.new()
	clips_head.text = "CLIPS AUDIO — %d" % _items.size()
	clips_head.add_theme_font_size_override("font_size", 12)
	clips_head.add_theme_color_override("font_color", COLORS.muted)
	left.add_child(clips_head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(grid)
	var start := _page * PAGE_AUDIO
	var end := mini(start + PAGE_AUDIO, _items.size())
	for i in range(start, end):
		var item: Dictionary = _items[i]
		var tip := "%s\n%s — %s — %s · %d Hz · %d bits — %.1f Ko — source : %s" % [
			str(item.get("name", "sans nom")), str(item.get("format", "?")).to_upper(),
			_fmt_time(float(item.get("duration", 0.0))), _audio_channel_label(int(item.get("channels", 0))),
			int(item.get("frequency", 0)), int(item.get("bits", 0)), float(item.get("bytes", 0)) / 1024.0,
			str(item.get("source", "?"))
		]
		_add_asset_button(grid, _audio_buttons, item, tip, _on_audio_button)
	var fonts_head := Label.new()
	fonts_head.text = "POLICES — %d (aperçu ci-contre)" % _font_items.size()
	fonts_head.add_theme_font_size_override("font_size", 12)
	fonts_head.add_theme_color_override("font_color", COLORS.muted)
	left.add_child(fonts_head)
	var font_grid := GridContainer.new()
	font_grid.columns = 2
	font_grid.add_theme_constant_override("h_separation", 6)
	font_grid.add_theme_constant_override("v_separation", 5)
	left.add_child(font_grid)
	for f in _font_items:
		font_grid.add_child(_make_font_button(f))

	# Colonne de droite : lecteur audio puis aperçu de la police
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	hbox.add_child(right)
	_build_audio_player_panel(right)
	_build_font_preview_panel(right)

	# Sélection : le clip en cours reste sélectionné s'il est encore dans la liste
	# filtrée ; la lecture continue pendant la pagination ou une recherche. Sinon le
	# premier clip de la page est sélectionné, sans démarrer la lecture.
	if not _items.is_empty():
		var chosen: Dictionary = {}
		if not _selected_audio_file.is_empty():
			for it in _items:
				if str(it.get("file", "")) == _selected_audio_file:
					chosen = it
					break
		if not chosen.is_empty() and _audio_stream != null:
			_highlight_asset_buttons(_audio_buttons, _selected_audio_file)
			_show_audio_item_info(chosen)
			_update_audio_controls()
		else:
			if chosen.is_empty():
				chosen = _items[start]
			_select_audio_item(chosen, false)
	else:
		if _search.strip_edges().is_empty():
			_clear_audio("Aucun clip audio pour ce jeu : seules les polices sont listées.")
		else:
			_clear_audio("Aucun clip audio ne correspond au filtre « %s »." % _search.strip_edges())

	if not _font_items.is_empty():
		var chosen_font: Dictionary = _font_items[0]
		if not _selected_font_file.is_empty():
			for f in _font_items:
				if str(f.get("file", "")) == _selected_font_file:
					chosen_font = f
					break
		_select_font_item(chosen_font)
	else:
		if _search.strip_edges().is_empty():
			_clear_font_selection("Aucune police pour ce jeu.")
		else:
			_clear_font_selection("Aucune police ne correspond au filtre « %s »." % _search.strip_edges())


func _build_audio_player_panel(parent: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color("0c1830"), 8, 1))
	parent.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	var head := Label.new()
	head.text = "LECTURE AUDIO — cliquez un clip pour l'écouter"
	head.add_theme_font_size_override("font_size", 11)
	head.add_theme_color_override("font_color", COLORS.muted)
	vbox.add_child(head)
	_audio_title = Label.new()
	_audio_title.text = "Aucun clip sélectionné"
	_audio_title.add_theme_font_size_override("font_size", 18)
	_audio_title.add_theme_color_override("font_color", COLORS.accent)
	_audio_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_audio_title)
	_audio_info = Label.new()
	_audio_info.add_theme_font_size_override("font_size", 12)
	_audio_info.add_theme_color_override("font_color", COLORS.muted)
	_audio_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_info.custom_minimum_size.y = 40
	vbox.add_child(_audio_info)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	vbox.add_child(controls)
	_audio_play_button = _make_button("▶ Écouter", 130)
	_audio_play_button.pressed.connect(_on_audio_play_pressed)
	controls.add_child(_audio_play_button)
	_audio_stop_button = _make_button("■ Arrêter", 110)
	_audio_stop_button.pressed.connect(_on_audio_stop_pressed)
	controls.add_child(_audio_stop_button)
	_audio_progress = ProgressBar.new()
	_audio_progress.show_percentage = false
	_audio_progress.custom_minimum_size = Vector2(160, 18)
	_audio_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("172b50")
	bar_bg.set_corner_radius_all(6)
	_audio_progress.add_theme_stylebox_override("background", bar_bg)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COLORS.accent
	bar_fill.set_corner_radius_all(6)
	_audio_progress.add_theme_stylebox_override("fill", bar_fill)
	controls.add_child(_audio_progress)
	_audio_time_label = Label.new()
	_audio_time_label.text = "0:00 / 0:00"
	_audio_time_label.custom_minimum_size.x = 92
	_audio_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_audio_time_label.add_theme_font_size_override("font_size", 12)
	_audio_time_label.add_theme_color_override("font_color", COLORS.text)
	controls.add_child(_audio_time_label)


func _build_font_preview_panel(parent: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _style(Color("0c1830"), 8, 1))
	parent.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	var head := Label.new()
	head.text = "APERÇU DE LA POLICE"
	head.add_theme_font_size_override("font_size", 11)
	head.add_theme_color_override("font_color", COLORS.muted)
	vbox.add_child(head)
	_font_title = Label.new()
	_font_title.text = "Aucune police sélectionnée"
	_font_title.add_theme_font_size_override("font_size", 18)
	_font_title.add_theme_color_override("font_color", COLORS.accent)
	_font_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_font_title)
	_font_info = Label.new()
	_font_info.add_theme_font_size_override("font_size", 12)
	_font_info.add_theme_color_override("font_color", COLORS.muted)
	_font_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_font_info.custom_minimum_size.y = 18
	vbox.add_child(_font_info)
	_font_preview = Label.new()
	_font_preview.text = ""
	_font_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_font_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_font_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_font_preview.custom_minimum_size = Vector2(520, 190)
	_font_preview.add_theme_font_size_override("font_size", FONT_PREVIEW_SIZE)
	_font_preview.add_theme_color_override("font_color", COLORS.text)
	vbox.add_child(_font_preview)


func _make_font_button(item: Dictionary) -> Button:
	var full_name := str(item.get("name", "sans nom"))
	var b := _make_button(full_name if full_name.length() <= 24 else full_name.substr(0, 23) + "…", 195)
	b.custom_minimum_size.y = 34
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.tooltip_text = "%s\n%s — %.1f Ko — source : %s" % [
		full_name, str(item.get("format", "ttf")).to_upper(),
		float(item.get("bytes", 0)) / 1024.0, str(item.get("source", "?"))
	]
	var font := _load_font(item)
	if font != null:
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(_select_font_item.bind(item))
	_font_buttons[str(item.get("file", ""))] = b
	return b


func _load_font(item: Dictionary) -> Font:
	var rel := str(item.get("file", ""))
	if rel.is_empty():
		return null
	var key := "%s/%s" % [_game_dir(), rel]
	if _fonts.has(key):
		return _fonts[key]
	var abs_path := _asset_abs_path(rel)
	var font: Font = null
	if FileAccess.file_exists(abs_path):
		var ff := FontFile.new()
		if ff.load_dynamic_font(abs_path) == OK:
			font = ff
	if font == null:
		push_error("Police introuvable ou illisible : " + abs_path)
	_fonts[key] = font
	return font


func _select_font_item(item: Dictionary) -> void:
	_selected_font_file = str(item.get("file", ""))
	_highlight_asset_buttons(_font_buttons, _selected_font_file)
	_apply_font_preview(item)


func _apply_font_preview(item: Dictionary) -> void:
	var rel := str(item.get("file", ""))
	_font_font = _load_font(item)
	if _font_title == null or not is_instance_valid(_font_title):
		return
	_font_title.text = str(item.get("name", "sans nom"))
	if _font_font == null:
		_font_info.text = "Police illisible : %s" % rel
		_font_preview.text = ""
		_font_preview.remove_theme_font_override("font")
		return
	_font_info.text = "%s — %.1f Ko — source : %s — %s" % [
		str(item.get("format", "ttf")).to_upper(), float(item.get("bytes", 0)) / 1024.0,
		str(item.get("source", "?")), rel
	]
	_font_preview.add_theme_font_override("font", _font_font)
	_font_preview.text = FONT_PREVIEW_TEXT


func _clear_font_selection(message: String = "") -> void:
	_font_font = null
	if _font_title == null or not is_instance_valid(_font_title):
		return
	_font_title.text = "Aucune police"
	_font_info.text = message
	_font_preview.text = ""
	_font_preview.remove_theme_font_override("font")


func _load_audio_stream(item: Dictionary) -> AudioStream:
	var rel := str(item.get("file", ""))
	if rel.is_empty():
		return null
	var abs_path := _asset_abs_path(rel)
	if not FileAccess.file_exists(abs_path):
		push_error("Audio introuvable : " + abs_path)
		return null
	var fmt := str(item.get("format", "")).to_lower()
	if fmt.is_empty():
		fmt = rel.get_extension().to_lower()
	if fmt == "mp3":
		return AudioStreamMP3.load_from_file(abs_path)
	return AudioStreamOggVorbis.load_from_file(abs_path)


func _select_audio_item(item: Dictionary, play: bool) -> void:
	_selected_audio_file = str(item.get("file", ""))
	_highlight_asset_buttons(_audio_buttons, _selected_audio_file)
	_load_audio_item(item, play)


func _on_audio_button(item: Dictionary) -> void:
	_select_audio_item(item, true)


func _show_audio_item_info(item: Dictionary) -> void:
	if _audio_title != null and is_instance_valid(_audio_title):
		_audio_title.text = str(item.get("name", "sans nom"))
	if _audio_info != null and is_instance_valid(_audio_info):
		if _audio_stream == null:
			_audio_info.text = "Lecture impossible : %s" % str(item.get("file", ""))
		else:
			_audio_info.text = "%s — %s — %s — %d Hz · %d bits — %.1f Ko — source : %s\n%s" % [
				str(item.get("format", "?")).to_upper(), _fmt_time(float(item.get("duration", 0.0))), _audio_channel_label(int(item.get("channels", 0))),
				int(item.get("frequency", 0)), int(item.get("bits", 0)), float(item.get("bytes", 0)) / 1024.0,
				str(item.get("source", "?")), str(item.get("file", ""))
			]


func _load_audio_item(item: Dictionary, play: bool) -> void:
	_stop_audio()
	_audio_stream = _load_audio_stream(item)
	if _audio_player != null and is_instance_valid(_audio_player):
		_audio_player.stream = _audio_stream
	_show_audio_item_info(item)
	if play and _audio_stream != null and _audio_player != null and is_instance_valid(_audio_player):
		_audio_player.play()
	_update_audio_controls()


func _clear_audio(message: String = "") -> void:
	_selected_audio_file = ""
	_stop_audio()
	_audio_stream = null
	if _audio_player != null and is_instance_valid(_audio_player):
		_audio_player.stream = null
	if _audio_title != null and is_instance_valid(_audio_title):
		_audio_title.text = "Aucun clip audio"
	if _audio_info != null and is_instance_valid(_audio_info):
		_audio_info.text = message
	_update_audio_controls()


func _stop_audio() -> void:
	if _audio_player != null and is_instance_valid(_audio_player):
		_audio_player.stop()
		_audio_player.stream_paused = false


func _on_audio_play_pressed() -> void:
	if _audio_stream == null or _audio_player == null or not is_instance_valid(_audio_player):
		return
	if _audio_player.playing:
		_audio_player.stream_paused = true
	elif _audio_player.stream_paused:
		_audio_player.stream_paused = false
	else:
		_audio_player.play()
	_update_audio_controls()


func _on_audio_stop_pressed() -> void:
	_stop_audio()
	_update_audio_controls()


func _update_audio_controls() -> void:
	if _audio_play_button == null or not is_instance_valid(_audio_play_button):
		return
	var has_stream := _audio_stream != null and _audio_player != null
	_audio_play_button.disabled = not has_stream
	_audio_stop_button.disabled = not has_stream
	if has_stream and _audio_player.playing:
		_audio_play_button.text = "Pause"
	elif has_stream and _audio_player.stream_paused:
		_audio_play_button.text = "▶ Reprendre"
	else:
		_audio_play_button.text = "▶ Écouter"
	_update_audio_progress()


func _update_audio_progress() -> void:
	if _audio_progress == null or not is_instance_valid(_audio_progress):
		return
	var length := _audio_stream.get_length() if _audio_stream != null else 0.0
	var pos := 0.0
	if _audio_stream != null and _audio_player != null and (_audio_player.playing or _audio_player.stream_paused):
		pos = clampf(_audio_player.get_playback_position(), 0.0, length)
	_audio_progress.max_value = maxf(length, 0.001)
	_audio_progress.value = pos
	_audio_time_label.text = "%s / %s" % [_fmt_time(pos), _fmt_time(length)]


func _combined_aabb(node: Node) -> AABB:
	var has_box := false
	var result := AABB()
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var local := mi.get_aabb()
			var xf := mi.global_transform
			for i in 8:
				var corner := local.get_endpoint(i)
				var p := xf * corner
				if not has_box:
					result = AABB(p, Vector3.ZERO)
					has_box = true
				else:
					result = result.expand(p)
	for child in node.get_children():
		var sub := _combined_aabb(child)
		if sub.size != Vector3.ZERO:
			if not has_box:
				result = sub
				has_box = true
			else:
				result = result.merge(sub)
	return result
