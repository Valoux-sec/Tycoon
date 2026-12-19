class_name GameHUD
extends CanvasLayer
## Interface du jeu : barre supérieure, objectif, aide, tiroir d'améliorations
## à 7 onglets, panneau de pièce et notifications.

## Palette « candy » inspirée de Prison Empire Tycoon et Lumber Inc : bleu nuit profond,
## accents cyan/orange vifs, bordures claires et coins très arrondis.
const C_BG := Color(0.055, 0.085, 0.155, 0.96)
const C_PANEL := Color(0.075, 0.115, 0.195, 0.96)
const C_PANEL_2 := Color(0.10, 0.155, 0.25, 0.96)
const C_PANEL_LOCKED := Color(0.07, 0.11, 0.185, 0.92)
const C_BORDER := Color(0.22, 0.34, 0.52, 0.98)
const C_CYAN := Color(0.25, 0.75, 0.99)
const C_CYAN_SOFT := Color(0.56, 0.87, 1.0)
const C_GOLD := Color(1.0, 0.80, 0.30)
const C_MINT := Color(0.42, 0.92, 0.64)
const C_TEXT := Color(0.96, 0.98, 1.0)
const C_MUTED := Color(0.67, 0.75, 0.84)
const C_WARN := Color(1.0, 0.66, 0.42)
const C_DANGER := Color(1.0, 0.44, 0.42)
const C_BLUE := Color(0.16, 0.52, 0.92)
const C_ORANGE := Color(0.98, 0.58, 0.16)
const C_WHITE := Color(1.0, 1.0, 1.0)
const C_WHITE_WARM := Color(1.0, 0.98, 0.93)
const C_BORDER_BLUE := Color(0.86, 0.94, 1.0)
const C_GHOST := Color(0.085, 0.145, 0.21)
const C_NAVY_BTN := Color(0.09, 0.14, 0.24)
const C_BTN_BORDER := Color(0.20, 0.30, 0.46)
const MENU_REFRESH_INTERVAL := 0.25

const TABS := [
	["shop", "BOUTIQUE"],
	["workbenches", "ÉTABLIS"],
	["employees", "EMPLOYÉS"],
	["training", "FORMATION"],
	["tools", "OUTILS"],
	["contracts", "CONTRATS"],
	["system", "SYSTÈME"],
]

## Pictogrammes vectoriels inspirés des HUD riches des références (pièce, étoile, clients, niveau).
class HudGlyph extends Control:
	var kind: String = "coin"
	var color: Color = Color.WHITE

	func _init(p_kind: String, p_color: Color, glyph_size: float = 16.0) -> void:
		kind = p_kind
		color = p_color
		custom_minimum_size = Vector2(glyph_size, glyph_size)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		match kind:
			"coin":
				draw_circle(c, r, color.darkened(0.38))
				draw_circle(c, r * 0.84, color)
				draw_arc(c, r * 0.68, 0.0, TAU, 24, color.lightened(0.38), 1.4, true)
				var font := ThemeDB.fallback_font
				var fs := maxi(8, int(r * 1.25))
				var ts := font.get_string_size("€", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				draw_string(font, Vector2(c.x - ts.x * 0.5, c.y + ts.y * 0.32), "€", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.35, 0.22, 0.04))
			"star":
				var pts := PackedVector2Array()
				for i in 10:
					var rad := r * (1.0 if i % 2 == 0 else 0.46)
					var ang := -PI * 0.5 + float(i) * PI / 5.0
					pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
				draw_colored_polygon(pts, color.darkened(0.25))
				var inner := PackedVector2Array()
				for i in 10:
					var rad := r * (0.84 if i % 2 == 0 else 0.38)
					var ang := -PI * 0.5 + float(i) * PI / 5.0
					inner.append(c + Vector2(cos(ang), sin(ang)) * rad)
				draw_colored_polygon(inner, color)
				var hl := PackedVector2Array()
				for i in 10:
					var rad := r * (0.62 if i % 2 == 0 else 0.27)
					var ang := -PI * 0.5 + float(i) * PI / 5.0
					hl.append(c + Vector2(-r * 0.14, -r * 0.16) + Vector2(cos(ang), sin(ang)) * rad)
				draw_colored_polygon(hl, Color(1, 1, 1, 0.22))
			"people":
				var back := Color(color.r, color.g, color.b, 0.5)
				draw_circle(Vector2(c.x + r * 0.34, c.y - r * 0.26), r * 0.32, back)
				draw_circle(Vector2(c.x + r * 0.36, c.y + r * 0.50), r * 0.50, back)
				draw_rect(Rect2(c.x + r * 0.06, c.y + r * 0.48, r * 0.62, r * 0.50), back)
				draw_circle(Vector2(c.x - r * 0.20, c.y - r * 0.36), r * 0.38, color.darkened(0.22))
				draw_circle(Vector2(c.x - r * 0.20, c.y - r * 0.36), r * 0.31, color)
				draw_circle(Vector2(c.x - r * 0.20, c.y + r * 0.44), r * 0.58, color.darkened(0.22))
				draw_circle(Vector2(c.x - r * 0.20, c.y + r * 0.42), r * 0.49, color)
			"level":
				for i in 2:
					var y := c.y - r * 0.42 + float(i) * r * 0.62
					var pts := PackedVector2Array([Vector2(c.x - r * 0.62, y + r * 0.30), Vector2(c.x, y - r * 0.22), Vector2(c.x + r * 0.62, y + r * 0.30)])
					draw_polyline(pts, color.darkened(0.25), maxf(3.6, r * 0.44), true)
					draw_polyline(pts, color, maxf(2.0, r * 0.26), true)
			_:
				draw_circle(c, r, color)

