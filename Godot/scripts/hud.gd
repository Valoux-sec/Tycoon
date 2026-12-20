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
const C_BLUE := Color(0.10, 0.42, 0.80)
const C_ORANGE := Color(0.98, 0.58, 0.16)
const C_ON_ACCENT := Color(0.06, 0.045, 0.02)
const C_ROW_ACTIVE := Color(0.08, 0.45, 0.28)
const C_WHITE := Color(1.0, 1.0, 1.0)
const C_WHITE_WARM := Color(1.0, 0.98, 0.93)
const C_BORDER_BLUE := Color(0.86, 0.94, 1.0)
const C_GHOST := Color(0.085, 0.145, 0.21)
const C_NAVY_BTN := Color(0.09, 0.14, 0.24)
const C_BTN_BORDER := Color(0.20, 0.30, 0.46)
const MENU_REFRESH_INTERVAL := 0.25
const APK := preload("res://scripts/apk_asset_library.gd")

const TABS := [
	["shop", "BOUTIQUE"],
	["workbenches", "ÉTABLIS"],
	["employees", "EMPLOYÉS"],
	["training", "FORMATION"],
	["tools", "OUTILS"],
	["contracts", "CONTRATS"],
	["system", "SYSTÈME"],
]

const TAB_ICONS := {
	"shop": ["star", C_GOLD],
	"workbenches": ["bolt", C_CYAN],
	"employees": ["people", C_CYAN_SOFT],
	"training": ["level", C_GOLD],
	"tools": ["gear", C_CYAN],
	"contracts": ["coin", C_GOLD],
	"system": ["gear", C_MUTED],
}

## Pictogrammes du HUD : sprites extraits de Prison Empire Tycoon (pièce, étoile, clients,
## niveau, éclair, engrenage, cadeau, coche), avec repli vectoriel si l'asset manque.
class HudGlyph extends Control:
	const APK := preload("res://scripts/apk_asset_library.gd")
	var kind: String = "coin"
	var color: Color = Color.WHITE

	func _init(p_kind: String, p_color: Color, glyph_size: float = 16.0) -> void:
		kind = p_kind
		color = p_color
		custom_minimum_size = Vector2(glyph_size, glyph_size)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var apk_tex := APK.icon_texture(kind)
		if apk_tex != null:
			var side := minf(size.x, size.y)
			if side > 0.5:
				var tex_size := apk_tex.get_size()
				var draw_size := tex_size * (side / maxf(tex_size.x, tex_size.y))
				var rect := Rect2((size - draw_size) * 0.5, draw_size)
				var modulate_col := color if APK.icon_uses_tint(kind) else Color.WHITE
				draw_texture_rect(apk_tex, rect, false, modulate_col)
				return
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
			"bolt":
				var shape := [Vector2(0.16, -0.95), Vector2(-0.58, 0.06), Vector2(-0.08, 0.06), Vector2(-0.22, 0.95), Vector2(0.58, -0.16), Vector2(0.08, -0.16)]
				var outer := PackedVector2Array()
				for p in shape:
					outer.append(c + (p as Vector2) * r * 1.05)
				draw_colored_polygon(outer, color.darkened(0.38))
				var inner := PackedVector2Array()
				for p in shape:
					inner.append(c + (p as Vector2) * r * 0.86)
				draw_colored_polygon(inner, color)
			"gift":
				draw_rect(Rect2(c.x - r * 0.76, c.y - r * 0.24, r * 1.52, r * 1.12), color.darkened(0.38))
				draw_rect(Rect2(c.x - r * 0.68, c.y - r * 0.16, r * 1.36, r * 0.96), color)
				draw_rect(Rect2(c.x - r * 0.88, c.y - r * 0.54, r * 1.76, r * 0.42), color.darkened(0.38))
				draw_rect(Rect2(c.x - r * 0.82, c.y - r * 0.48, r * 1.64, r * 0.32), color.lightened(0.10))
				draw_rect(Rect2(c.x - r * 0.10, c.y - r * 0.5, r * 0.20, r * 1.32), Color(1, 1, 1, 0.72))
				draw_circle(Vector2(c.x - r * 0.26, c.y - r * 0.70), r * 0.24, color.lightened(0.25))
				draw_circle(Vector2(c.x + r * 0.26, c.y - r * 0.70), r * 0.24, color.lightened(0.25))
				draw_circle(Vector2(c.x - r * 0.26, c.y - r * 0.70), r * 0.10, Color(0, 0, 0, 0.25))
				draw_circle(Vector2(c.x + r * 0.26, c.y - r * 0.70), r * 0.10, Color(0, 0, 0, 0.25))
			"gear":
				for i in 8:
					var ang := TAU * float(i) / 8.0
					draw_circle(c + Vector2(cos(ang), sin(ang)) * r * 0.72, r * 0.24, color.darkened(0.25))
				draw_circle(c, r * 0.78, color.darkened(0.25))
				draw_circle(c, r * 0.64, color)
				draw_circle(c, r * 0.30, Color(0.055, 0.085, 0.155, 1.0))
			"check":
				var pts := PackedVector2Array([c + Vector2(-r * 0.62, r * 0.02), c + Vector2(-r * 0.18, r * 0.46), c + Vector2(r * 0.68, -r * 0.48)])
				draw_polyline(pts, color.darkened(0.3), maxf(4.0, r * 0.5), true)
				draw_polyline(pts, color, maxf(2.2, r * 0.3), true)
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
var boost_button: Button
var daily_button: Button
var daily_badge: PanelContainer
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
var obj_reward: Label
var daily_popup: Control
var daily_tiles_box: HBoxContainer
var daily_streak_label: Label
var daily_claim_button: Button
var offline_popup: Control
var offline_body: VBoxContainer
var offline_claim_button: Button
var _bg_focus_saved: Dictionary = {}
var _boost_style_key: String = ""
var _daily_style_key: String = ""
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
var _room_panel_sig: String = ""
var _room_armed: String = ""
var _speed_style_key: String = ""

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
	_build_modals()
	game.toast_requested.connect(_on_toast)
	game.state_changed.connect(_on_state_changed)
	game.room_updated.connect(_on_room_updated)
	game.game_reset.connect(_on_game_reset)
	game.offline_report.connect(_on_offline_report)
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
	btn.add_theme_stylebox_override("disabled", _btn_sb(Color(0.15, 0.21, 0.31, 0.95), Color(0.28, 0.38, 0.52), true, pad_x, pad_y))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg.lightened(0.18) if fg.v < 0.5 else fg.darkened(0.12))
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_hover_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.64, 0.72, 0.82))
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

func _chip(tint: Color, pad_x: float = 10.0, pad_y: float = 3.0) -> PanelContainer:
	## Pastille de ressource « candy » (inspiration tycoons idle) : fond teinté, bord coloré, coins arrondis.
	var p := PanelContainer.new()
	var base := Color(0.085, 0.13, 0.22, 0.96)
	var bg := base.lerp(Color(tint.r * 0.32, tint.g * 0.32, tint.b * 0.36, 0.96), 0.45)
	var border := Color(tint.r, tint.g, tint.b, 0.55)
	var sb := _sb(bg, border, 2, 14, 0.0, false)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p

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
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hb)
	# Marque
	var brand_hb := HBoxContainer.new()
	brand_hb.add_theme_constant_override("separation", 8)
	brand_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(brand_hb)
	var logo := PanelContainer.new()
	logo.custom_minimum_size = Vector2(38, 38)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_theme_stylebox_override("panel", _sb(C_ORANGE, C_WHITE_WARM, 2, 12, 6.0, false))
	brand_hb.add_child(logo)
	logo.add_child(HudGlyph.new("bolt", C_ON_ACCENT, 20.0))
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_hb.add_child(brand)
	brand.add_child(_mk_label("ELECTRO FIX", 20, C_CYAN_SOFT))
	brand.add_child(_mk_label("ATELIER DE RÉPARATION", 9, C_MUTED))
	hb.add_child(_vsep_bar(38))
	# Argent
	money_label = _stat_block(hb, "ARGENT", C_GOLD, 104.0, "coin")
	# Réputation
	rep_label = _stat_block(hb, "RÉPUTATION", C_MINT, 52.0, "star")
	# Niveau + XP
	var lvl_chip := _chip(C_CYAN, 10.0, 3.0)
	lvl_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(lvl_chip)
	var lvl_vb := VBoxContainer.new()
	lvl_vb.add_theme_constant_override("separation", 0)
	lvl_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_chip.add_child(lvl_vb)
	lvl_vb.add_child(_mk_label("NIVEAU", 9, C_MUTED))
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 6)
	lvl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_vb.add_child(lvl_row)
	lvl_row.add_child(HudGlyph.new("level", C_GOLD, 14.0))
	level_label = _mk_label("1", 17, C_CYAN_SOFT)
	level_label.custom_minimum_size.x = 28.0
	level_label.tooltip_text = "Niveau du joueur"
	level_label.mouse_filter = Control.MOUSE_FILTER_PASS
	lvl_row.add_child(level_label)
	xp_bar = _mk_bar(C_CYAN, 7.0)
	xp_bar.custom_minimum_size = Vector2(88.0, 7.0)
	xp_bar.max_value = 100.0
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	lvl_row.add_child(xp_bar)
	# Clients
	clients_label = _stat_block(hb, "CLIENTS", C_CYAN_SOFT, 40.0, "people")
	clients_label.mouse_filter = Control.MOUSE_FILTER_PASS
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
	# Boost ×2 (inspiration des boosts temporaires des tycoons idle)
	boost_button = Button.new()
	boost_button.name = "BoostButton"
	boost_button.custom_minimum_size = Vector2(124, 36)
	boost_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boost_button.pressed.connect(_on_boost_pressed)
	hb.add_child(boost_button)
	# Cadeau du jour (inspiration des récompenses de connexion quotidiennes)
	daily_button = Button.new()
	daily_button.name = "DailyButton"
	daily_button.text = "CADEAU"
	daily_button.custom_minimum_size = Vector2(94, 36)
	daily_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	daily_button.pressed.connect(_on_daily_pressed)
	hb.add_child(daily_button)
	daily_badge = PanelContainer.new()
	daily_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_badge.add_theme_stylebox_override("panel", _sb(C_DANGER, C_WHITE_WARM, 2, 9, 0.0, true))
	daily_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	daily_badge.offset_left = -24.0
	daily_badge.offset_top = 1.0
	daily_badge.offset_right = -4.0
	daily_badge.offset_bottom = 21.0
	daily_button.add_child(daily_badge)
	var badge_lbl := _mk_label("!", 12, C_WHITE)
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	daily_badge.add_child(badge_lbl)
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
	var chip := _chip(color, 10.0, 3.0)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(chip)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if min_width > 0.0:
		vb.custom_minimum_size.x = min_width
	chip.add_child(vb)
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
	head.add_theme_constant_override("separation", 5)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	head.add_child(HudGlyph.new("star", C_GOLD, 13.0))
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
	obj_reward = _mk_label("Récompense : +150 € · +2 rép.", 12, C_GOLD)
	vb.add_child(obj_reward)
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
	hvb.add_theme_constant_override("separation", 6)
	help.add_child(hvb)
	hvb.add_child(_mk_label("COMMANDES", 11, C_CYAN_SOFT))
	var help_lbl := _mk_label("CLIC GAUCHE   Inspecter une pièce\nCLIC DROIT / ZQSD / FLÈCHES   Déplacer la caméra\nMOLETTE   Zoomer   •   ÉCHAP   Fermer", 12, C_MUTED)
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
	close_b.custom_minimum_size = Vector2(34, 34)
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
	close_b.custom_minimum_size = Vector2(34, 34)
	close_b.tooltip_text = "Fermer le menu (Échap)"
	_style_button(close_b, C_GHOST, C_MUTED, C_BORDER, 13, 8, 2)
	close_b.pressed.connect(_close_menu)
	header.add_child(close_b)
	# Grille à 4 colonnes : les 3 onglets de la 2e rangée restent alignés sur la 1re.
	var tabs_grid := GridContainer.new()
	tabs_grid.name = "TabsGrid"
	tabs_grid.columns = 4
	tabs_grid.add_theme_constant_override("h_separation", 4)
	tabs_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(tabs_grid)
	for i in TABS.size():
		var tab_def: Array = TABS[i]
		var btn := Button.new()
		btn.text = str(tab_def[1])
		btn.custom_minimum_size = Vector2(0, 32)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_switch_tab.bind(str(tab_def[0])))
		tabs_grid.add_child(btn)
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
	_style_button(confirm_ok, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 11, 8, 7)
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
		_style_button(menu_button, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 13, 12, 9)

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
	var focus_row := _focused_row_name()
	_clear_children(rows_box)
	for row in game.get_menu_rows(active_tab):
		if typeof(row) == TYPE_DICTIONARY:
			_build_row(row)
	if keep_scroll and menu_scroll != null:
		menu_scroll.set_deferred("scroll_vertical", sv)
	elif menu_scroll != null:
		menu_scroll.scroll_vertical = 0
		menu_scroll.set_deferred("scroll_vertical", 0)
	# Conserve le focus clavier sur la même ligne après reconstruction.
	if focus_row != "":
		var focus_node := rows_box.get_node_or_null(focus_row)
		var focus_btn := _first_button_in(focus_node)
		if focus_btn != null and not focus_btn.disabled:
			focus_btn.grab_focus()
	_menu_dirty = false