var game: TycoonGame
var world: ShopWorld

var root: Control
var left_col: VBoxContainer
var top_bar: PanelContainer
var money_label: Label
var rep_label: Label
var level_label: Label
var xp_bar: ProgressBar
var clients_label: Label
var speed_buttons: Dictionary = {}
var menu_button: Button
var objective_card: PanelContainer
var obj_progress: ProgressBar
var obj_title_value: Label
var obj_timer: Label
var obj_sat: Label
var obj_quality: Label
var obj_rating: Label
var obj_repairs: Label
var obj_event: Label
var obj_review: Label
var menu_panel: PanelContainer
var menu_money_label: Label
var tab_buttons: Dictionary = {}
var menu_scroll: ScrollContainer
var rows_box: VBoxContainer
var confirm_panel: PanelContainer
var confirm_title: Label
var confirm_price: Label
var confirm_ok: Button
var room_panel: PanelContainer
var room_title: Label
var room_subtitle: Label
var room_scroll: ScrollContainer
var room_body: VBoxContainer
var toast_box: VBoxContainer

var menu_open: bool = false
var active_tab: String = "shop"
var confirm_key: String = ""
var _armed_action: Callable = Callable()
var _armed_no_autosave: bool = false
var _armed_danger: bool = false
var _armed_label: String = ""
var _armed_price: String = ""
var current_room_id: String = ""
var _ui_dirty: bool = false
var _ui_flush_queued: bool = false
var _menu_dirty: bool = false
var _menu_refresh_cooldown: float = 0.0
var _objective_accum: float = 0.0

# ───────────────────────────── Mise en place ─────────────────────────────

func setup(p_game: TycoonGame, p_world: ShopWorld) -> void:
	game = p_game
	world = p_world
	layer = 5
	root = Control.new()
	root.name = "HudRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_left_column()
	_build_room_panel()
	_build_menu()
	_build_toasts()
	game.toast_requested.connect(_on_toast)
	game.state_changed.connect(_on_state_changed)
	game.room_updated.connect(_on_room_updated)
	game.game_reset.connect(_on_game_reset)
	_refresh_all()

# ───────────────────────────── Styles ─────────────────────────────

func _sb(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 12, pad: float = 12.0, shadow: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 4)
	return sb

func _btn_sb(bg: Color, border: Color, has_border: bool, pad_x: float, pad_y: float, radius: int = 11) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	if has_border:
		sb.border_color = border
		sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _style_button(btn: Button, bg: Color, fg: Color, border: Color = Color(0, 0, 0, 0), font_size: int = 13, pad_x: float = 12.0, pad_y: float = 6.0) -> void:
	var has_border := border.a > 0.001
	btn.add_theme_stylebox_override("normal", _btn_sb(bg, border, has_border, pad_x, pad_y))
	btn.add_theme_stylebox_override("hover", _btn_sb(bg.lightened(0.14), border, has_border, pad_x, pad_y))
	btn.add_theme_stylebox_override("pressed", _btn_sb(bg.darkened(0.16), border, has_border, pad_x, pad_y))
	btn.add_theme_stylebox_override("focus", _btn_sb(bg.lightened(0.06), C_CYAN_SOFT, true, pad_x, pad_y))
	btn.add_theme_stylebox_override("disabled", _btn_sb(Color(0.13, 0.18, 0.27, 0.95), Color(0.22, 0.30, 0.42), true, pad_x, pad_y))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg.lightened(0.18))
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_hover_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.44, 0.52, 0.61))
	btn.add_theme_font_size_override("font_size", font_size)

func _mk_label(text: String, size: int, color: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _mk_bar(color: Color, height: float = 8.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _sb(Color(0.10, 0.15, 0.24, 1.0), Color(0, 0, 0, 0), 0, 4, 0.0, false))
	bar.add_theme_stylebox_override("fill", _sb(color, Color(0, 0, 0, 0), 0, 4, 0.0, false))
	bar.custom_minimum_size = Vector2(0, height)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar

func _hsep() -> ColorRect:
	var sep := ColorRect.new()
	sep.color = C_BORDER
	sep.custom_minimum_size = Vector2(0, 1)
	sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep

func _place(ctrl: Control, preset: int, l: float, t: float, r: float, b: float) -> void:
	ctrl.set_anchors_preset(preset)
	ctrl.offset_left = l
	ctrl.offset_top = t
	ctrl.offset_right = r
	ctrl.offset_bottom = b

func _clear_children(node: Node) -> void:
	if node == null:
		return
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()

# ───────────────────────────── Barre supérieure ─────────────────────────────

func _build_top_bar() -> void:
	top_bar = PanelContainer.new()
	top_bar.name = "TopBar"
	top_bar.add_theme_stylebox_override("panel", _sb(C_BG, C_BORDER, 2, 18, 0.0, true))
	top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(top_bar)
	_place(top_bar, Control.PRESET_TOP_WIDE, 14, 10, -14, 74)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(margin)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hb)
	# Marque
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(brand)
	brand.add_child(_mk_label("ELECTRO FIX", 20, C_CYAN_SOFT))
	brand.add_child(_mk_label("ATELIER DE RÉPARATION", 9, C_MUTED))
	hb.add_child(_vsep_bar(42))
	# Argent
	money_label = _stat_block(hb, "ARGENT", C_GOLD, 104.0, "coin")
	# Réputation
	rep_label = _stat_block(hb, "RÉPUTATION", C_MINT, 52.0, "star")
	# Niveau + XP
	var lvl_vb := VBoxContainer.new()
	lvl_vb.add_theme_constant_override("separation", 0)
	lvl_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lvl_vb)
	lvl_vb.add_child(_mk_label("NIVEAU", 9, C_MUTED))
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 6)
	lvl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_vb.add_child(lvl_row)
	lvl_row.add_child(HudGlyph.new("level", C_GOLD, 14.0))
	level_label = _mk_label("1", 17, C_CYAN_SOFT)
	level_label.custom_minimum_size.x = 28.0
	level_label.tooltip_text = "Niveau du joueur"
	lvl_row.add_child(level_label)
	xp_bar = _mk_bar(C_CYAN, 7.0)
	xp_bar.custom_minimum_size = Vector2(88.0, 7.0)
	xp_bar.max_value = 100.0
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_row.add_child(xp_bar)
	# Clients
	clients_label = _stat_block(hb, "CLIENTS", C_CYAN_SOFT, 40.0, "people")
	# Ressort
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sp)
	# Vitesse
	var speed_hb := HBoxContainer.new()
	speed_hb.add_theme_constant_override("separation", 4)
	speed_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speed_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(speed_hb)
	for m in [1, 2, 4]:
		var b := Button.new()
		b.text = "×%d" % m
		b.custom_minimum_size = Vector2(38, 32)
		b.tooltip_text = "Vitesse du jeu ×%d" % m
		b.pressed.connect(_set_speed.bind(float(m)))
		_style_button(b, C_NAVY_BTN, C_MUTED, C_BTN_BORDER, 12, 6, 4)
		speed_hb.add_child(b)
		speed_buttons[m] = b
	# Bouton améliorations
	menu_button = Button.new()
	menu_button.text = "AMÉLIORATIONS"
	menu_button.custom_minimum_size = Vector2(146, 36)
	menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_button.pressed.connect(_on_menu_button_pressed)
	hb.add_child(menu_button)
	_style_menu_button()