func _focused_row_name() -> String:
	if not is_inside_tree():
		return ""
	var n: Node = get_viewport().gui_get_focus_owner()
	while n != null and n != rows_box:
		if n is Control and str(n.name).begins_with("Row_"):
			return str(n.name)
		n = n.get_parent()
	return ""

func _first_button_in(node: Node) -> Button:
	if node == null:
		return null
	if node is Button:
		return node as Button
	for ch in node.get_children():
		var b := _first_button_in(ch)
		if b != null:
			return b
	return null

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

func _tab_icon() -> Array:
	return TAB_ICONS.get(active_tab, ["gear", C_MUTED])

func _row_icon_tile(dim: bool = false) -> PanelContainer:
	var def := _tab_icon()
	var accent: Color = def[1]
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(38, 38)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tile_tex: Texture2D = APK.sprite_texture("button_dark_blue")
	if tile_tex != null:
		# Fond de bouton bleu nuit arrondi extrait de Prison Empire Tycoon.
		var sb := StyleBoxTexture.new()
		sb.texture = tile_tex
		sb.texture_margin_left = 16.0
		sb.texture_margin_right = 16.0
		sb.texture_margin_top = 16.0
		sb.texture_margin_bottom = 16.0
		sb.content_margin_left = 3.0
		sb.content_margin_right = 3.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 3.0
		sb.modulate_color = Color(0.62, 0.68, 0.78, 0.9) if dim else Color.WHITE
		p.add_theme_stylebox_override("panel", sb)
	else:
		var bg := Color(0.09, 0.13, 0.22, 0.95) if dim else Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.34, 0.96)
		var border := Color(0.17, 0.27, 0.40, 0.95) if dim else Color(accent.r, accent.g, accent.b, 0.65)
		p.add_theme_stylebox_override("panel", _sb(bg, border, 2, 10, 7.0, false))
	p.add_child(HudGlyph.new(str(def[0]), C_MUTED.darkened(0.1) if dim else accent, 22.0))
	return p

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
	hb.add_child(_row_icon_tile(true))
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
	elif row.has("express_progress") and row.has("express_required"):
		var ebar := _mk_bar(C_CYAN, 6.0)
		ebar.max_value = maxf(1.0, float(int(row.get("express_required", 1))))
		ebar.value = float(int(row.get("express_progress", 0)))
		left.add_child(ebar)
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
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_act else Control.CURSOR_ARROW
	card.gui_input.connect(_on_row_body_input.bind(key, act, no_autosave, danger, title, price, button_text, can_act))
	rows_box.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)
	hb.add_child(_row_icon_tile(false))
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(left)
	left.add_child(_mk_label(title, 14, C_TEXT, true))
	left.add_child(_mk_label(subtitle, 12, C_MUTED, true))
	if not can_act and reason != "":
		left.add_child(_mk_label(reason, 11, C_WARN, true))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 5)
	right.custom_minimum_size.x = 118.0
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
			_style_button(btn, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 12, 8, 8)
	elif danger:
		btn.text = button_text
		_style_button(btn, Color(0.42, 0.12, 0.14), C_WHITE_WARM, Color(0.85, 0.32, 0.32), 12, 8, 8)
	elif active:
		btn.text = button_text
		_style_button(btn, C_ROW_ACTIVE, Color(0.95, 1.0, 0.97), Color(0.72, 0.97, 0.84), 12, 8, 8)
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
		_style_button(confirm_ok, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 11, 8, 7)

func _cancel_armed() -> void:
	if confirm_key == "":
		return
	_clear_armed()
	if menu_open:
		_rebuild_menu_rows(true)

func _on_row_body_input(event: InputEvent, key: String, act: Callable, no_autosave: bool, danger: bool, label: String, price: String, button_text: String, can_act: bool) -> void:
	if not can_act:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		_on_row_pressed(key, act, no_autosave, danger, label, price, button_text)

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
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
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

# ───────────────────────────── Popups tycoon (cadeau, retour) & boost ─────────────────────────────

func _build_modals() -> void:
	_build_daily_popup()
	_build_offline_popup()

func _make_modal_overlay(node_name: String, dim_alpha: float) -> Control:
	var overlay := Control.new()
	overlay.name = node_name
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.035, 0.075, dim_alpha)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return overlay

func _build_daily_popup() -> void:
	daily_popup = _make_modal_overlay("DailyPopup", 0.68)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_popup.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.065, 0.11, 0.195, 0.99), C_GOLD.darkened(0.12), 3, 22, 18.0, true))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	var ttl := _mk_label("CADEAU DU JOUR", 24, C_GOLD)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ttl)
	var sub := _mk_label("Revenez chaque jour : les récompenses grandissent !", 13, C_MUTED, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	var close_b := Button.new()
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(34, 34)
	close_b.tooltip_text = "Fermer (Échap)"
	close_b.pressed.connect(_close_daily_popup)
	_style_button(close_b, C_GHOST, C_MUTED, C_BORDER, 13, 8, 2)
	head.add_child(close_b)
	vb.add_child(_hsep())
	daily_tiles_box = HBoxContainer.new()
	daily_tiles_box.add_theme_constant_override("separation", 8)
	daily_tiles_box.alignment = BoxContainer.ALIGNMENT_CENTER
	daily_tiles_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(daily_tiles_box)
	vb.add_child(_hsep())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(footer)
	daily_streak_label = _mk_label("", 13, C_CYAN_SOFT, true)
	daily_streak_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_streak_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(daily_streak_label)
	daily_claim_button = Button.new()
	daily_claim_button.custom_minimum_size = Vector2(230, 44)
	daily_claim_button.tooltip_text = "Récupérer le cadeau du jour"
	daily_claim_button.pressed.connect(_on_daily_claim_pressed)
	footer.add_child(daily_claim_button)

func _build_offline_popup() -> void:
	offline_popup = _make_modal_overlay("OfflinePopup", 0.72)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	offline_popup.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.065, 0.11, 0.195, 0.99), C_CYAN.darkened(0.05), 3, 22, 18.0, true))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	head.add_child(HudGlyph.new("gift", C_GOLD, 24.0))
	head.add_child(_mk_label("BON RETOUR !", 24, C_GOLD))
	var sub := _mk_label("Votre atelier a continué de travailler pendant votre absence.", 13, C_MUTED, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	vb.add_child(_hsep())
	offline_body = VBoxContainer.new()
	offline_body.add_theme_constant_override("separation", 8)
	vb.add_child(offline_body)
	var note := _mk_label("Récompenses déjà créditées sur votre compte", 11, C_MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(note)
	var btn_center := CenterContainer.new()
	vb.add_child(btn_center)
	offline_claim_button = Button.new()
	offline_claim_button.custom_minimum_size = Vector2(250, 46)
	offline_claim_button.text = "RÉCUPÉRER"
	offline_claim_button.tooltip_text = "Récupérer le bonus de retour (boost ×2)"
	offline_claim_button.pressed.connect(_on_offline_claim_pressed)
	_style_button(offline_claim_button, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 15, 12, 10)
	btn_center.add_child(offline_claim_button)

func is_modal_open() -> bool:
	return (daily_popup != null and daily_popup.visible) or (offline_popup != null and offline_popup.visible)

func blocks_world_input() -> bool:
	return menu_open or is_modal_open()

func _sync_modal_focus() -> void:
	## Rend le décor non focusable tant qu'un popup modal est ouvert (Tab/Entrée ne
	## peuvent pas déclencher BOOST, CADEAU ou une ligne du décor derrière l'overlay).
	if is_modal_open():
		if not _bg_focus_saved.is_empty():
			return
		for ch in root.get_children():
			if ch == daily_popup or ch == offline_popup or ch == toast_box:
				continue
			_disable_focus_recursive(ch)
	else:
		if _bg_focus_saved.is_empty():
			return
		for id in _bg_focus_saved.keys():
			var ctrl := instance_from_id(int(id)) as Control
			if is_instance_valid(ctrl):
				ctrl.focus_mode = int(_bg_focus_saved[id])
		_bg_focus_saved.clear()

func _disable_focus_recursive(node: Node) -> void:
	if node is BaseButton:
		var btn := node as BaseButton
		if btn.focus_mode != Control.FOCUS_NONE:
			_bg_focus_saved[btn.get_instance_id()] = btn.focus_mode
			btn.focus_mode = Control.FOCUS_NONE
	for ch in node.get_children():
		_disable_focus_recursive(ch)

func _refresh_boost_button() -> void:
	if game == null or boost_button == null:
		return
	var state := "ready"
	if game.boost_active():
		state = "active"
	elif game.boost_cooldown > 0.0:
		state = "cooldown"
	if state != _boost_style_key:
		_boost_style_key = state
		match state:
			"active":
				_style_button(boost_button, C_GOLD, C_ON_ACCENT, C_WHITE_WARM, 12, 8, 7)
			"cooldown":
				_style_button(boost_button, C_NAVY_BTN, C_MUTED, C_BTN_BORDER, 12, 8, 7)
			_:
				_style_button(boost_button, C_MINT.darkened(0.08), C_ON_ACCENT, C_WHITE_WARM, 12, 8, 7)
	match state:
		"active":
			boost_button.text = "×2  " + _fmt_time(game.boost_remaining)
			boost_button.tooltip_text = "Boost ×2 actif : réparations et accueil accélérés."
		"cooldown":
			boost_button.text = "BOOST  " + _fmt_time(game.boost_cooldown)
			boost_button.tooltip_text = "Boost ×2 en recharge."
		_:
			boost_button.text = "BOOST ×2"
			boost_button.tooltip_text = "Boost ×2 : réparations et accueil accélérés pendant %d s · recharge %d min" % [int(TycoonGame.BOOST_DURATION), int(TycoonGame.BOOST_COOLDOWN / 60.0)]

func _on_boost_pressed() -> void:
	if game == null:
		return
	if game.activate_boost():
		_refresh_top_bar()

func _refresh_daily_button() -> void:
	if game == null or daily_button == null:
		return
	var avail: bool = game.daily_available()
	var key := "avail" if avail else "claimed"
	if key != _daily_style_key:
		_daily_style_key = key
		if avail:
			_style_button(daily_button, C_GOLD, C_ON_ACCENT, C_WHITE_WARM, 12, 8, 7)
		else:
			_style_button(daily_button, C_NAVY_BTN, C_MUTED, C_BTN_BORDER, 12, 8, 7)
	if daily_badge != null:
		daily_badge.visible = avail
	if avail:
		daily_button.tooltip_text = "Cadeau du jour %d/%d disponible !" % [game.daily_upcoming_day(), TycoonGame.DAILY_REWARDS.size()]
	else:
		daily_button.tooltip_text = "Cadeau du jour récupéré — revenez demain."

func _on_daily_pressed() -> void:
	if daily_popup != null and daily_popup.visible:
		_close_daily_popup()
	else:
		_open_daily_popup()

func _open_daily_popup() -> void:
	if game == null or daily_popup == null:
		return
	if offline_popup != null and offline_popup.visible:
		return
	if menu_open:
		_set_menu_open(false)
	if room_panel != null and room_panel.visible:
		_close_room_panel()
	_refresh_daily_popup()
	daily_popup.visible = true
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	if daily_claim_button != null and not daily_claim_button.disabled and is_inside_tree():
		daily_claim_button.grab_focus()

func _close_daily_popup() -> void:
	if daily_popup != null:
		daily_popup.visible = false
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()

func _refresh_daily_popup() -> void:
	if game == null or daily_tiles_box == null:
		return
	_clear_children(daily_tiles_box)
	var avail: bool = game.daily_available()
	var focus_day: int = game.daily_upcoming_day()
	var claimed_count: int = game.daily_claimed_days()
	var day_count: int = TycoonGame.DAILY_REWARDS.size()
	for i in day_count:
		var day_idx := i + 1
		var reward: Dictionary = game.daily_reward_for_day(day_idx)
		var is_claimed := day_idx <= claimed_count
		var is_today := avail and day_idx == focus_day
		var bg: Color
		var border: Color
		var border_w := 1
		var title_col: Color
		var money_col: Color
		var rep_col: Color
		var status_txt := "À VENIR"
		var status_col: Color = C_MUTED.darkened(0.1)
		if is_today:
			bg = Color(0.25, 0.18, 0.055, 0.98)
			border = C_GOLD
			border_w = 3
			title_col = C_GOLD
			money_col = C_GOLD
			rep_col = C_MINT
			status_txt = "AUJOURD'HUI"
			status_col = C_GOLD
		elif is_claimed:
			bg = Color(0.065, 0.20, 0.15, 0.96)
			border = C_MINT.darkened(0.2)
			border_w = 2
			title_col = C_MINT
			money_col = C_TEXT
			rep_col = C_MINT
			status_txt = "RÉCUPÉRÉ"
			status_col = C_MINT
		else:
			bg = C_PANEL_LOCKED
			border = C_BORDER
			title_col = C_MUTED
			money_col = C_MUTED
			rep_col = C_MUTED.darkened(0.05)
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(92, 140)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_theme_stylebox_override("panel", _sb(bg, border, border_w, 14, 8.0, is_today))
		daily_tiles_box.add_child(tile)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 3)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(tv)
		var day_lbl := _mk_label("JOUR %d" % day_idx, 11, title_col)
		day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(day_lbl)
		var glyph_center := CenterContainer.new()
		glyph_center.custom_minimum_size = Vector2(0, 34)
		glyph_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glyph_kind := "gift" if day_idx == day_count else ("star" if day_idx == day_count - 1 else "coin")
		glyph_center.add_child(HudGlyph.new(glyph_kind, C_GOLD if (is_today or is_claimed) else C_MUTED, 28.0))
		tv.add_child(glyph_center)
		var money_lbl := _mk_label("+%s" % game.fmt_money(float(reward.get("money", 0.0))), 14, money_col)
		money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(money_lbl)
		var rep_lbl := _mk_label("+%d rép." % int(reward.get("rep", 0.0)), 11, rep_col)
		rep_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(rep_lbl)
		var st_lbl := _mk_label(status_txt, 9, status_col)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(st_lbl)
	if avail:
		if claimed_count > 0:
			daily_streak_label.text = "Série : %d %s · aujourd'hui : jour %d / %d" % [claimed_count, "jour" if claimed_count <= 1 else "jours", focus_day, day_count]
		else:
			daily_streak_label.text = "Commencez une série : jour 1 / %d" % day_count
		daily_claim_button.disabled = false
		daily_claim_button.text = "RÉCUPÉRER"
		_style_button(daily_claim_button, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 15, 12, 10)
	else:
		var streak := int(game.daily_streak)
		daily_streak_label.text = "Cadeau récupéré aujourd'hui · série : %d %s · revenez demain !" % [streak, "jour" if streak <= 1 else "jours"]
		daily_claim_button.disabled = true
		daily_claim_button.text = "DÉJÀ RÉCUPÉRÉ"
		_style_button(daily_claim_button, C_NAVY_BTN, C_MUTED, C_BTN_BORDER, 14, 12, 10)

func _on_daily_claim_pressed() -> void:
	if game == null:
		return
	if game.claim_daily_reward():
		game.save_game()
		_refresh_daily_popup()
		_refresh_top_bar()

func _offline_detail_row(grid: GridContainer, caption: String, value: String, color: Color = C_TEXT) -> void:
	var cap := _mk_label(caption, 13, C_MUTED)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(cap)
	var val := _mk_label(value, 13, color)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(val)

func _on_offline_report(_text: String) -> void:
	call_deferred("_open_offline_popup")

func _open_offline_popup() -> void:
	if game == null or offline_popup == null or game.last_offline_summary.is_empty():
		return
	if menu_open:
		_set_menu_open(false)
	if daily_popup != null and daily_popup.visible:
		_close_daily_popup()
	if room_panel != null and room_panel.visible:
		_close_room_panel()
	_refresh_offline_popup()
	offline_popup.visible = true
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	if offline_claim_button != null and is_inside_tree():
		offline_claim_button.grab_focus()

func _close_offline_popup() -> void:
	if offline_popup != null:
		offline_popup.visible = false
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()

func _refresh_offline_popup() -> void:
	if game == null or offline_body == null:
		return
	_clear_children(offline_body)
	var s: Dictionary = game.last_offline_summary
	if s.is_empty():
		return
	var elapsed := float(s.get("elapsed", 0.0))
	var duration := ""
	if elapsed >= 3600.0:
		duration = "%d h %02d" % [int(elapsed / 3600.0), int(fmod(elapsed, 3600.0) / 60.0)]
	else:
		duration = "%d min" % int(elapsed / 60.0)
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", _sb(Color(0.17, 0.13, 0.045, 0.96), C_GOLD.darkened(0.18), 2, 16, 12.0, false))
	offline_body.add_child(hero)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 4)
	hvb.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(hvb)
	var gc := CenterContainer.new()
	gc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gc.add_child(HudGlyph.new("gift", C_GOLD, 40.0))
	hvb.add_child(gc)
	var big := _mk_label("+%s" % game.fmt_money(float(s.get("money", 0.0))), 28, C_GOLD)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hvb.add_child(big)
	var gains := _mk_label("+%s rép.   ·   +%d XP" % [game.fmt_num(float(s.get("reputation", 0.0)), 1), int(s.get("xp", 0))], 14, C_MINT)
	gains.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hvb.add_child(gains)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 5)
	offline_body.add_child(grid)
	_offline_detail_row(grid, "Absence", duration)
	_offline_detail_row(grid, "Réparations terminées", str(int(s.get("repairs", 0))))
	var contracts := int(s.get("contracts", 0))
	if contracts > 0:
		_offline_detail_row(grid, "Contrats livrés", str(contracts), C_GOLD)
	var extra_money := float(s.get("extra_money", 0.0))
	if extra_money > 0.01:
		_offline_detail_row(grid, "Commandes et contrats", "+%s" % game.fmt_money(extra_money), C_GOLD)
	_offline_detail_row(grid, "Établis actifs", str(int(s.get("staffed_benches", 1))))
	var bonus_panel := PanelContainer.new()
	bonus_panel.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.16, 0.26, 0.96), C_CYAN, 2, 14, 10.0, false))
	offline_body.add_child(bonus_panel)
	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 10)
	bonus_panel.add_child(bhb)
	bhb.add_child(HudGlyph.new("bolt", C_CYAN, 26.0))
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 1)
	bvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bhb.add_child(bvb)
	bvb.add_child(_mk_label("BONUS DE RETOUR", 11, C_CYAN_SOFT))
	bvb.add_child(_mk_label("Boost ×2 offert pendant %d s : réparations et accueil accélérés." % int(TycoonGame.BOOST_DURATION), 13, C_TEXT, true))