func _vsep_bar(height: float) -> ColorRect:
	var sep := ColorRect.new()
	sep.color = C_BORDER
	sep.custom_minimum_size = Vector2(1, height)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep

func _stat_block(hb: HBoxContainer, caption: String, color: Color, min_width: float = 0.0, glyph: String = "") -> Label:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if min_width > 0.0:
		vb.custom_minimum_size.x = min_width
	hb.add_child(vb)
	vb.add_child(_mk_label(caption, 9, C_MUTED))
	var val_row := HBoxContainer.new()
	val_row.add_theme_constant_override("separation", 5)
	val_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(val_row)
	if glyph != "":
		val_row.add_child(HudGlyph.new(glyph, color, 15.0))
	var val := _mk_label("—", 17, color)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val_row.add_child(val)
	return val

# ───────────────────────────── Colonne gauche ─────────────────────────────

func _build_left_column() -> void:
	left_col = VBoxContainer.new()
	left_col.name = "LeftColumn"
	left_col.add_theme_constant_override("separation", 10)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_col)
	_place(left_col, Control.PRESET_TOP_LEFT, 14, 84, 344, 84)
	# Carte objectif
	objective_card = PanelContainer.new()
	objective_card.add_theme_stylebox_override("panel", _sb(C_PANEL, C_BORDER, 2, 16, 12.0, true))
	objective_card.mouse_filter = Control.MOUSE_FILTER_STOP
	left_col.add_child(objective_card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	objective_card.add_child(vb)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	var ttl := _mk_label("OBJECTIF DU MOMENT", 11, C_GOLD)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ttl)
	obj_timer = _mk_label("05:00", 12, C_MUTED)
	head.add_child(obj_timer)
	obj_title_value = _mk_label("Réparer des appareils — 0 / 5", 15, C_TEXT, true)
	vb.add_child(obj_title_value)
	obj_progress = _mk_bar(C_CYAN, 8.0)
	obj_progress.max_value = 5.0
	vb.add_child(obj_progress)
	vb.add_child(_hsep())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(grid)
	obj_sat = _add_stat_line(grid, "Satisfaction")
	obj_quality = _add_stat_line(grid, "Qualité")
	obj_rating = _add_stat_line(grid, "Note moyenne")
	obj_repairs = _add_stat_line(grid, "Réparations")
	obj_event = _mk_label("", 12, C_GOLD, true)
	obj_event.visible = false
	vb.add_child(obj_event)
	obj_review = _mk_label("", 12, C_MUTED, true)
	obj_review.visible = false
	vb.add_child(obj_review)
	# Carte aide / contrôles
	var help := PanelContainer.new()
	help.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.10, 0.17, 0.93), C_BORDER, 2, 16, 12.0, true))
	help.mouse_filter = Control.MOUSE_FILTER_STOP
	left_col.add_child(help)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 8)
	help.add_child(hvb)
	var help_lbl := _mk_label("CLIC GAUCHE   Inspecter une pièce\nCLIC DROIT / ZQSD   Déplacer la caméra\nMOLETTE   Zoomer   •   ÉCHAP   Fermer", 11, C_MUTED)
	help_lbl.add_theme_constant_override("line_spacing", 3)
	hvb.add_child(help_lbl)
	var home_btn := Button.new()
	home_btn.text = "VUE ATELIER"
	home_btn.custom_minimum_size = Vector2(0, 32)
	home_btn.tooltip_text = "Recentrer la caméra sur l'atelier"
	home_btn.pressed.connect(_on_home_pressed)
	_style_button(home_btn, C_BLUE, C_WHITE, C_BORDER_BLUE, 12, 10, 8)
	hvb.add_child(home_btn)

func _add_stat_line(grid: GridContainer, caption: String) -> Label:
	var cap := _mk_label(caption, 12, C_MUTED)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(cap)
	var val := _mk_label("—", 12, C_TEXT)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.custom_minimum_size.x = 68.0
	grid.add_child(val)
	return val

# ───────────────────────────── Panneau de pièce ─────────────────────────────

func _build_room_panel() -> void:
	room_panel = PanelContainer.new()
	room_panel.name = "RoomPanel"
	room_panel.add_theme_stylebox_override("panel", _sb(C_PANEL, C_BORDER, 2, 16, 14.0, true))
	room_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(room_panel)
	_place(room_panel, Control.PRESET_RIGHT_WIDE, -394, 84, -14, -14)
	room_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	room_panel.add_child(vb)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vb.add_child(header)
	room_title = _mk_label("Pièce", 19, C_TEXT)
	room_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_title.clip_text = true
	header.add_child(room_title)
	var close_b := Button.new()
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(30, 30)
	close_b.tooltip_text = "Fermer le panneau (Échap)"
	_style_button(close_b, C_GHOST, C_MUTED, C_BORDER, 13, 8, 2)
	close_b.pressed.connect(_close_room_panel)
	header.add_child(close_b)
	room_subtitle = _mk_label("", 12, C_CYAN_SOFT, true)
	vb.add_child(room_subtitle)
	vb.add_child(_hsep())
	room_scroll = ScrollContainer.new()
	room_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(room_scroll)
	room_body = VBoxContainer.new()
	room_body.add_theme_constant_override("separation", 8)
	room_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_scroll.add_child(room_body)

# ───────────────────────────── Menu améliorations ─────────────────────────────

func _build_menu() -> void:
	menu_panel = PanelContainer.new()
	menu_panel.name = "MenuPanel"
	menu_panel.add_theme_stylebox_override("panel", _sb(C_PANEL, C_BORDER, 2, 16, 14.0, true))
	menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(menu_panel)
	_place(menu_panel, Control.PRESET_RIGHT_WIDE, -554, 84, -14, -14)
	menu_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	menu_panel.add_child(vb)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vb.add_child(header)
	var title := _mk_label("AMÉLIORATIONS", 19, C_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	menu_money_label = _mk_label("0 €", 15, C_GOLD)
	menu_money_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(menu_money_label)
	var close_b := Button.new()
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(30, 30)
	close_b.tooltip_text = "Fermer le menu (Échap)"
	_style_button(close_b, C_GHOST, C_MUTED, C_BORDER, 13, 8, 2)
	close_b.pressed.connect(_close_menu)
	header.add_child(close_b)
	var tabs_col := VBoxContainer.new()
	tabs_col.add_theme_constant_override("separation", 4)
	vb.add_child(tabs_col)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 4)
	tabs_col.add_child(row1)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 4)
	tabs_col.add_child(row2)
	for i in TABS.size():
		var tab_def: Array = TABS[i]
		var btn := Button.new()
		btn.text = str(tab_def[1])
		btn.custom_minimum_size = Vector2(0, 32)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_switch_tab.bind(str(tab_def[0])))
		(row1 if i < 4 else row2).add_child(btn)
		tab_buttons[str(tab_def[0])] = btn
	_refresh_tab_styles()
	vb.add_child(_hsep())
	menu_scroll = ScrollContainer.new()
	menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(menu_scroll)
	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 8)
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(rows_box)
	# Barre de confirmation en deux temps (comme le panneau de confirmation Unity)
	confirm_panel = PanelContainer.new()
	confirm_panel.name = "ConfirmPanel"
	confirm_panel.add_theme_stylebox_override("panel", _sb(Color(0.085, 0.075, 0.050, 0.96), C_GOLD.darkened(0.25), 1, 10, 8.0, false))
	confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_panel.visible = false
	vb.add_child(confirm_panel)
	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 8)
	confirm_panel.add_child(chb)
	var ctv := VBoxContainer.new()
	ctv.add_theme_constant_override("separation", 1)
	ctv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ctv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chb.add_child(ctv)
	confirm_title = _mk_label("Confirmer", 12, C_TEXT)
	confirm_title.clip_text = true
	confirm_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ctv.add_child(confirm_title)
	confirm_price = _mk_label("", 11, C_GOLD)
	ctv.add_child(confirm_price)
	var cancel_btn := Button.new()
	cancel_btn.text = "ANNULER"
	cancel_btn.custom_minimum_size = Vector2(86, 34)
	cancel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_btn.tooltip_text = "Annuler l'action sélectionnée"
	cancel_btn.pressed.connect(_cancel_armed)
	_style_button(cancel_btn, Color(0.09, 0.145, 0.21), C_MUTED, C_BORDER, 11, 8, 5)
	chb.add_child(cancel_btn)
	confirm_ok = Button.new()
	confirm_ok.text = "CONFIRMER"
	confirm_ok.custom_minimum_size = Vector2(106, 34)
	confirm_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	confirm_ok.tooltip_text = "Confirmer l'action sélectionnée"
	confirm_ok.pressed.connect(_confirm_armed)
	_style_button(confirm_ok, C_ORANGE, C_WHITE, C_WHITE_WARM, 11, 8, 7)
	chb.add_child(confirm_ok)

func _refresh_tab_styles() -> void:
	for tab in tab_buttons.keys():
		var b: Button = tab_buttons[tab]
		var on: bool = tab == active_tab
		_style_button(b, C_BLUE if on else C_NAVY_BTN, C_WHITE if on else C_MUTED, Color(0.88, 0.95, 1.0) if on else C_BTN_BORDER, 11, 4, 6)

func _style_menu_button() -> void:
	if menu_button == null:
		return
	if menu_open:
		_style_button(menu_button, C_NAVY_BTN, C_TEXT, C_BORDER, 13, 12, 9)
	else:
		_style_button(menu_button, C_ORANGE, C_WHITE, C_WHITE_WARM, 13, 12, 9)