func _on_offline_claim_pressed() -> void:
	if game == null:
		return
	var ok: bool = game.claim_offline_bonus()
	_close_offline_popup()
	if ok:
		_refresh_top_bar()

# ───────────────────────────── Ouverture / fermeture ─────────────────────────────

func _close_menu() -> void:
	_set_menu_open(false)

func _on_menu_button_pressed() -> void:
	_set_menu_open(not menu_open)

func _set_menu_open(open: bool) -> void:
	if menu_panel == null:
		return
	menu_open = open
	if open:
		_close_daily_popup()
	menu_panel.visible = open
	if not open:
		_menu_dirty = false
	if open:
		_close_room_panel()
	_clear_armed()
	if world != null:
		world.input_locked = blocks_world_input()
	if menu_button != null:
		menu_button.text = "FERMER" if open else "AMÉLIORATIONS"
	_style_menu_button()
	if open:
		_refresh_tab_styles()
		_rebuild_menu_rows(false)
		if tab_buttons.has(active_tab):
			var active_btn: Button = tab_buttons[active_tab]
			active_btn.grab_focus()

func _close_room_panel() -> void:
	var was_open: bool = current_room_id != "" or (room_panel != null and room_panel.visible)
	if room_panel != null:
		room_panel.visible = false
	if left_col != null:
		left_col.visible = true
	current_room_id = ""
	_room_panel_sig = ""
	_room_armed = ""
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
	_room_armed = ""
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
			if offline_popup != null and offline_popup.visible:
				_on_offline_claim_pressed()
				get_viewport().set_input_as_handled()
			elif daily_popup != null and daily_popup.visible:
				_close_daily_popup()
				get_viewport().set_input_as_handled()
			elif menu_open:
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
		_refresh_boost_button()
	_menu_refresh_cooldown = maxf(0.0, _menu_refresh_cooldown - delta)
	if menu_open and _menu_dirty and _menu_refresh_cooldown <= 0.0:
		# Ne pas reconstruire les lignes pendant un clic maintenu : le bouton serait détruit
		# entre l'appui et le relâchement, et le clic serait perdu.
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return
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
	_close_daily_popup()
	_close_offline_popup()
	_boost_style_key = ""
	_daily_style_key = ""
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
	if room_panel != null and room_panel.visible and _room_panel_signature() != _room_panel_sig:
		_room_armed = ""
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
	var customer_count := game.customers.size()
	clients_label.tooltip_text = "%d %s dans l'atelier · %d en file d'attente" % [customer_count, "client" if customer_count == 1 else "clients", game.queue_occupancy()]
	var speed_key := str(game.time_multiplier)
	if speed_key != _speed_style_key:
		_speed_style_key = speed_key
		for m in [1, 2, 4]:
			if not speed_buttons.has(m):
				continue
			var b: Button = speed_buttons[m]
			var on := is_equal_approx(game.time_multiplier, float(m))
			_style_button(b, C_ORANGE if on else C_NAVY_BTN, C_ON_ACCENT if on else C_MUTED, C_WHITE_WARM if on else C_BTN_BORDER, 12, 6, 4)
	_refresh_boost_button()
	_refresh_daily_button()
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
	var time_left: float = game.objective_time_left()
	obj_timer.text = _fmt_time(time_left)
	obj_timer.add_theme_color_override("font_color", C_DANGER if time_left <= 30.0 else C_MUTED)
	if obj_reward != null:
		obj_reward.text = "Récompense : +%s · +%d rép." % [game.fmt_money(TycoonGame.OBJECTIVE_REWARD_MONEY), int(TycoonGame.OBJECTIVE_REWARD_REP)]
	obj_sat.text = "%d %%" % int(round(float(game.ops.get("satisfaction", 0.0)) * 100.0))
	obj_quality.text = "%d %%" % int(round(float(game.ops.get("quality_score", 0.0)) * 100.0))
	if int(game.ops.get("reviews_received", 0)) > 0:
		obj_rating.text = "%s / 5" % game.fmt_num(float(game.ops.get("average_rating", 0.0)), 2)
	else:
		obj_rating.text = "—"
	obj_repairs.text = str(game.repairs_completed)
	var ev := game.market_event_label()
	obj_event.visible = ev != ""
	if ev != "":
		obj_event.text = "Événement marché : %s — demande ×%s" % [ev, game.fmt_num(game.demand_multiplier(), 2)]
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