func _switch_tab(tab: String) -> void:
	if not ["shop", "workbenches", "employees", "training", "tools", "contracts", "system"].has(tab):
		return
	active_tab = tab
	_clear_armed()
	_refresh_tab_styles()
	_rebuild_menu_rows(false)

func _rebuild_menu_rows(keep_scroll: bool = true) -> void:
	if rows_box == null or game == null:
		return
	var sv := menu_scroll.scroll_vertical if (keep_scroll and menu_scroll != null) else 0
	_clear_children(rows_box)
	for row in game.get_menu_rows(active_tab):
		if typeof(row) == TYPE_DICTIONARY:
			_build_row(row)
	if keep_scroll and menu_scroll != null:
		menu_scroll.set_deferred("scroll_vertical", sv)
	elif menu_scroll != null:
		menu_scroll.scroll_vertical = 0
		menu_scroll.set_deferred("scroll_vertical", 0)
	_menu_dirty = false

func _build_row(row: Dictionary) -> void:
	var kind := str(row.get("type", ""))
	if kind == "section":
		var sec := _mk_label(str(row.get("title", "")), 11, C_GOLD)
		sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows_box.add_child(sec)
		return
	if kind == "info":
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.13, 0.21, 0.86), Color(0.17, 0.27, 0.40), 1, 12, 10.0, false))
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		rows_box.add_child(p)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		p.add_child(vb)
		vb.add_child(_mk_label(str(row.get("title", "")), 14, C_TEXT, true))
		vb.add_child(_mk_label(str(row.get("subtitle", "")), 12, C_MUTED, true))
		return
	if kind != "row":
		return
	var state := str(row.get("state", "action"))
	if state == "locked":
		_build_locked_row(row)
	else:
		_build_action_row(row)

func _status_color(status: String) -> Color:
	match status:
		"En cours":
			return C_GOLD
		"Validée", "Possédé", "Installée", "Terminée":
			return C_MINT
		"Niveau max":
			return C_CYAN_SOFT
		_:
			return C_MUTED

func _build_locked_row(row: Dictionary) -> void:
	var key := str(row.get("key", ""))
	var card := PanelContainer.new()
	card.name = "Row_" + key
	card.add_theme_stylebox_override("panel", _sb(C_PANEL_LOCKED, Color(0.17, 0.27, 0.40), 1, 12, 10.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	rows_box.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)
	left.add_child(_mk_label(str(row.get("title", "")), 14, C_TEXT.darkened(0.12), true))
	left.add_child(_mk_label(str(row.get("subtitle", "")), 12, C_MUTED, true))
	var price := str(row.get("price", ""))
	if price != "":
		left.add_child(_mk_label(price, 12, C_GOLD.darkened(0.08), true))
	if row.has("contract_progress") and row.has("contract_id"):
		var cid := str(row.get("contract_id", ""))
		var def := game.contract_by_id(cid)
		if not def.is_empty():
			var bar := _mk_bar(C_GOLD, 6.0)
			bar.max_value = maxf(1.0, float(def.get("required", 1)))
			bar.value = float(int(row.get("contract_progress", 0)))
			left.add_child(bar)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 72.0
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	hb.add_child(right)
	var status := _mk_label(str(row.get("status", "")), 11, _status_color(str(row.get("status", ""))))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(status)

func _build_action_row(row: Dictionary) -> void:
	var key := str(row.get("key", ""))
	var title := str(row.get("title", ""))
	var subtitle := str(row.get("subtitle", ""))
	var price := str(row.get("price", ""))
	var button_text := str(row.get("button", "OK"))
	var can_act := bool(row.get("can_act", false))
	var reason := str(row.get("reason", ""))
	var active := bool(row.get("active", false))
	var danger := bool(row.get("danger", false))
	var no_autosave := bool(row.get("no_autosave", false))
	var act: Callable = row.get("action", Callable())
	var card := PanelContainer.new()
	card.name = "Row_" + key
	var armed_row := confirm_key == key
	card.add_theme_stylebox_override("panel", _sb(C_PANEL_2, C_GOLD if armed_row else C_BORDER, 2 if armed_row else 1, 12, 10.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	rows_box.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)
	left.add_child(_mk_label(title, 14, C_TEXT, true))
	left.add_child(_mk_label(subtitle, 12, C_MUTED, true))
	if not can_act and reason != "":
		left.add_child(_mk_label(reason, 11, C_WARN, true))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 5)
	right.custom_minimum_size.x = 118.0
	hb.add_child(right)
	if price != "":
		var pl := _mk_label(price, 12, C_GOLD if can_act else C_MUTED, true)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(pl)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(118, 34)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.disabled = not can_act
	btn.tooltip_text = reason if (not can_act and reason != "") else title
	var is_armed := confirm_key == key
	if is_armed:
		btn.text = "CONFIRMER"
		if danger:
			_style_button(btn, Color(0.82, 0.22, 0.22), C_WHITE, C_WHITE_WARM, 12, 8, 8)
		else:
			_style_button(btn, C_ORANGE, C_WHITE, C_WHITE_WARM, 12, 8, 8)
	elif danger:
		btn.text = button_text
		_style_button(btn, Color(0.55, 0.16, 0.18), C_DANGER, Color(0.85, 0.32, 0.32), 12, 8, 8)
	elif active:
		btn.text = button_text
		_style_button(btn, Color(0.12, 0.56, 0.36), Color(0.95, 1.0, 0.97), Color(0.72, 0.97, 0.84), 12, 8, 8)
	else:
		btn.text = button_text
		_style_button(btn, C_BLUE, C_WHITE, C_BORDER_BLUE, 12, 8, 8)
	btn.pressed.connect(_on_row_pressed.bind(key, act, no_autosave, danger, title, price, button_text))
	right.add_child(btn)

func _clear_armed() -> void:
	confirm_key = ""
	_armed_action = Callable()
	_armed_no_autosave = false
	_armed_danger = false
	_armed_label = ""
	_armed_price = ""
	if confirm_panel != null:
		confirm_panel.visible = false

func _refresh_confirm_panel() -> void:
	if confirm_panel == null:
		return
	var armed := confirm_key != ""
	confirm_panel.visible = armed
	if not armed:
		return
	confirm_title.text = "Confirmer : %s" % _armed_label
	confirm_price.text = _armed_price
	confirm_price.visible = _armed_price != ""
	if _armed_danger:
		_style_button(confirm_ok, Color(0.82, 0.22, 0.22), C_WHITE, C_WHITE_WARM, 11, 8, 7)
	else:
		_style_button(confirm_ok, C_ORANGE, C_WHITE, C_WHITE_WARM, 11, 8, 7)

func _cancel_armed() -> void:
	if confirm_key == "":
		return
	_clear_armed()
	if menu_open:
		_rebuild_menu_rows(true)

func _on_row_pressed(key: String, act: Callable, no_autosave: bool, danger: bool, label: String = "", price: String = "", _button_text: String = "") -> void:
	if game == null:
		return
	# Confirmation en deux temps : le premier clic arme l'action, le second l'exécute
	# (ou le bouton CONFIRMER de la barre de confirmation).
	if confirm_key != key:
		confirm_key = key
		_armed_action = act
		_armed_no_autosave = no_autosave
		_armed_danger = danger
		_armed_label = label if label != "" else key
		_armed_price = price
		_refresh_confirm_panel()
		_rebuild_menu_rows(true)
		return
	_confirm_armed()

func _confirm_armed() -> void:
	if game == null or confirm_key == "":
		return
	var act := _armed_action
	var no_autosave := _armed_no_autosave
	_clear_armed()
	var ok := false
	if act.is_valid():
		var res = act.call()
		ok = bool(res)
	if game == null:
		return
	if ok and not no_autosave:
		game.save_game()
	_ui_dirty = false
	_refresh_all()

# ───────────────────────────── Toasts ─────────────────────────────

func _build_toasts() -> void:
	toast_box = VBoxContainer.new()
	toast_box.name = "Toasts"
	toast_box.add_theme_constant_override("separation", 6)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(toast_box)
	toast_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	toast_box.offset_left = 14.0
	toast_box.offset_right = 354.0
	toast_box.offset_top = -330.0
	toast_box.offset_bottom = -16.0

func _toast_color(kind: String) -> Color:
	match kind:
		"success":
			return C_MINT
		"reward":
			return C_GOLD
		"warning":
			return C_WARN
		_:
			return C_CYAN

func _on_toast(text: String, kind: String = "info") -> void:
	if toast_box == null or text == "":
		return
	var col := _toast_color(kind)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _sb(C_BG, col, 2, 12, 9.0, true))
	panel.custom_minimum_size = Vector2(330, 0)
	var lbl := _mk_label(text, 12, C_TEXT, true)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size.x = 306.0
	panel.add_child(lbl)
	toast_box.add_child(panel)
	while toast_box.get_child_count() > 4:
		var oldest := toast_box.get_child(0)
		toast_box.remove_child(oldest)
		oldest.queue_free()
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(panel, "modulate:a", 0.0, 0.3)
	tw.tween_callback(panel.queue_free)

# ───────────────────────────── Ouverture / fermeture ─────────────────────────────

func _close_menu() -> void:
	_set_menu_open(false)

func _on_menu_button_pressed() -> void:
	_set_menu_open(not menu_open)

func _set_menu_open(open: bool) -> void:
	if menu_panel == null:
		return
	menu_open = open
	menu_panel.visible = open
	if not open:
		_menu_dirty = false
	if open:
		_close_room_panel()
	_clear_armed()
	if world != null:
		world.input_locked = open
	if menu_button != null:
		menu_button.text = "FERMER" if open else "AMÉLIORATIONS"
	_style_menu_button()
	if open:
		_refresh_tab_styles()
		_rebuild_menu_rows(false)

func _close_room_panel() -> void:
	var was_open: bool = current_room_id != "" or (room_panel != null and room_panel.visible)
	if room_panel != null:
		room_panel.visible = false
	if left_col != null:
		left_col.visible = true
	current_room_id = ""
	if was_open and world != null:
		# Fin de l'inspection : on revient à la vue d'ensemble de l'atelier.
		world.set_panel_inset(0.0)
		world.reset_camera()

func _on_home_pressed() -> void:
	_close_room_panel()
	if menu_open:
		_set_menu_open(false)
	if world != null:
		world.reset_camera()

func open_room(room_id: String) -> void:
	if game == null or game.room_def(room_id).is_empty():
		return
	if menu_open:
		_set_menu_open(false)
	current_room_id = room_id
	_refresh_room_panel()
	if room_panel != null:
		room_panel.visible = true
	# Les cartes d'info de gauche masqueraient la pièce inspectée : on les efface le temps du panneau.
	if left_col != null:
		left_col.visible = false
	if world != null:
		world.set_panel_inset(190.0)
		world.focus_room(room_id)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			if menu_open:
				if confirm_key != "":
					_cancel_armed()
				else:
					_set_menu_open(false)
				get_viewport().set_input_as_handled()
			elif room_panel != null and room_panel.visible:
				_close_room_panel()
				get_viewport().set_input_as_handled()