func _room_panel_signature() -> String:
	## Résumé de l'état qui change l'affichage du panneau. Les rafraîchissements
	## périodiques (compte à rebours express…) ne reconstruisent plus le panneau.
	if game == null or current_room_id == "":
		return ""
	var room := game.room_def(current_room_id)
	if room.is_empty():
		return ""
	var unlocked: bool = game.unlocked_rooms.has(current_room_id)
	if not unlocked:
		var missing := maxf(0.0, float(room.get("cost", 0.0)) - game.money)
		return "%s|locked|%s|%s|%s|%s" % [current_room_id, str(game.can_unlock_room(current_room_id)), game.fmt_money(missing), game.fmt_num(game.reputation, 1), str(game.money >= float(room.get("cost", 0.0)))]
	var owned := int(game.room_items.get(current_room_id, {}).size())
	var nxt := game.next_room_item(current_room_id)
	var can_buy := not nxt.is_empty() and game.money >= float(nxt.get("cost", 0.0))
	return "%s|unlocked|%d|%s|%s" % [current_room_id, owned, str(nxt.get("id", "")), str(can_buy)]

func _refresh_room_panel() -> void:
	if game == null or room_body == null:
		return
	var room := game.room_def(current_room_id)
	if room.is_empty():
		_close_room_panel()
		return
	var rid := current_room_id
	_room_panel_sig = _room_panel_signature()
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
	var unlock_armed := _room_armed == ("unlock:" + rid)
	if unlock_armed:
		btn.text = "CONFIRMER — %s" % game.fmt_money(float(room.get("cost", 0.0))) if float(room.get("cost", 0.0)) > 0.0 else "CONFIRMER"
	_style_button(btn, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 13, 10, 9)
	btn.pressed.connect(_on_unlock_pressed.bind(rid))
	room_body.add_child(btn)
	if unlock_armed:
		room_body.add_child(_mk_label("Cliquez à nouveau pour confirmer.", 11, C_GOLD, true))