# ───────────────────────────── Rafraîchissements ─────────────────────────────

func _process(delta: float) -> void:
	if game == null:
		return
	_objective_accum += delta
	if _objective_accum >= 0.2:
		_objective_accum = 0.0
		_refresh_objective()
	_menu_refresh_cooldown = maxf(0.0, _menu_refresh_cooldown - delta)
	if menu_open and _menu_dirty and _menu_refresh_cooldown <= 0.0:
		_menu_refresh_cooldown = MENU_REFRESH_INTERVAL
		_rebuild_menu_rows(true)

func _on_state_changed() -> void:
	_ui_dirty = true
	if not _ui_flush_queued:
		_ui_flush_queued = true
		call_deferred("_flush_ui")

func _flush_ui() -> void:
	_ui_flush_queued = false
	if _ui_dirty and game != null:
		_ui_dirty = false
		_refresh_all(false)

func _on_room_updated(room_id: String) -> void:
	if current_room_id == room_id and room_panel != null and room_panel.visible:
		_refresh_room_panel()

func _on_game_reset() -> void:
	_clear_armed()
	_ui_dirty = false
	_menu_dirty = false
	_menu_refresh_cooldown = 0.0
	_close_room_panel()
	if menu_open or (menu_panel != null and menu_panel.visible):
		_set_menu_open(false)
	if world != null:
		world.reset_camera()
	_refresh_tab_styles()
	_refresh_all()

func _refresh_all(include_menu_rows: bool = true) -> void:
	if game == null or root == null:
		return
	_refresh_top_bar()
	_refresh_objective()
	if room_panel != null and room_panel.visible:
		_refresh_room_panel()
	if menu_open:
		if include_menu_rows:
			_refresh_confirm_panel()
			_refresh_tab_styles()
			_rebuild_menu_rows(true)
		else:
			_menu_dirty = true
	else:
		_menu_dirty = false

func _refresh_top_bar() -> void:
	if game == null or money_label == null:
		return
	money_label.text = game.fmt_money(game.money)
	rep_label.text = game.fmt_rep(game.reputation)
	level_label.text = str(game.level)
	xp_bar.value = float(game.xp % 100)
	xp_bar.tooltip_text = "%d XP au total — %d / 100 vers le niveau suivant" % [game.xp, game.xp % 100]
	clients_label.text = str(game.customers.size())
	clients_label.tooltip_text = "%d client(s) dans l'atelier · %d en file d'attente" % [game.customers.size(), game.queue_occupancy()]
	for m in [1, 2, 4]:
		if not speed_buttons.has(m):
			continue
		var b: Button = speed_buttons[m]
		var on := is_equal_approx(game.time_multiplier, float(m))
		_style_button(b, C_ORANGE if on else C_NAVY_BTN, C_WHITE if on else C_MUTED, C_WHITE_WARM if on else C_BTN_BORDER, 12, 6, 4)
	if menu_money_label != null:
		menu_money_label.text = game.fmt_money(game.money)

func _fmt_time(seconds: float) -> String:
	var total := int(maxf(0.0, seconds))
	return "%02d:%02d" % [total / 60, total % 60]

func _refresh_objective() -> void:
	if game == null or obj_progress == null:
		return
	var target := maxi(1, int(game.ops.get("objective_target", 5)))
	var prog := clampi(int(game.ops.get("objective_progress", 0)), 0, target)
	obj_progress.max_value = float(target)
	obj_progress.value = float(prog)
	obj_title_value.text = "Réparer des appareils — %d / %d" % [prog, target]
	obj_timer.text = _fmt_time(game.objective_time_left())
	obj_sat.text = "%d %%" % int(round(float(game.ops.get("satisfaction", 0.0)) * 100.0))
	obj_quality.text = "%d %%" % int(round(float(game.ops.get("quality_score", 0.0)) * 100.0))
	if int(game.ops.get("reviews_received", 0)) > 0:
		obj_rating.text = "%.2f / 5" % float(game.ops.get("average_rating", 0.0))
	else:
		obj_rating.text = "—"
	obj_repairs.text = str(game.repairs_completed)
	var ev := game.market_event_label()
	obj_event.visible = ev != ""
	if ev != "":
		obj_event.text = "Événement marché : %s — demande ×%.2f" % [ev, game.demand_multiplier()]
	var last_r := str(game.ops.get("last_review_rating", ""))
	var last_t := str(game.ops.get("last_review_text", ""))
	if last_r != "" and last_t != "":
		obj_review.visible = true
		obj_review.text = "Dernier avis : %s — « %s »" % [last_r, last_t]
	else:
		obj_review.visible = false

func _set_speed(mult: float) -> void:
	if game == null:
		return
	game.time_multiplier = mult
	_refresh_top_bar()

# ───────────────────────────── Panneau de pièce : contenu ─────────────────────────────

func _refresh_room_panel() -> void:
	if game == null or room_body == null:
		return
	var room := game.room_def(current_room_id)
	if room.is_empty():
		_close_room_panel()
		return
	var rid := current_room_id
	var unlocked: bool = game.unlocked_rooms.has(rid)
	room_title.text = str(room.get("name", "Pièce"))
	room_subtitle.text = "%s  ·  %s" % [str(room.get("theme", "")), "Déverrouillée" if unlocked else "Verrouillée"]
	room_subtitle.add_theme_color_override("font_color", C_MINT if unlocked else C_MUTED)
	_clear_children(room_body)
	room_body.add_child(_mk_label(str(room.get("description", "")), 13, C_MUTED, true))
	room_body.add_child(_hsep())
	if not unlocked:
		_build_locked_room_content(room)
	else:
		_build_unlocked_room_content(room)
	if room_scroll != null:
		room_scroll.set_deferred("scroll_vertical", 0)

func _build_locked_room_content(room: Dictionary) -> void:
	var rid := current_room_id
	var issues := game.room_unlock_issues(rid)
	var cond_card := PanelContainer.new()
	cond_card.add_theme_stylebox_override("panel", _sb(Color(0.075, 0.062, 0.055, 0.88), Color(0.34, 0.25, 0.14), 1, 10, 10.0, false))
	room_body.add_child(cond_card)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 4)
	cond_card.add_child(cvb)
	cvb.add_child(_mk_label("CONDITIONS DE DÉBLOCAGE", 11, C_GOLD))
	if issues.is_empty():
		cvb.add_child(_mk_label("Toutes les conditions sont remplies.", 12, C_MINT, true))
	else:
		for issue in issues:
			cvb.add_child(_mk_label("• " + str(issue), 12, C_TEXT.darkened(0.06), true))
	var req_box := VBoxContainer.new()
	req_box.add_theme_constant_override("separation", 2)
	room_body.add_child(req_box)
	req_box.add_child(_mk_label("Coût : %s   ·   Réputation requise : %d" % [game.fmt_money(float(room.get("cost", 0.0))), int(room.get("rep", 0.0))], 13, C_GOLD, true))
	if int(room.get("shop_level", 0)) > 0:
		req_box.add_child(_mk_label("Boutique requise : %s" % game.c.shop_levels[int(room.shop_level)].name, 12, C_MUTED, true))
	var req_room := str(room.get("required_room", ""))
	if req_room != "":
		req_box.add_child(_mk_label("Pièce préalable : %s (niveau %d)" % [game.room_name(req_room), int(room.get("required_level", 0))], 12, C_MUTED, true))
	for tid in room.get("required_trainings", []):
		req_box.add_child(_mk_label("Formation requise : %s" % game._name_for_id(str(tid)), 12, C_MUTED, true))
	var can_unlock := game.can_unlock_room(rid)
	var btn := Button.new()
	btn.text = ("DÉBLOQUER — %s" % game.fmt_money(float(room.get("cost", 0.0)))) if float(room.get("cost", 0.0)) > 0.0 else "DÉBLOQUER LA PIÈCE"
	btn.custom_minimum_size = Vector2(0, 40)
	btn.disabled = not can_unlock
	btn.tooltip_text = str(issues[0]) if not issues.is_empty() else "Débloquer cette pièce"
	_style_button(btn, C_ORANGE, C_WHITE, C_WHITE_WARM, 13, 10, 9)
	btn.pressed.connect(_on_unlock_pressed.bind(rid))
	room_body.add_child(btn)

func _build_unlocked_room_content(room: Dictionary) -> void:
	var rid := current_room_id
	var defs := game.room_build_items(rid)
	var owned: Dictionary = game.room_items.get(rid, {})
	var next_item := game.next_room_item(rid)
	room_body.add_child(_mk_label("AMÉNAGEMENT — %d / %d installations" % [game.get_room_progress(rid), game.get_room_max_progress(rid)], 11, C_GOLD))
	if defs.is_empty():
		room_body.add_child(_mk_label("Cette pièce ne propose pas d'aménagement.", 12, C_MUTED, true))
	else:
		var list_card := PanelContainer.new()
		list_card.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.13, 0.21, 0.86), Color(0.17, 0.27, 0.40), 1, 12, 10.0, false))
		room_body.add_child(list_card)
		var lvb := VBoxContainer.new()
		lvb.add_theme_constant_override("separation", 4)
		list_card.add_child(lvb)
		for item in defs:
			var has_it: bool = owned.has(item.id)
			var is_next: bool = not next_item.is_empty() and str(item.id) == str(next_item.id)
			var marker := "[OK]" if has_it else (">" if is_next else "•")
			var col := C_MINT if has_it else (C_TEXT if is_next else C_MUTED)
			lvb.add_child(_mk_label("%s  %s — %s" % [marker, str(item.get("name", "")), str(item.get("effect", ""))], 12, col, true))
	if next_item.is_empty():
		room_body.add_child(_mk_label("Pièce entièrement aménagée.", 13, C_MINT, true))
		return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(C_PANEL_2, C_BORDER, 2, 12, 10.0, false))
	room_body.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	vb.add_child(_mk_label("PROCHAINE INSTALLATION", 11, C_GOLD))
	vb.add_child(_mk_label(str(next_item.get("name", "")), 15, C_TEXT, true))
	vb.add_child(_mk_label(str(next_item.get("desc", "")), 12, C_MUTED, true))
	vb.add_child(_mk_label("Gain : " + str(next_item.get("effect", "")), 12, C_MINT, true))
	var cost := float(next_item.get("cost", 0.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	var price := _mk_label(game.fmt_money(cost), 15, C_GOLD)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(price)
	var btn := Button.new()
	btn.text = "ACHETER"
	btn.custom_minimum_size = Vector2(112, 36)
	btn.disabled = game.money < cost
	btn.tooltip_text = "Fonds insuffisants." if game.money < cost else "Installer cet équipement"
	_style_button(btn, C_BLUE, C_WHITE, C_BORDER_BLUE, 12, 10, 8)
	btn.pressed.connect(_on_buy_item_pressed.bind(rid))
	hb.add_child(btn)

func _on_unlock_pressed(room_id: String) -> void:
	if game == null:
		return
	if game.unlock_room(room_id):
		game.save_game()
		_refresh_all()

func _on_buy_item_pressed(room_id: String) -> void:
	if game == null:
		return
	if game.purchase_room_item(room_id):
		game.save_game()
		_refresh_all()