func _build_unlocked_room_content(room: Dictionary) -> void:
	var rid := current_room_id
	var defs := game.room_build_items(rid)
	var owned: Dictionary = game.room_items.get(rid, {})
	var next_item := game.next_room_item(rid)
	var max_items := game.get_room_max_progress(rid)
	if max_items > 0:
		room_body.add_child(_mk_label("AMÉNAGEMENT — %d / %d installations" % [game.get_room_progress(rid), max_items], 11, C_GOLD))
	if defs.is_empty():
		room_body.add_child(_mk_label("Cette pièce ne propose pas d'aménagement.", 12, C_MUTED, true))
		return
	var list_card := PanelContainer.new()
	list_card.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.13, 0.21, 0.86), Color(0.17, 0.27, 0.40), 1, 12, 10.0, false))
	room_body.add_child(list_card)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 4)
	list_card.add_child(lvb)
	for item in defs:
		var has_it: bool = owned.has(item.id)
		var is_next: bool = not next_item.is_empty() and str(item.id) == str(next_item.id)
		var col := C_MINT if has_it else (C_TEXT if is_next else C_MUTED)
		var suffix := " · installée" if has_it else ""
		lvb.add_child(_mk_label("•  %s — %s%s" % [str(item.get("name", "")), str(item.get("effect", "")), suffix], 12, col, true))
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
	var buy_armed := _room_armed == ("buy:" + rid)
	btn.text = "CONFIRMER" if buy_armed else "ACHETER"
	btn.custom_minimum_size = Vector2(112, 36)
	btn.disabled = game.money < cost
	btn.tooltip_text = "Fonds insuffisants." if game.money < cost else ("Cliquez à nouveau pour confirmer" if buy_armed else "Installer cet équipement")
	_style_button(btn, C_ORANGE if buy_armed else C_BLUE, C_ON_ACCENT if buy_armed else C_WHITE, C_WHITE_WARM if buy_armed else C_BORDER_BLUE, 12, 10, 8)
	btn.pressed.connect(_on_buy_item_pressed.bind(rid))
	hb.add_child(btn)
	if buy_armed:
		vb.add_child(_mk_label("Cliquez à nouveau pour confirmer (%s)." % game.fmt_money(cost), 11, C_GOLD, true))

func _on_unlock_pressed(room_id: String) -> void:
	if game == null:
		return
	var key := "unlock:" + room_id
	if _room_armed != key:
		_room_armed = key
		_refresh_room_panel()
		return
	_room_armed = ""
	if game.unlock_room(room_id):
		game.save_game()
		_refresh_all()
	else:
		_refresh_room_panel()

func _on_buy_item_pressed(room_id: String) -> void:
	if game == null:
		return
	var key := "buy:" + room_id
	if _room_armed != key:
		_room_armed = key
		_refresh_room_panel()
		return
	_room_armed = ""
	if game.purchase_room_item(room_id):
		game.save_game()
		_refresh_all()
	else:
		_refresh_room_panel()
