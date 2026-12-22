class_name GameHUD
extends CanvasLayer
## Interface du jeu en format vertical (base 720 × 1280) : barre supérieure
## en deux pastilles empilées, objectif, aide, menu à 7 onglets pleine largeur,
## panneau de pièce (équipements à emplacements prédéfinis) et notifications.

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
## Dock d'action mobile inspiré des tycoons de référence : grandes tuiles colorées.
const C_DOCK_GOLD := Color(1.0, 0.78, 0.24)
const C_DOCK_SAND := Color(0.95, 0.87, 0.72)
const C_DOCK_TEXT_DARK := Color(0.11, 0.075, 0.025)
## Palette Prison Empire Tycoon (session de jeu réelle, base référentielle/_extraits/prison_empire_live).
const C_PET_NAVY := Color(0.129, 0.188, 0.290)
const C_PET_CARD := Color(0.094, 0.157, 0.259)
const C_PET_DARK := Color(0.031, 0.063, 0.094)
const C_PET_BLUE := Color(0.322, 0.541, 0.808)
const C_PET_BLUE_DARK := Color(0.224, 0.349, 0.612)
const C_PET_ROOM_BG := Color(0.173, 0.314, 0.557)
const C_PET_GREEN := Color(0.161, 0.729, 0.192)
const C_PET_GREEN_LIGHT := Color(0.420, 0.714, 0.259)
const C_PET_RED := Color(0.851, 0.145, 0.153)
const C_PET_RED_VIF := Color(1.0, 0.173, 0.192)
const C_PET_ORANGE := Color(0.906, 0.475, 0.063)
const C_PET_GOLD := Color(0.906, 0.796, 0.353)
const C_PET_TEXT := Color(0.886, 0.984, 1.0)
const C_PET_BLUE_SOFT := Color(0.690, 0.835, 0.965)
const C_PET_BUBBLE := Color(0.918, 0.965, 1.0)
const C_PET_TAB_SELECTED := Color(0.737, 0.902, 1.0)
const C_PET_TAB_OWNED := Color(0.310, 0.580, 0.870)
const C_PET_TAB_LOCKED := Color(0.070, 0.133, 0.230)
const C_PET_TAB_ICON_DARK := Color(0.07, 0.20, 0.36)
const C_PET_TILE_LIGHT := Color(0.871, 0.969, 1.0)
const C_PET_TILE_ICON := Color(0.08, 0.20, 0.34)
const C_PET_CARD_DESC := Color(0.85, 0.94, 1.0)
const C_PET_PORTRAIT_TECH := Color(0.16, 0.30, 0.52)
const C_PET_PORTRAIT_CASHIER := Color(0.13, 0.32, 0.24)
const MENU_REFRESH_INTERVAL := 0.25
const LEVEL_CAPTION_FONT_SIZE := 11
const LEVEL_CHIP_PAD_X := 8.0
const LEVEL_CHIP_MIN_WIDTH := 176.0
const XP_BAR_WIDTH := 92.0
const XP_BAR_HEIGHT := 9.0
const LEVEL_TIP_TEXT_WIDTH := 330.0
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
	"shop": ["tab_shop", C_GOLD],
	"workbenches": ["tab_workbenches", C_CYAN],
	"employees": ["tab_employees", C_CYAN_SOFT],
	"training": ["level", C_GOLD],
	"tools": ["tab_tools", C_CYAN],
	"contracts": ["tab_contracts", C_GOLD],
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
			"people", "tab_employees":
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
			"tab_shop", "room_storage":
				draw_rect(Rect2(c.x - r * 0.72, c.y - r * 0.62, r * 1.44, r * 1.36), color.darkened(0.3))
				draw_rect(Rect2(c.x - r * 0.60, c.y - r * 0.50, r * 1.20, r * 1.12), color)
				for gi in 2:
					draw_rect(Rect2(c.x - r * 0.56, c.y - r * 0.20 + float(gi) * r * 0.42, r * 1.12, r * 0.07), color.darkened(0.4))
			"tab_workbenches":
				draw_rect(Rect2(c.x - r * 0.78, c.y - r * 0.42, r * 1.56, r * 0.26), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.62, c.y - r * 0.16, r * 0.16, r * 0.86), color)
				draw_rect(Rect2(c.x + r * 0.46, c.y - r * 0.16, r * 0.16, r * 0.86), color)
			"tab_tools", "room_workshop":
				draw_line(c + Vector2(-r * 0.42, r * 0.72), c + Vector2(r * 0.30, -r * 0.28), color.darkened(0.2), maxf(2.6, r * 0.28), true)
				draw_rect(Rect2(c.x - r * 0.14, c.y - r * 0.76, r * 1.16, r * 0.42), color)
			"tab_contracts", "room_office":
				draw_rect(Rect2(c.x - r * 0.62, c.y - r * 0.72, r * 1.24, r * 1.48), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.50, c.y - r * 0.60, r * 1.00, r * 1.24), color.lightened(0.25))
				draw_rect(Rect2(c.x - r * 0.26, c.y - r * 0.86, r * 0.52, r * 0.30), color)
				for li in 2:
					draw_rect(Rect2(c.x - r * 0.34, c.y - r * 0.16 + float(li) * r * 0.34, r * 0.68, r * 0.08), color.darkened(0.35))
			"room_default", "room_reception":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.82, r * 0.70), c + Vector2(0, -r * 0.72), c + Vector2(r * 0.82, r * 0.70)]), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.60, c.y + r * 0.05, r * 1.20, r * 0.64), color)
				draw_rect(Rect2(c.x - r * 0.16, c.y + r * 0.30, r * 0.32, r * 0.40), color.darkened(0.35))
			"room_break":
				draw_rect(Rect2(c.x - r * 0.54, c.y - r * 0.26, r * 0.92, r * 0.86), color)
				draw_arc(Vector2(c.x + r * 0.48, c.y + r * 0.12), r * 0.30, -PI * 0.5, PI * 0.5, 12, color, maxf(2.2, r * 0.20), true)
				for si in 2:
					draw_line(c + Vector2(-r * 0.26 + float(si) * r * 0.34, -r * 0.40), c + Vector2(-r * 0.18 + float(si) * r * 0.34, -r * 0.74), color.lightened(0.3), maxf(1.6, r * 0.14), true)
			"room_lab", "room_premium_lab":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.28, -r * 0.76), c + Vector2(r * 0.28, -r * 0.76), c + Vector2(r * 0.72, r * 0.52), c + Vector2(-r * 0.72, r * 0.52)]), color.darkened(0.25))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.20, -r * 0.56), c + Vector2(r * 0.20, -r * 0.56), c + Vector2(r * 0.54, r * 0.36), c + Vector2(-r * 0.54, r * 0.36)]), color.lightened(0.2))
				draw_rect(Rect2(c.x - r * 0.86, c.y + r * 0.48, r * 1.72, r * 0.22), color)
			"room_showroom":
				draw_rect(Rect2(c.x - r * 0.78, c.y - r * 0.64, r * 1.56, r * 1.04), color.darkened(0.3))
				draw_rect(Rect2(c.x - r * 0.64, c.y - r * 0.50, r * 1.28, r * 0.76), color)
				draw_rect(Rect2(c.x - r * 0.36, c.y + r * 0.40, r * 0.72, r * 0.14), color.darkened(0.2))
				draw_rect(Rect2(c.x - r * 0.10, c.y + r * 0.52, r * 0.20, r * 0.24), color.darkened(0.2))
			"room_delivery":
				draw_rect(Rect2(c.x - r * 0.74, c.y - r * 0.50, r * 0.92, r * 0.82), color)
				draw_rect(Rect2(c.x + r * 0.18, c.y - r * 0.12, r * 0.56, r * 0.44), color.darkened(0.2))
				draw_circle(Vector2(c.x - r * 0.40, c.y + r * 0.46), r * 0.22, color.darkened(0.35))
				draw_circle(Vector2(c.x + r * 0.44, c.y + r * 0.46), r * 0.22, color.darkened(0.35))
			"room_parking":
				draw_rect(Rect2(c.x - r * 0.74, c.y - r * 0.74, r * 1.48, r * 1.48), color.darkened(0.35))
				var font_p := ThemeDB.fallback_font
				var fs_p := maxi(8, int(r * 1.35))
				var ts_p := font_p.get_string_size("P", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_p)
				draw_string(font_p, Vector2(c.x - ts_p.x * 0.5, c.y + ts_p.y * 0.32), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_p, color)
			"cart":
				## Chariot de boutique (tuile BOUTIQUE du dock).
				var cart := PackedVector2Array([
					c + Vector2(-r * 0.82, -r * 0.62), c + Vector2(-r * 0.48, -r * 0.50),
					c + Vector2(-r * 0.20, r * 0.30), c + Vector2(r * 0.66, r * 0.30),
					c + Vector2(r * 0.86, -r * 0.34), c + Vector2(-r * 0.42, -r * 0.34),
				])
				draw_polyline(cart, color, maxf(4.2, r * 0.28), true)
				draw_line(c + Vector2(-r * 0.10, -r * 0.08), c + Vector2(r * 0.76, -r * 0.08), color, maxf(3.2, r * 0.20), true)
				draw_circle(c + Vector2(-r * 0.06, r * 0.66), r * 0.20, color)
				draw_circle(c + Vector2(r * 0.52, r * 0.66), r * 0.20, color)
			"help":
				## Point d'interrogation (tuile AIDE du dock).
				draw_arc(c, r * 0.86, 0.0, TAU, 28, color, maxf(3.0, r * 0.20), true)
				var font_h := ThemeDB.fallback_font
				var fs_h := maxi(10, int(r * 1.35))
				var ts_h := font_h.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_h)
				draw_string(font_h, Vector2(c.x - ts_h.x * 0.5, c.y + ts_h.y * 0.32), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_h, color)
			"warning":
				## Triangle d'alerte rouge avec point d'exclamation (cartes employés PET).
				var tri := PackedVector2Array([c + Vector2(0.0, -r * 0.86), c + Vector2(r * 0.94, r * 0.72), c + Vector2(-r * 0.94, r * 0.72)])
				draw_colored_polygon(tri, color)
				var tri_line := PackedVector2Array([tri[0], tri[1], tri[2], tri[0]])
				draw_polyline(tri_line, color.darkened(0.35), maxf(1.2, r * 0.10), true)
				var font_w := ThemeDB.fallback_font
				var fs_w := maxi(8, int(r * 1.20))
				var ts_w := font_w.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_w)
				draw_string(font_w, Vector2(c.x - ts_w.x * 0.5, c.y + ts_w.y * 0.52), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_w, Color.WHITE)
			"arrow_down":
				## Flèche orange (bulle de tutoriel).
				var ad := PackedVector2Array([c + Vector2(-r * 0.78, -r * 0.50), c + Vector2(r * 0.78, -r * 0.50), c + Vector2(0.0, r * 0.78)])
				draw_colored_polygon(ad, color)
				draw_polyline(PackedVector2Array([ad[0], ad[1], ad[2], ad[0]]), color.darkened(0.32), maxf(1.2, r * 0.12), true)
			"chair":
				draw_rect(Rect2(c.x - r * 0.62, c.y - r * 0.72, r * 0.42, r * 1.15), color.darkened(0.2))
				draw_rect(Rect2(c.x - r * 0.36, c.y - r * 0.06, r * 1.16, r * 0.26), color)
				draw_rect(Rect2(c.x + r * 0.50, c.y + r * 0.20, r * 0.18, r * 0.55), color.darkened(0.15))
				draw_rect(Rect2(c.x - r * 0.30, c.y + r * 0.20, r * 0.18, r * 0.55), color.darkened(0.15))
			"shelf":
				draw_rect(Rect2(c.x - r * 0.76, c.y - r * 0.72, r * 1.52, r * 0.78), color)
				draw_rect(Rect2(c.x - r * 0.64, c.y - r * 0.60, r * 0.26, r * 0.52), color.darkened(0.3))
				draw_rect(Rect2(c.x - r * 0.26, c.y - r * 0.58, r * 0.34, r * 0.50), color.lightened(0.18))
				draw_rect(Rect2(c.x + r * 0.20, c.y - r * 0.64, r * 0.30, r * 0.56), color.darkened(0.2))
				draw_rect(Rect2(c.x - r * 0.82, c.y + r * 0.10, r * 1.64, r * 0.16), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.82, c.y + r * 0.54, r * 1.64, r * 0.16), color.darkened(0.25))
				for gi in 3:
					draw_rect(Rect2(c.x - r * 0.66 + float(gi) * r * 0.44, c.y + r * 0.24, r * 0.28, r * 0.30), color.lightened(0.05))
			"box":
				draw_rect(Rect2(c.x - r * 0.72, c.y - r * 0.46, r * 1.44, r * 1.20), color.darkened(0.22))
				draw_rect(Rect2(c.x - r * 0.62, c.y - r * 0.36, r * 1.24, r * 1.00), color)
				draw_rect(Rect2(c.x - r * 0.12, c.y - r * 0.36, r * 0.24, r * 1.00), color.lightened(0.28))
				draw_line(c + Vector2(-r * 0.62, -r * 0.08), c + Vector2(r * 0.62, -r * 0.08), color.darkened(0.32), maxf(1.4, r * 0.12), true)
			"plant":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.54, r * 0.22), c + Vector2(r * 0.54, r * 0.22), c + Vector2(r * 0.36, r * 0.86), c + Vector2(-r * 0.36, r * 0.86)]), color.darkened(0.35))
				draw_circle(c + Vector2(-r * 0.36, -r * 0.16), r * 0.42, color)
				draw_circle(c + Vector2(r * 0.34, -r * 0.20), r * 0.44, color.lightened(0.10))
				draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -r * 0.92), c + Vector2(r * 0.34, -r * 0.10), c + Vector2(-r * 0.34, -r * 0.10)]), color.lightened(0.18))
				draw_line(c + Vector2(0.0, -r * 0.56), c + Vector2(0.0, r * 0.26), color.darkened(0.35), maxf(1.4, r * 0.12), true)
			"monitor":
				draw_rect(Rect2(c.x - r * 0.80, c.y - r * 0.68, r * 1.60, r * 1.12), color.darkened(0.30))
				draw_rect(Rect2(c.x - r * 0.66, c.y - r * 0.54, r * 1.32, r * 0.82), color)
				draw_rect(Rect2(c.x - r * 0.54, c.y - r * 0.42, r * 0.62, r * 0.44), Color(1, 1, 1, 0.35))
				draw_rect(Rect2(c.x - r * 0.14, c.y + r * 0.44, r * 0.28, r * 0.26), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.46, c.y + r * 0.68, r * 0.92, r * 0.14), color.darkened(0.25))
			"machine":
				draw_rect(Rect2(c.x - r * 0.78, c.y - r * 0.66, r * 1.56, r * 1.38), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.64, c.y - r * 0.52, r * 1.28, r * 0.54), color)
				for gi in 2:
					draw_rect(Rect2(c.x - r * 0.48 + float(gi) * r * 0.58, c.y + r * 0.14, r * 0.38, r * 0.22), color.lightened(0.20))
				draw_circle(c + Vector2(-r * 0.38, c.y + r * 0.52), r * 0.14, color.lightened(0.35))
				draw_circle(c + Vector2(r * 0.38, c.y + r * 0.52), r * 0.14, color.lightened(0.35))
			"cabinet":
				draw_rect(Rect2(c.x - r * 0.62, c.y - r * 0.80, r * 1.24, r * 1.62), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.50, c.y - r * 0.68, r * 1.00, r * 0.56), color)
				draw_rect(Rect2(c.x - r * 0.50, c.y + r * 0.02, r * 1.00, r * 0.66), color)
				draw_rect(Rect2(c.x - r * 0.18, c.y - r * 0.44, r * 0.36, r * 0.12), color.lightened(0.45))
				draw_rect(Rect2(c.x - r * 0.18, c.y + r * 0.28, r * 0.36, r * 0.12), color.lightened(0.45))
			"table":
				draw_rect(Rect2(c.x - r * 0.86, c.y - r * 0.56, r * 1.72, r * 0.28), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.72, c.y - r * 0.28, r * 0.20, r * 1.06), color)
				draw_rect(Rect2(c.x + r * 0.52, c.y - r * 0.28, r * 0.20, r * 1.06), color)
			"counter":
				draw_rect(Rect2(c.x - r * 0.84, c.y - r * 0.16, r * 1.68, r * 0.86), color.darkened(0.30))
				draw_rect(Rect2(c.x - r * 0.92, c.y - r * 0.34, r * 1.84, r * 0.26), color)
				draw_rect(Rect2(c.x + r * 0.08, c.y - r * 0.74, r * 0.56, r * 0.40), color.lightened(0.30))
				draw_rect(Rect2(c.x + r * 0.20, c.y - r * 0.58, r * 0.32, r * 0.12), color.darkened(0.35))
			"light":
				draw_circle(c + Vector2(0.0, -r * 0.26), r * 0.56, color)
				draw_rect(Rect2(c.x - r * 0.30, c.y + r * 0.34, r * 0.60, r * 0.18), color.darkened(0.25))
				draw_rect(Rect2(c.x - r * 0.22, c.y + r * 0.58, r * 0.44, r * 0.16), color.darkened(0.35))
			"lock":
				## Cadenas des tuiles verrouillées (parcours qualité façon PET).
				draw_arc(c + Vector2(0.0, -r * 0.12), r * 0.44, PI, TAU, 16, color, maxf(2.0, r * 0.22), true)
				draw_rect(Rect2(c.x - r * 0.66, c.y - r * 0.08, r * 1.32, r * 0.98), color)
				draw_circle(c + Vector2(0.0, r * 0.34), r * 0.15, Color(0.03, 0.06, 0.09, 0.85))
			"clock":
				## Horloge des exigences et de la patience (bande REQUIERT / AMÉLIORER).
				draw_arc(c, r * 0.80, 0.0, TAU, 24, color, maxf(1.6, r * 0.17), true)
				draw_line(c, c + Vector2(0.0, -r * 0.50), color, maxf(1.6, r * 0.17), true)
				draw_line(c, c + Vector2(r * 0.36, r * 0.20), color, maxf(1.6, r * 0.17), true)
			"cross":
				## Croix de santé / satisfaction (bande AMÉLIORER).
				var th := maxf(3.2, r * 0.34)
				draw_rect(Rect2(c.x - th * 0.5, c.y - r * 0.82, th, r * 1.64), color)
				draw_rect(Rect2(c.x - r * 0.82, c.y - th * 0.5, r * 1.64, th), color)
			_:
				draw_circle(c, r, color)

## Main pointeuse bleue à contour blanc du tutoriel (référence Prison Empire Tycoon 06/08/12).
class PointingHand extends Control:
	const APK := preload("res://scripts/apk_asset_library.gd")
	var _t: float = 0.0
	var _tex: Texture2D = null

	func _init() -> void:
		custom_minimum_size = Vector2(92, 92)
		size = Vector2(92, 92)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex = APK.sprite_texture("prison_hand")
		set_process(true)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func pet_texture() -> Texture2D:
		## Sprite réel de la main PET (null si absent, repli vectoriel).
		return _tex

	func _draw() -> void:
		var bob := sin(_t * 4.8) * 5.0
		var pulse := 1.0 + sin(_t * 4.8) * 0.035
		if _tex != null:
			# Sprite réel de la main pointeuse de Prison Empire Tycoon (APK décompilé).
			var tex_size := _tex.get_size()
			var scale_f := 84.0 / maxf(1.0, tex_size.y)
			# Rotation positive : l'index pointe vers le haut-gauche comme dans les captures PET.
			draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5 + 6.0 + bob), 0.38 + sin(_t * 4.8) * 0.05, Vector2(pulse * scale_f, pulse * scale_f))
			draw_texture_rect(_tex, Rect2(-tex_size * 0.5, tex_size), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var rot := -0.30 + sin(_t * 4.8) * 0.07
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5 + 6.0 + bob), rot, Vector2(pulse, pulse))
		var outline := PackedVector2Array([
			Vector2(-8.0, -38.0), Vector2(-8.0, -6.0), Vector2(-22.0, -3.0), Vector2(-36.0, 4.0),
			Vector2(-41.0, 18.0), Vector2(-36.0, 34.0), Vector2(-21.0, 44.0), Vector2(4.0, 46.0),
			Vector2(25.0, 43.0), Vector2(39.0, 34.0), Vector2(44.0, 20.0), Vector2(40.0, 6.0),
			Vector2(27.0, -3.0), Vector2(9.0, -8.0), Vector2(8.0, -38.0),
		])
		var white := Color.WHITE
		var blue := Color(0.20, 0.56, 0.98)
		draw_circle(Vector2(0.0, -42.0), 12.0, white)
		draw_polyline(outline, white, 11.0, true)
		draw_colored_polygon(outline, blue)
		draw_circle(Vector2(0.0, -42.0), 8.5, blue)
		# Ombre sur le bas de la paume.
		draw_colored_polygon(PackedVector2Array([Vector2(-30.0, 20.0), Vector2(-12.0, 26.0), Vector2(14.0, 28.0), Vector2(36.0, 20.0), Vector2(38.0, 32.0), Vector2(22.0, 42.0), Vector2(-16.0, 41.0), Vector2(-32.0, 31.0)]), Color(0.13, 0.42, 0.88))
		# Doigts repliés et pouce.
		var line_col := Color(0.08, 0.32, 0.78)
		draw_line(Vector2(10.0, -4.0), Vector2(32.0, 6.0), line_col, 2.6, true)
		draw_line(Vector2(10.0, 8.0), Vector2(36.0, 18.0), line_col, 2.6, true)
		draw_line(Vector2(10.0, 20.0), Vector2(32.0, 30.0), line_col, 2.6, true)
		draw_line(Vector2(-10.0, -2.0), Vector2(-27.0, 10.0), line_col, 2.6, true)
		# Reflet sur l'index.
		draw_line(Vector2(-3.0, -34.0), Vector2(-3.0, -10.0), Color(0.62, 0.86, 1.0), 3.2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class RoomPreviewCanvas extends Control:
	## Aperçu d'une pièce verrouillée : fond bleu quadrillé (plan) + rendu 3D isolé de la pièce.
	const BG_COLOR := Color(0.055, 0.20, 0.46)
	const BORDER_COLOR := Color(0.28, 0.52, 0.92)
	const GRID_COLOR := Color(0.36, 0.62, 1.0, 0.34)
	var texture: Texture2D

	func _init() -> void:
		custom_minimum_size = Vector2(0, 244)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = BG_COLOR
		bg.border_color = BORDER_COLOR
		bg.set_border_width_all(1)
		bg.set_corner_radius_all(10)
		draw_style_box(bg, rect)
		var inset := 8.0
		var grid_col := GRID_COLOR
		var step := 22.0
		var gx := inset + step
		while gx < size.x - inset:
			draw_line(Vector2(gx, inset), Vector2(gx, size.y - inset), grid_col, 1.0)
			gx += step
		var gy := inset + step
		while gy < size.y - inset:
			draw_line(Vector2(inset, gy), Vector2(size.x - inset, gy), grid_col, 1.0)
			gy += step
		if texture != null:
			var ts := texture.get_size()
			if ts.x > 0.0 and ts.y > 0.0:
				var avail := Vector2(size.x - 14.0, size.y - 8.0)
				var sc := minf(avail.x / ts.x, avail.y / ts.y)
				var ds := ts * sc
				draw_texture_rect(texture, Rect2((size - ds) * 0.5, ds), false)
		else:
			draw_arc(size * 0.5, 26.0, 0.0, TAU, 32, Color(0.55, 0.75, 1.0, 0.7), 3.0, true)

var game: TycoonGame
var world: ShopWorld

var root: Control
var left_col: VBoxContainer
var help_popup: PanelContainer
var help_btn: Button
var home_btn: Button
var top_bar: PanelContainer
var header_actions: PanelContainer
var money_label: Label
var rep_label: Label
var level_label: Label
var level_caption: Label
var level_chip: PanelContainer
var level_tip: PanelContainer
var level_tip_label: Label
var _level_tip_zone: String = ""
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
var obj_renovation: Label
var obj_event: Label
var obj_review: Label
var obj_reward: Label
var obj_kicker: Label
var obj_count: Label
var obj_icon: HudGlyph
var obj_icon_tile: PanelContainer
var obj_ready_badge: PanelContainer
var stats_card: PanelContainer
var express_card: PanelContainer
var express_icon: HudGlyph
var express_title: Label
var express_desc: Label
var express_count: Label
var express_timer: Label
var express_bar: ProgressBar
var express_reward: Label
var workshop_card: PanelContainer
var workshop_icon: HudGlyph
var workshop_title: Label
var workshop_desc: Label
var workshop_count: Label
var workshop_timer: Label
var workshop_bar: ProgressBar
var workshop_reward: Label
var daily_popup: Control
var daily_tiles_box: GridContainer
var daily_streak_label: Label
var daily_claim_button: Button
var offline_popup: Control
var offline_body: VBoxContainer
var offline_claim_button: Button
var _bg_focus_saved: Dictionary = {}
var _boost_style_key: String = ""
var _daily_style_key: String = ""
var bottom_dock: HBoxContainer
var dock_buttons: Dictionary = {}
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
var room_icon: HudGlyph
var room_title: Label
var room_progress_bar: ProgressBar
var room_scroll: ScrollContainer
var room_body: VBoxContainer
var room_header: PanelContainer
var room_count_chip: PanelContainer
var room_count_label: Label
var room_count_glyph: HudGlyph
var room_tabs: Dictionary = {}
var room_buy_button: Button
var room_detail_card: PanelContainer
var tutorial_layer: Control
var tutorial_hand: PointingHand
var tutorial_hint: PanelContainer
var tutorial_label: Label
var tutorial_target: Control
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
var _room_selected_item: String = ""
var _speed_style_key: String = ""
var _objective_done_timer: float = 0.0
var _last_objective_cycle: int = -1
var _objective_style_done: bool = false
var _express_style_key: int = -1
var _workshop_style_key: int = -1
var _room_fit_token: int = 0
var _show_renov_detail: bool = false
var _pass_show_all_tiers: bool = false
var _show_locked_quality: bool = false
var _tutorial_active: bool = false
var _tutorial_step: String = ""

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
	_build_bottom_dock()
	# Toasts construits avant les panneaux : en portrait, le menu et le panneau de pièce
	# (pleine largeur) les recouvrent et restent cliquables sans interception.
	_build_toasts()
	_build_room_panel()
	_build_menu()
	_build_modals()
	_build_level_tip()
	_build_tutorial_overlay()
	game.toast_requested.connect(_on_toast)
	game.state_changed.connect(_on_state_changed)
	game.room_updated.connect(_on_room_updated)
	game.game_reset.connect(_on_game_reset)
	game.offline_report.connect(_on_offline_report)
	_refresh_all()
	_start_boutique_tutorial()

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

func _pet_icon_rect(key: String, fallback_kind: String, fallback_color: Color, height: float = 15.0, tint: Color = Color.WHITE) -> Control:
	## Icône réelle d'un sprite de Prison Empire Tycoon, avec repli HudGlyph si absente.
	var tex: Texture2D = APK.sprite_texture(key)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		tr.custom_minimum_size = Vector2(height * aspect, height)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.modulate = tint
		return tr
	return HudGlyph.new(fallback_kind, fallback_color, height)

func _pet_button_tex_key(kind: String) -> String:
	match kind:
		"red":
			return "prison_button_red"
		"armed":
			return "prison_button_gold"
		"disabled":
			return "prison_button_grey"
		"owned", "active":
			return "button_dark_blue"
	return "prison_button_green"

func _style_pet_button(btn: Button, kind: String, pad_x: float = 12.0, pad_y: float = 6.0) -> void:
	## Bouton d'action aux textures 9-slice réelles de Prison Empire Tycoon
	## (vert RECRUTER/CONSTRUIRE, rouge LICENCIER, or CONFIRMER, gris bloqué).
	var tex: Texture2D = APK.sprite_texture(_pet_button_tex_key(kind))
	if tex != null:
		var margin := 12.0 if tex.get_height() <= 40 else 16.0
		for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			if state == "focus":
				# Contour clair net par-dessus la texture pour le focus clavier.
				var ring := StyleBoxFlat.new()
				ring.bg_color = Color(0, 0, 0, 0)
				ring.border_color = C_PET_TEXT
				ring.set_border_width_all(3)
				ring.set_corner_radius_all(10)
				ring.expand_margin_left = 2.0
				ring.expand_margin_right = 2.0
				ring.expand_margin_top = 2.0
				ring.expand_margin_bottom = 2.0
				btn.add_theme_stylebox_override(state, ring)
				continue
			var sb := StyleBoxTexture.new()
			sb.texture = tex
			sb.texture_margin_left = margin
			sb.texture_margin_right = margin
			sb.texture_margin_top = margin
			sb.texture_margin_bottom = margin
			sb.content_margin_left = pad_x
			sb.content_margin_right = pad_x
			sb.content_margin_top = pad_y
			sb.content_margin_bottom = pad_y
			match state:
				"hover":
					sb.modulate_color = Color(1.07, 1.07, 1.07, 1.0)
				"pressed", "hover_pressed":
					sb.modulate_color = Color(0.86, 0.86, 0.86, 1.0)
				"disabled":
					sb.modulate_color = Color.WHITE if kind == "disabled" else Color(0.80, 0.82, 0.90, 0.95)
				_:
					sb.modulate_color = Color.WHITE
			btn.add_theme_stylebox_override(state, sb)
		return
	# Repli StyleBoxFlat si les sprites PET manquent.
	var bg := C_PET_GREEN
	var border := Color(0.49, 0.91, 0.52)
	match kind:
		"red":
			bg = C_PET_RED
			border = Color(1.0, 0.42, 0.44)
		"armed":
			bg = C_PET_ORANGE
			border = Color(1.0, 0.82, 0.55)
		"disabled":
			bg = Color(0.16, 0.25, 0.40)
			border = C_PET_BLUE_DARK
		"owned":
			bg = Color(0.11, 0.40, 0.20)
			border = C_PET_GREEN_LIGHT
		"active":
			bg = Color(0.11, 0.46, 0.25)
			border = C_PET_GREEN_LIGHT
	btn.add_theme_stylebox_override("normal", _btn_sb(bg, border, true, pad_x, pad_y, 10))
	btn.add_theme_stylebox_override("hover", _btn_sb(bg.lightened(0.10), border, true, pad_x, pad_y, 10))
	btn.add_theme_stylebox_override("pressed", _btn_sb(bg.darkened(0.14), border, true, pad_x, pad_y, 10))
	btn.add_theme_stylebox_override("focus", _btn_sb(bg.lightened(0.06), C_PET_TEXT, true, pad_x, pad_y, 10))
	btn.add_theme_stylebox_override("disabled", _btn_sb(bg, border, true, pad_x, pad_y, 10))
	btn.add_theme_stylebox_override("hover_pressed", _btn_sb(bg.darkened(0.10), border, true, pad_x, pad_y, 10))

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
	var bg := base.lerp(Color(tint.r * 0.40, tint.g * 0.40, tint.b * 0.44, 0.98), 0.62)
	var border := Color(tint.r, tint.g, tint.b, 0.85)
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
	# Format vertical : deux pastilles flottantes empilées (ressources au-dessus,
	# actions en dessous) pour tenir dans 720 px de large sans masquer la scène.
	top_bar = PanelContainer.new()
	top_bar.name = "TopBar"
	top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)
	_place(top_bar, Control.PRESET_TOP_WIDE, 10, 8, -10, 132)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_right", 0)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(margin)
	var row := VBoxContainer.new()
	row.name = "HeaderColumn"
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	# Pastille haute : ressources.
	var left_pill := PanelContainer.new()
	left_pill.name = "HeaderResources"
	left_pill.add_theme_stylebox_override("panel", _sb(C_BG, C_BORDER, 2, 18, 0.0, true))
	left_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	left_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(left_pill)
	var lmargin := MarginContainer.new()
	lmargin.add_theme_constant_override("margin_left", 12)
	lmargin.add_theme_constant_override("margin_right", 12)
	lmargin.add_theme_constant_override("margin_top", 5)
	lmargin.add_theme_constant_override("margin_bottom", 5)
	lmargin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_pill.add_child(lmargin)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lmargin.add_child(hb)
	var logo := PanelContainer.new()
	logo.custom_minimum_size = Vector2(36, 36)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.tooltip_text = "Electro Fix"
	logo.add_theme_stylebox_override("panel", _sb(C_ORANGE, C_WHITE_WARM, 2, 12, 6.0, false))
	hb.add_child(logo)
	logo.add_child(HudGlyph.new("bolt", C_ON_ACCENT, 19.0))
	# Argent
	money_label = _stat_block(hb, "ARGENT", C_GOLD, 104.0, "coin")
	# Réputation
	rep_label = _stat_block(hb, "RÉPUTATION", C_MINT, 52.0, "star")
	# Niveau + XP
	level_chip = _chip(C_CYAN, LEVEL_CHIP_PAD_X, 3.0)
	level_chip.name = "LevelChip"
	level_chip.custom_minimum_size.x = LEVEL_CHIP_MIN_WIDTH
	level_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	level_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	level_chip.mouse_entered.connect(_on_level_chip_entered)
	level_chip.mouse_exited.connect(_hide_level_tip)
	level_chip.gui_input.connect(_on_level_chip_input)
	hb.add_child(level_chip)
	var lvl_vb := VBoxContainer.new()
	lvl_vb.add_theme_constant_override("separation", 0)
	lvl_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_chip.add_child(lvl_vb)
	level_caption = _mk_label("NIVEAU · +0 % VITESSE", LEVEL_CAPTION_FONT_SIZE, C_CYAN_SOFT)
	lvl_vb.add_child(level_caption)
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 6)
	lvl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_vb.add_child(lvl_row)
	lvl_row.add_child(HudGlyph.new("level", C_GOLD, 14.0))
	level_label = _mk_label("1", 17, C_CYAN_SOFT)
	level_label.custom_minimum_size.x = 28.0
	level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_row.add_child(level_label)
	xp_bar = _mk_bar(C_CYAN, XP_BAR_HEIGHT)
	xp_bar.add_theme_stylebox_override("background", _sb(Color(0.035, 0.065, 0.12, 1.0), Color(0.38, 0.55, 0.74, 0.95), 1, 4, 0.0, false))
	xp_bar.add_theme_stylebox_override("fill", _sb(C_CYAN, C_CYAN_SOFT, 1, 4, 0.0, false))
	xp_bar.custom_minimum_size = Vector2(XP_BAR_WIDTH, XP_BAR_HEIGHT)
	xp_bar.max_value = float(TycoonGame.XP_PER_LEVEL)
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_row.add_child(xp_bar)
	# Clients
	clients_label = _stat_block(hb, "CLIENTS", C_CYAN_SOFT, 40.0, "people")
	clients_label.mouse_filter = Control.MOUSE_FILTER_PASS
	# Pastille basse : actions (vitesse, boost, cadeau, menu).
	var right_pill := PanelContainer.new()
	right_pill.name = "HeaderActions"
	right_pill.add_theme_stylebox_override("panel", _sb(C_BG, C_BORDER, 2, 18, 0.0, true))
	right_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	right_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	header_actions = right_pill
	row.add_child(right_pill)
	var rmargin := MarginContainer.new()
	rmargin.add_theme_constant_override("margin_left", 10)
	rmargin.add_theme_constant_override("margin_right", 10)
	rmargin.add_theme_constant_override("margin_top", 5)
	rmargin.add_theme_constant_override("margin_bottom", 5)
	rmargin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_pill.add_child(rmargin)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rmargin.add_child(actions)
	# Vitesse
	var speed_hb := HBoxContainer.new()
	speed_hb.add_theme_constant_override("separation", 4)
	speed_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speed_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(speed_hb)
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
	actions.add_child(boost_button)
	# Cadeau du jour (inspiration des récompenses de connexion quotidiennes)
	daily_button = Button.new()
	daily_button.name = "DailyButton"
	daily_button.text = "CADEAU"
	daily_button.custom_minimum_size = Vector2(94, 36)
	daily_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	daily_button.pressed.connect(_on_daily_pressed)
	actions.add_child(daily_button)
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
	actions.add_child(menu_button)
	_style_menu_button()

func _build_level_tip() -> void:
	level_tip = PanelContainer.new()
	level_tip.name = "LevelTip"
	level_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_tip.add_theme_stylebox_override("panel", _sb(C_PANEL, C_CYAN, 1, 12, 10.0, true))
	root.add_child(level_tip)
	level_tip_label = _mk_label("", 13, C_TEXT, true)
	level_tip_label.custom_minimum_size.x = LEVEL_TIP_TEXT_WIDTH
	level_tip_label.add_theme_constant_override("line_spacing", 2)
	level_tip.add_child(level_tip_label)
	level_tip.visible = false

func _place_level_tip() -> void:
	if level_tip == null or level_chip == null or top_bar == null:
		return
	var bar_rect := top_bar.get_global_rect()
	var view_w := root.size.x if root != null and root.size.x > 1.0 else 720.0
	# Largeur utile du panneau (marge interne, bordure) + marge droite de l'en-tête.
	var max_x := maxf(8.0, view_w - LEVEL_TIP_TEXT_WIDTH - 34.0)
	var tip_x := clampf(level_chip.get_global_rect().position.x, 8.0, max_x)
	level_tip.position = Vector2(tip_x, bar_rect.end.y + 6.0)

func _level_tip_zone_at(global_pos: Vector2) -> String:
	if xp_bar != null and xp_bar.get_global_rect().has_point(global_pos):
		return "xp"
	return "level"

func _show_level_tip(zone: String) -> void:
	if level_tip == null or level_tip_label == null:
		return
	var text := xp_bar.tooltip_text if zone == "xp" else level_label.tooltip_text
	if text == "":
		_hide_level_tip()
		return
	var text_changed := level_tip_label.text != text
	if level_tip.visible and _level_tip_zone == zone and not text_changed:
		return
	_level_tip_zone = zone
	if text_changed:
		level_tip_label.text = text
	_place_level_tip()
	level_tip.visible = true

func _hide_level_tip() -> void:
	_level_tip_zone = ""
	if level_tip != null:
		level_tip.visible = false

func _on_level_chip_entered() -> void:
	_show_level_tip("level")

func _on_level_chip_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var global_pos: Vector2 = level_chip.get_global_transform() * event.position
		_show_level_tip(_level_tip_zone_at(global_pos))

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
	left_col.add_theme_constant_override("separation", 6)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_col)
	_place(left_col, Control.PRESET_TOP_LEFT, 12, 140, 316, 140)
	# Cartes missions bleu nuit / vert et bandeau de stats (référence Prison Empire Tycoon 12/13).
	objective_card = PanelContainer.new()
	objective_card.name = "ObjectiveCard"
	objective_card.add_theme_stylebox_override("panel", _mission_sb(false))
	objective_card.mouse_filter = Control.MOUSE_FILTER_STOP
	left_col.add_child(objective_card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	obj_icon_tile = PanelContainer.new()
	obj_icon_tile.name = "ObjectiveIconTile"
	obj_icon_tile.custom_minimum_size = Vector2(30, 30)
	obj_icon_tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	obj_icon_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_icon_tile.add_theme_stylebox_override("panel", _sb(C_PET_BLUE_DARK, Color(0.56, 0.76, 1.0, 0.85), 2, 9, 5.0, false))
	head.add_child(obj_icon_tile)
	obj_icon = HudGlyph.new("tab_contracts", C_PET_GOLD, 18.0)
	obj_icon_tile.add_child(obj_icon)
	var head_text := VBoxContainer.new()
	head_text.add_theme_constant_override("separation", 0)
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(head_text)
	obj_kicker = _mk_label("OBJECTIF DU MOMENT", 10, C_PET_BLUE_SOFT)
	head_text.add_child(obj_kicker)
	obj_title_value = _mk_label("Réparer des appareils", 13, C_PET_TEXT, true)
	obj_title_value.clip_text = true
	obj_title_value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head_text.add_child(obj_title_value)
	var head_right := VBoxContainer.new()
	head_right.add_theme_constant_override("separation", 0)
	head_right.custom_minimum_size.x = 56.0
	head_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(head_right)
	obj_count = _mk_label("0 / 5", 15, C_PET_GOLD)
	obj_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head_right.add_child(obj_count)
	obj_timer = _mk_label("05:00", 10, C_PET_BLUE_SOFT)
	obj_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head_right.add_child(obj_timer)
	obj_progress = _mk_bar(C_PET_GREEN_LIGHT, 6.0)
	obj_progress.add_theme_stylebox_override("background", _sb(Color(0.055, 0.095, 0.17, 1.0), C_PET_BLUE_DARK, 1, 4, 0.0, false))
	obj_progress.add_theme_stylebox_override("fill", _sb(C_PET_GREEN_LIGHT, Color(0.56, 0.86, 0.42), 1, 4, 0.0, false))
	obj_progress.max_value = 5.0
	obj_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(obj_progress)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 4)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(foot)
	obj_reward = _mk_label("Récompense : +150 € · +20 rép.", 10, C_PET_GOLD)
	obj_reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obj_reward.clip_text = true
	foot.add_child(obj_reward)
	obj_ready_badge = PanelContainer.new()
	obj_ready_badge.name = "ObjectiveReadyBadge"
	obj_ready_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb := _sb(Color(0.07, 0.40, 0.13), Color(0.68, 0.97, 0.62), 1, 8, 0.0, false)
	badge_sb.content_margin_left = 7.0
	badge_sb.content_margin_right = 7.0
	badge_sb.content_margin_top = 2.0
	badge_sb.content_margin_bottom = 2.0
	obj_ready_badge.add_theme_stylebox_override("panel", badge_sb)
	obj_ready_badge.add_child(_mk_label("RÉCUPÉRÉ", 10, C_PET_TEXT))
	obj_ready_badge.visible = false
	foot.add_child(obj_ready_badge)
	var express := _make_mission_skeleton("ExpressMissionCard", "bolt")
	express_card = express["card"]
	express_icon = express["icon"]
	express_title = express["title"]
	express_desc = express["desc"]
	express_count = express["count"]
	express_timer = express["timer"]
	express_bar = express["bar"]
	express_reward = express["reward"]
	var shop_mission := _make_mission_skeleton("WorkshopMissionCard", "tab_shop")
	workshop_card = shop_mission["card"]
	workshop_icon = shop_mission["icon"]
	workshop_title = shop_mission["title"]
	workshop_desc = shop_mission["desc"]
	workshop_count = shop_mission["count"]
	workshop_timer = shop_mission["timer"]
	workshop_bar = shop_mission["bar"]
	workshop_reward = shop_mission["reward"]
	# Bandeau de statistiques compact sur une seule ligne (infobulle « STATS DE L'ATELIER »).
	stats_card = PanelContainer.new()
	stats_card.name = "StatsCard"
	stats_card.tooltip_text = "STATS DE L'ATELIER"
	stats_card.add_theme_stylebox_override("panel", _sb(C_PET_CARD, C_PET_BLUE_DARK, 1, 12, 5.0, false))
	stats_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(stats_card)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 2)
	svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_card.add_child(svb)
	var stat_row := HBoxContainer.new()
	stat_row.name = "StatsRow"
	stat_row.add_theme_constant_override("separation", 4)
	stat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svb.add_child(stat_row)
	obj_sat = _add_stat_line(stat_row, "Satisfaction")
	obj_quality = _add_stat_line(stat_row, "Qualité")
	obj_rating = _add_stat_line(stat_row, "Note moy.")
	obj_repairs = _add_stat_line(stat_row, "Réparations")
	obj_renovation = _add_stat_line(stat_row, "Rénovation")
	obj_event = _mk_label("", 10, C_PET_GOLD, true)
	obj_event.visible = false
	svb.add_child(obj_event)
	obj_review = _mk_label("", 10, C_PET_BLUE_SOFT, true)
	obj_review.visible = false
	svb.add_child(obj_review)
	# Dock discret : aide repliable et recentrage, sans carte commandes permanente.
	var dock := HBoxContainer.new()
	dock.add_theme_constant_override("separation", 4)
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(dock)
	help_btn = Button.new()
	help_btn.name = "HelpButton"
	help_btn.text = "AIDE ?"
	help_btn.tooltip_text = "Afficher ou masquer les commandes"
	help_btn.custom_minimum_size = Vector2(84, 26)
	help_btn.pressed.connect(_toggle_help_popup)
	_style_button(help_btn, C_PANEL, C_CYAN_SOFT, C_BORDER, 10, 8, 4)
	dock.add_child(help_btn)
	home_btn = Button.new()
	home_btn.text = "VUE ATELIER"
	home_btn.tooltip_text = "Recentrer la caméra sur l'atelier"
	home_btn.custom_minimum_size = Vector2(106, 26)
	home_btn.pressed.connect(_on_home_pressed)
	_style_button(home_btn, C_NAVY_BTN, C_TEXT, C_BTN_BORDER, 10, 8, 4)
	dock.add_child(home_btn)
	help_popup = PanelContainer.new()
	help_popup.name = "HelpPopup"
	help_popup.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.10, 0.17, 0.96), C_BORDER, 2, 14, 10.0, true))
	help_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	help_popup.visible = false
	left_col.add_child(help_popup)
	var help_lbl := _mk_label("CLIC GAUCHE   Inspecter une pièce\nCLIC DROIT / ZQSD / FLÈCHES\nDéplacer la caméra\nMOLETTE   Zoomer\nÉCHAP   Fermer", 12, C_MUTED, true)
	help_lbl.add_theme_constant_override("line_spacing", 3)
	help_popup.add_child(help_lbl)

func _toggle_help_popup() -> void:
	if help_popup == null:
		return
	help_popup.visible = not help_popup.visible

func _add_stat_line(box: HBoxContainer, caption: String) -> Label:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(block)
	var cap := _mk_label(caption, 10, C_PET_BLUE_SOFT)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.clip_text = true
	block.add_child(cap)
	var val := _mk_label("—", 12, C_PET_TEXT)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	block.add_child(val)
	return val

func _mission_sb(done: bool, dim: bool = false) -> StyleBoxFlat:
	if done:
		return _sb(C_PET_GREEN, Color(0.68, 0.97, 0.60), 2, 12, 6.0, true)
	return _sb(C_PET_NAVY if not dim else C_PET_CARD, C_PET_BLUE if not dim else C_PET_BLUE_DARK, 2, 12, 6.0, true)

func _make_mission_skeleton(node_name: String, glyph_kind: String) -> Dictionary:
	## Carte mission secondaire bleu nuit (icône, titre, compteur, jauge, récompense).
	var card := PanelContainer.new()
	card.name = node_name
	card.add_theme_stylebox_override("panel", _mission_sb(false, true))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hb)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(24, 24)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", _sb(C_PET_DARK, Color(C_PET_BLUE.r, C_PET_BLUE.g, C_PET_BLUE.b, 0.55), 1, 7, 3.0, false))
	hb.add_child(tile)
	var icon := HudGlyph.new(glyph_kind, C_PET_GOLD, 14.0)
	tile.add_child(icon)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(tv)
	var title := _mk_label("", 11, C_PET_TEXT)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(title)
	var desc := _mk_label("", 10, C_PET_BLUE_SOFT)
	desc.clip_text = true
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(desc)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	rv.custom_minimum_size.x = 54.0
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(rv)
	var count := _mk_label("", 12, C_PET_GOLD)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(count)
	var timer := _mk_label("", 10, C_PET_BLUE_SOFT)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(timer)
	var bar := _mk_bar(C_PET_BLUE, 4.0)
	bar.add_theme_stylebox_override("background", _sb(Color(0.055, 0.095, 0.17, 1.0), C_PET_BLUE_DARK, 1, 2, 0.0, false))
	bar.add_theme_stylebox_override("fill", _sb(C_PET_BLUE, C_PET_TEXT, 1, 2, 0.0, false))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(bar)
	var reward := _mk_label("", 10, C_PET_GOLD)
	reward.clip_text = true
	vb.add_child(reward)
	return {"card": card, "icon": icon, "title": title, "desc": desc, "count": count, "timer": timer, "bar": bar, "reward": reward}

# ───────────────────────────── Dock d'action ─────────────────────────────

func _build_bottom_dock() -> void:
	## Deux grandes tuiles d'action mobiles ancrées en bas (inspiration des tycoons de
	## référence). Masqué quand un panneau plein écran occupe le bas de l'écran.
	bottom_dock = HBoxContainer.new()
	bottom_dock.name = "BottomDock"
	bottom_dock.add_theme_constant_override("separation", 10)
	bottom_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_dock)
	_place(bottom_dock, Control.PRESET_BOTTOM_WIDE, 14, -86, -14, -10)
	_add_dock_button("shop", "BOUTIQUE", "cart", C_DOCK_GOLD, C_DOCK_TEXT_DARK, "Ouvrir la boutique et les améliorations", _on_dock_shop_pressed)
	_add_dock_button("help", "AIDE", "help", C_DOCK_SAND, C_DOCK_TEXT_DARK, "Afficher ou masquer les commandes", _on_dock_help_pressed)
	_refresh_bottom_dock()

func _add_dock_button(id: String, label: String, glyph: String, base: Color, fg: Color, tip: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.name = "Dock_" + id
	btn.tooltip_text = tip
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 68)
	btn.pressed.connect(action)
	_style_dock_button(btn, base, fg)
	bottom_dock.add_child(btn)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8.0
	hb.offset_right = -8.0
	hb.offset_top = 4.0
	hb.offset_bottom = -4.0
	btn.add_child(hb)
	var glyph_node := HudGlyph.new(glyph, fg, 26.0)
	glyph_node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(glyph_node)
	var lbl := _mk_label(label, 14, fg)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(lbl)
	dock_buttons[id] = {"button": btn, "base": base, "fg": fg, "glyph": glyph_node, "label": lbl}
	return btn

func _dock_sb(bg: Color, border: Color, border_bottom: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = border_bottom
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb

func _style_dock_button(btn: Button, base: Color, fg: Color) -> void:
	var edge := base.lightened(0.38)
	btn.add_theme_stylebox_override("normal", _dock_sb(base, edge, 6))
	btn.add_theme_stylebox_override("hover", _dock_sb(base.lightened(0.10), edge.lightened(0.15), 6))
	btn.add_theme_stylebox_override("pressed", _dock_sb(base.darkened(0.12), edge, 3))
	btn.add_theme_stylebox_override("focus", _dock_sb(base, C_WHITE_WARM, 6))
	btn.add_theme_stylebox_override("disabled", _dock_sb(Color(0.25, 0.28, 0.34), Color(0.4, 0.44, 0.5), 4))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)

func _bottom_dock_should_show() -> bool:
	if menu_open:
		return false
	if room_panel != null and room_panel.visible:
		return false
	if daily_popup != null and daily_popup.visible:
		return false
	if offline_popup != null and offline_popup.visible:
		return false
	return true

func _refresh_bottom_dock() -> void:
	if bottom_dock == null:
		return
	bottom_dock.visible = _bottom_dock_should_show()

func _on_dock_shop_pressed() -> void:
	if game == null:
		return
	hide_tutorial_pointer()
	_set_menu_open(true)
	_switch_tab("shop")

func _on_dock_help_pressed() -> void:
	hide_tutorial_pointer()
	if help_popup != null and help_popup.visible:
		help_popup.visible = false
	else:
		if menu_open:
			_set_menu_open(false)
		if room_panel != null and room_panel.visible:
			_close_room_panel()
		_toggle_help_popup()
	_refresh_bottom_dock()

# ───────────────────────────── Panneau de pièce ─────────────────────────────

func _build_room_panel() -> void:
	room_panel = PanelContainer.new()
	room_panel.name = "RoomPanel"
	room_panel.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_PET_BLUE, 3, 18, 8.0, true))
	room_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(room_panel)
	# Panneau en feuille basse pleine largeur, comme la fiche « CELLULE 101 » de PET.
	_place(room_panel, Control.PRESET_BOTTOM_WIDE, 12, -532, -12, -12)
	room_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	room_panel.add_child(vb)
	# Bandeau bleu style PET (« CANTINE ») : icône, nom de la pièce, compteur, bouton X, barre orange dessous.
	room_header = PanelContainer.new()
	room_header.name = "RoomHeader"
	room_header.add_theme_stylebox_override("panel", _sb(C_PET_BLUE, Color(0.68, 0.86, 1.0), 2, 12, 6.0, false))
	room_header.mouse_filter = Control.MOUSE_FILTER_STOP
	vb.add_child(room_header)
	var header_vb := VBoxContainer.new()
	header_vb.add_theme_constant_override("separation", 4)
	header_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_header.add_child(header_vb)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_vb.add_child(header)
	room_icon = HudGlyph.new("room_default", C_PET_TEXT, 24.0)
	room_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(room_icon)
	room_title = _mk_label("Pièce", 19, C_PET_TEXT)
	room_title.clip_text = true
	room_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(room_title)
	room_count_chip = PanelContainer.new()
	room_count_chip.name = "RoomCountChip"
	room_count_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	room_count_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_count_chip.add_theme_stylebox_override("panel", _pet_pill(C_PET_NAVY, C_PET_DARK))
	header.add_child(room_count_chip)
	var cc_hb := HBoxContainer.new()
	cc_hb.add_theme_constant_override("separation", 5)
	cc_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_count_chip.add_child(cc_hb)
	room_count_glyph = HudGlyph.new("tab_contracts", C_PET_GOLD, 15.0)
	cc_hb.add_child(room_count_glyph)
	room_count_label = _mk_label("0 / 0", 13, C_PET_GOLD)
	cc_hb.add_child(room_count_label)
	var close_b := Button.new()
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(34, 34)
	close_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.tooltip_text = "Fermer le panneau (Échap)"
	_style_button(close_b, Color(0.08, 0.18, 0.36, 0.75), C_PET_TEXT, Color(0.72, 0.88, 1.0, 0.9), 13, 8, 2)
	close_b.pressed.connect(_close_room_panel)
	header.add_child(close_b)
	# Barre orange de la pièce : niveaux des modules / plafond, pleine quand la pièce est pleinement améliorée.
	room_progress_bar = ProgressBar.new()
	room_progress_bar.name = "RoomProgressBar"
	room_progress_bar.custom_minimum_size = Vector2(0, 8)
	room_progress_bar.show_percentage = false
	room_progress_bar.min_value = 0.0
	room_progress_bar.max_value = 1.0
	room_progress_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = C_PET_DARK
	pbg.set_corner_radius_all(4)
	pbg.content_margin_top = 0.0
	pbg.content_margin_bottom = 0.0
	var pfill := StyleBoxFlat.new()
	pfill.bg_color = C_PET_ORANGE
	pfill.set_corner_radius_all(4)
	room_progress_bar.add_theme_stylebox_override("background", pbg)
	room_progress_bar.add_theme_stylebox_override("fill", pfill)
	room_progress_bar.visible = false
	header_vb.add_child(room_progress_bar)
	room_scroll = ScrollContainer.new()
	room_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(room_scroll)
	room_body = VBoxContainer.new()
	room_body.add_theme_constant_override("separation", 6)
	room_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_scroll.add_child(room_body)

func _pet_pill(bg: Color, border: Color, pad_x: float = 8.0, pad_y: float = 4.0) -> StyleBoxFlat:
	var sb := _sb(bg, border, 2, 10, 0.0, false)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

# ───────────────────────────── Menu améliorations ─────────────────────────────

func _build_menu() -> void:
	menu_panel = PanelContainer.new()
	menu_panel.name = "MenuPanel"
	menu_panel.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_PET_BLUE, 3, 18, 8.0, true))
	menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(menu_panel)
	_place(menu_panel, Control.PRESET_FULL_RECT, 12, 142, -12, -12)
	menu_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	menu_panel.add_child(vb)
	# Bandeau bleu clair style PET : titre, argent dans une pastille bleu nuit, bouton X.
	var header_panel := PanelContainer.new()
	header_panel.name = "MenuHeader"
	header_panel.add_theme_stylebox_override("panel", _sb(C_PET_BLUE, Color(0.68, 0.86, 1.0), 2, 12, 6.0, false))
	vb.add_child(header_panel)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 7)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_panel.add_child(header)
	header.add_child(HudGlyph.new("tab_shop", C_PET_TEXT, 20.0))
	var title := _mk_label("AMÉLIORATIONS", 17, C_PET_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	var money_chip := PanelContainer.new()
	money_chip.add_theme_stylebox_override("panel", _pet_pill(C_PET_NAVY, C_PET_DARK, 8.0, 3.0))
	money_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(money_chip)
	var mhb := HBoxContainer.new()
	mhb.add_theme_constant_override("separation", 6)
	mhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_chip.add_child(mhb)
	mhb.add_child(_pet_icon_rect("prison_money", "coin", C_PET_GOLD, 15.0))
	menu_money_label = _mk_label("0 €", 13, C_PET_GOLD)
	mhb.add_child(menu_money_label)
	var close_b := Button.new()
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(30, 28)
	close_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.tooltip_text = "Fermer le menu (Échap)"
	_style_button(close_b, Color(0.08, 0.18, 0.36, 0.75), C_PET_TEXT, Color(0.72, 0.88, 1.0, 0.9), 12, 7, 1)
	close_b.pressed.connect(_close_menu)
	header.add_child(close_b)
	# Grille à 4 colonnes : les 3 onglets de la 2e rangée restent alignés sur la 1re.
	var tabs_grid := GridContainer.new()
	tabs_grid.name = "TabsGrid"
	tabs_grid.columns = 4
	tabs_grid.add_theme_constant_override("h_separation", 4)
	tabs_grid.add_theme_constant_override("v_separation", 3)
	vb.add_child(tabs_grid)
	for i in TABS.size():
		var tab_def: Array = TABS[i]
		var btn := Button.new()
		btn.text = str(tab_def[1])
		btn.custom_minimum_size = Vector2(0, 30)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_switch_tab.bind(str(tab_def[0])))
		tabs_grid.add_child(btn)
		tab_buttons[str(tab_def[0])] = btn
	_refresh_tab_styles()
	menu_scroll = ScrollContainer.new()
	menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(menu_scroll)
	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 5)
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(rows_box)
	# Barre de confirmation en deux temps (VERT = confirmer, ROUGE = action dangereuse).
	confirm_panel = PanelContainer.new()
	confirm_panel.name = "ConfirmPanel"
	confirm_panel.add_theme_stylebox_override("panel", _sb(C_PET_CARD, C_PET_BLUE, 2, 12, 8.0, true))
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
	confirm_title = _mk_label("Confirmer", 12, C_PET_TEXT)
	confirm_title.clip_text = true
	confirm_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ctv.add_child(confirm_title)
	confirm_price = _mk_label("", 11, C_PET_GOLD)
	ctv.add_child(confirm_price)
	var cancel_btn := Button.new()
	cancel_btn.text = "ANNULER"
	cancel_btn.custom_minimum_size = Vector2(86, 34)
	cancel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_btn.tooltip_text = "Annuler l'action sélectionnée"
	cancel_btn.pressed.connect(_cancel_armed)
	_style_button(cancel_btn, C_PET_NAVY, C_PET_BLUE_SOFT, C_PET_BLUE_DARK, 11, 8, 5)
	chb.add_child(cancel_btn)
	confirm_ok = Button.new()
	confirm_ok.text = "CONFIRMER"
	confirm_ok.custom_minimum_size = Vector2(106, 34)
	confirm_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	confirm_ok.tooltip_text = "Confirmer l'action sélectionnée"
	confirm_ok.pressed.connect(_confirm_armed)
	_style_button(confirm_ok, C_PET_GREEN, C_PET_TEXT, Color(0.66, 0.95, 0.62), 11, 8, 7)
	chb.add_child(confirm_ok)

func _refresh_tab_styles() -> void:
	for tab in tab_buttons.keys():
		var b: Button = tab_buttons[tab]
		var on: bool = tab == active_tab
		_style_button(b, C_PET_BLUE if on else C_PET_CARD, C_PET_TEXT if on else C_PET_BLUE_SOFT, Color(0.86, 0.95, 1.0) if on else C_PET_BLUE_DARK, 10, 4, 5)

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

func _toggle_renov_detail() -> void:
	_show_renov_detail = not _show_renov_detail
	_rebuild_menu_rows(true)

func _toggle_pass_tiers() -> void:
	_pass_show_all_tiers = not _pass_show_all_tiers
	_rebuild_menu_rows(true)

func _toggle_locked_quality() -> void:
	_show_locked_quality = not _show_locked_quality
	_rebuild_menu_rows(true)

func _menu_row_visible(row: Dictionary) -> bool:
	## Contrat unique de repli des lignes de menu (rénovation, paliers futurs, contrôles verrouillés).
	if str(row.get("collapse", "")) == "renov_detail":
		return _show_renov_detail
	if active_tab == "contracts":
		if str(row.get("pass_state", "")) == "upcoming":
			return _pass_show_all_tiers
		if ["locked", "waiting"].has(str(row.get("pet_quality", ""))):
			return _show_locked_quality
	return true

func _rebuild_menu_rows(keep_scroll: bool = true) -> void:
	if rows_box == null or game == null:
		return
	var sv := menu_scroll.scroll_vertical if (keep_scroll and menu_scroll != null) else 0
	var focus_row := _focused_row_name()
	_clear_children(rows_box)
	for row in game.get_menu_rows(active_tab):
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var before := rows_box.get_child_count()
		_build_row(row)
		# Chaque ligne construite ajoute exactement un enfant : on applique le repli à cet enfant.
		if rows_box.get_child_count() == before + 1:
			var child := rows_box.get_child(before) as CanvasItem
			if child != null:
				child.visible = _menu_row_visible(row)
	if keep_scroll and menu_scroll != null:
		menu_scroll.set_deferred("scroll_vertical", sv)
	elif menu_scroll != null:
		menu_scroll.scroll_vertical = 0
		menu_scroll.set_deferred("scroll_vertical", 0)
	# Conserve le focus clavier sur la même ligne ou le même bouton de repli après reconstruction.
	if focus_row != "":
		var focus_node: Node = rows_box.get_node_or_null(focus_row)
		if focus_node == null:
			focus_node = rows_box.find_child(focus_row, true, false)
		var focus_btn := _first_button_in(focus_node)
		if focus_btn != null and not focus_btn.disabled:
			focus_btn.grab_focus()
	_menu_dirty = false

func _focused_row_name() -> String:
	if not is_inside_tree():
		return ""
	var n: Node = get_viewport().gui_get_focus_owner()
	while n != null and n != rows_box:
		if n is Control and (str(n.name).begins_with("Row_") or ["PassToggleBtn", "RenovDetailToggle", "QualityLockedToggle"].has(str(n.name))):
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
		if bool(row.get("pet_quality_header", false)):
			_build_quality_section_band(str(row.get("title", "")), str(row.get("quality_header_badge", "")))
			return
		if row.has("pet_pass_header"):
			_build_pass_section_band(str(row.get("title", "")), str(row.get("pet_pass_header", "")))
			return
		if active_tab == "employees":
			var band := PanelContainer.new()
			band.add_theme_stylebox_override("panel", _sb(C_PET_BLUE, Color(0.68, 0.86, 1.0), 2, 10, 6.0, false))
			band.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rows_box.add_child(band)
			var bhb := HBoxContainer.new()
			bhb.add_theme_constant_override("separation", 6)
			bhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			band.add_child(bhb)
			bhb.add_child(HudGlyph.new("tab_employees", C_PET_TEXT, 16.0))
			var bl := _mk_label(str(row.get("title", "")), 13, C_PET_TEXT)
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bhb.add_child(bl)
			return
		var sec := _mk_label(str(row.get("title", "")), 11, C_GOLD)
		sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows_box.add_child(sec)
		return
	if kind == "info":
		if row.has("pet_quality_info"):
			_build_quality_info_row(row)
			return
		if bool(row.get("renov_plan", false)):
			_build_renov_plan_row(row)
			return
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.13, 0.21, 0.78), Color(0.17, 0.27, 0.40), 1, 10, 6.0, false))
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		rows_box.add_child(p)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		p.add_child(vb)
		vb.add_child(_mk_label(str(row.get("title", "")), 13, C_PET_TEXT, true))
		vb.add_child(_mk_label(str(row.get("subtitle", "")), 11, C_PET_BLUE_SOFT, true))
		return
	if kind == "quality_overview":
		_build_quality_overview(row)
		return
	if kind != "row":
		return
	if row.has("pet_quality"):
		_build_quality_card(row)
		return
	if bool(row.get("pass_status", false)):
		_build_pass_status_card(row)
		return
	if _is_employee_card_key(str(row.get("key", ""))):
		_build_employee_card(row)
		return
	var state := str(row.get("state", "action"))
	if state == "locked":
		_build_locked_row(row)
	else:
		_build_action_row(row)

func _build_renov_plan_row(row: Dictionary) -> void:
	## Résumé global de rénovation dans BOUTIQUE, avec repli du détail par niveau et par pièce.
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.13, 0.21, 0.78), Color(0.17, 0.27, 0.40), 1, 10, 6.0, false))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	rows_box.add_child(p)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	vb.add_child(_mk_label(str(row.get("title", "")), 13, C_PET_TEXT, true))
	vb.add_child(_mk_label(str(row.get("subtitle", "")), 11, C_PET_BLUE_SOFT, true))
	var toggle := Button.new()
	toggle.name = "RenovDetailToggle"
	toggle.text = "Réduire" if _show_renov_detail else "Détail"
	toggle.focus_mode = Control.FOCUS_ALL
	toggle.custom_minimum_size = Vector2(72, 28)
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toggle.tooltip_text = "Afficher ou masquer le détail par niveau de boutique et par pièce."
	_style_button(toggle, C_PET_BLUE_DARK, C_PET_TEXT, C_PET_BLUE, 11, 8, 4)
	toggle.pressed.connect(_toggle_renov_detail)
	hb.add_child(toggle)

func _is_employee_card_key(key: String) -> bool:
	if active_tab != "employees":
		return false
	if key == "tech_hire" or key == "cashier_hire":
		return true
	for prefix in ["tech_promo_", "tech_level_", "tech_fire_", "tech_max_", "cashier_promo_", "cashier_level_", "cashier_fire_", "cashier_max_"]:
		if key.begins_with(prefix):
			return true
	return false

func _employee_role_type(key: String) -> String:
	return "cashier" if key.begins_with("cashier_") else "technician"

func _employee_counts(role_type: String) -> Array:
	if role_type == "cashier":
		return [game.hired_cashier_count(), game.max_cashiers()]
	return [game.hired_tech_count(), mini(game.max_technicians(), game.c.bench_slots.size())]

func _employee_total_wage(role_type: String) -> float:
	var total := 0.0
	var list: Array = game.cashier_employees() if role_type == "cashier" else game.tech_employees()
	for e in list:
		total += float(e.daily_wage)
	return total

func _employee_wage_from_row(row: Dictionary) -> String:
	if row.has("wage"):
		return game.fmt_money(float(row.wage))
	var sub := str(row.get("subtitle", ""))
	var start := sub.find("Salaire ")
	if start >= 0:
		var rest := sub.substr(start + 7)
		var end := rest.find("/min")
		if end > 0:
			return rest.substr(0, end)
	return ""

func _employee_button_fg(kind: String) -> Color:
	match kind:
		"armed":
			return C_ON_ACCENT
		"disabled":
			return Color(0.93, 0.95, 1.0)
		_:
			return C_PET_TEXT

func _style_employee_button(btn: Button, kind: String) -> void:
	_style_pet_button(btn, kind, 8.0, 4.0)

func _build_employee_card(row: Dictionary) -> void:
	## Carte employé style Prison Empire Tycoon (écran 18) : portrait, titre doré, description,
	## bouton vert chiffré, effectif et salaires négatifs en rouge avec triangle d'alerte.
	var key := str(row.get("key", ""))
	var state := str(row.get("state", "action"))
	var title := str(row.get("title", ""))
	var subtitle := str(row.get("subtitle", ""))
	var price := str(row.get("price", ""))
	var button_text := str(row.get("button", "OK"))
	var can_act := bool(row.get("can_act", false)) and state != "locked"
	var reason := str(row.get("reason", ""))
	var active := bool(row.get("active", false))
	var danger := bool(row.get("danger", false))
	var no_autosave := bool(row.get("no_autosave", false))
	var act: Callable = row.get("action", Callable())
	var status := str(row.get("status", ""))
	var role_type := str(row.get("emp_category", _employee_role_type(key)))
	var counts := _employee_counts(role_type)
	if row.has("hired") and row.has("cap"):
		counts = [int(row.get("hired", counts[0])), int(row.get("cap", counts[1]))]
	var hired := int(counts[0])
	var cap := int(counts[1])
	var wage_txt := _employee_wage_from_row(row)
	var card := PanelContainer.new()
	card.name = "Row_" + key
	var armed_row := confirm_key == key
	card.add_theme_stylebox_override("panel", _sb(C_PET_NAVY, C_PET_ORANGE if armed_row else C_PET_BLUE_DARK, 2, 12, 7.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if state != "locked":
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_act else Control.CURSOR_ARROW
		card.gui_input.connect(_on_row_body_input.bind(key, act, no_autosave, danger, title, price, button_text, can_act))
	rows_box.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)
	var avatar := PanelContainer.new()
	avatar.name = "Avatar"
	# Portrait 3D réel de Prison Empire Tycoon : gardien pour technicien, agent en vert pour caissier.
	var portrait_key := "prison_guard" if role_type == "technician" else "prison_janitor"
	var portrait_tex: Texture2D = APK.sprite_texture(portrait_key)
	avatar.custom_minimum_size = Vector2(52, 58) if portrait_tex != null else Vector2(46, 46)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var avatar_bg := C_PET_PORTRAIT_TECH if role_type == "technician" else C_PET_PORTRAIT_CASHIER
	avatar.add_theme_stylebox_override("panel", _sb(avatar_bg, C_PET_BLUE, 2, 10, 2.0, false))
	hb.add_child(avatar)
	if portrait_tex != null:
		var portrait := TextureRect.new()
		portrait.name = "Portrait"
		portrait.texture = portrait_tex
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avatar.add_child(portrait)
	else:
		var avatar_glyph := HudGlyph.new("people", C_PET_TEXT, 32.0)
		avatar_glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		avatar.add_child(avatar_glyph)
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 1)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(center)
	var title_lbl := _mk_label(title.to_upper(), 13, C_PET_GOLD, true)
	title_lbl.name = "Title"
	center.add_child(title_lbl)
	center.add_child(_mk_label(subtitle, 11, C_PET_BLUE_SOFT, true))
	if not can_act and reason != "":
		var reason_row := HBoxContainer.new()
		reason_row.add_theme_constant_override("separation", 5)
		reason_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(reason_row)
		reason_row.add_child(HudGlyph.new("warning", C_PET_RED_VIF, 13.0))
		var rl := _mk_label(reason, 11, C_PET_RED_VIF, true)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reason_row.add_child(rl)
	var alert_row := HBoxContainer.new()
	alert_row.name = "AlertRow"
	alert_row.add_theme_constant_override("separation", 5)
	alert_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(alert_row)
	var alert_on := state == "locked" or hired < cap or not can_act
	var alert_col := C_PET_RED_VIF if alert_on else C_PET_GREEN_LIGHT
	alert_row.add_child(_pet_icon_rect("prison_people", "people", alert_col, 14.0, alert_col))
	var eff_lbl := _mk_label("%d/%d" % [hired, cap], 12, alert_col)
	eff_lbl.name = "EffectifLabel"
	alert_row.add_child(eff_lbl)
	var tri := HudGlyph.new("warning", C_PET_RED_VIF, 14.0)
	tri.name = "AlertTriangle"
	tri.visible = alert_on
	alert_row.add_child(tri)
	if wage_txt != "":
		alert_row.add_child(_pet_icon_rect("prison_money", "coin", C_PET_RED_VIF, 14.0))
		var wage_lbl := _mk_label("-%s/min" % wage_txt, 11, C_PET_RED_VIF)
		wage_lbl.name = "WageLabel"
		alert_row.add_child(wage_lbl)
	var total := _employee_total_wage(role_type)
	var total_lbl := _mk_label(("TOTAL : -%s/min" % game.fmt_money(total)) if total > 0.0 else "TOTAL : 0 €/min", 11, C_PET_RED_VIF)
	total_lbl.name = "TotalLabel"
	total_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	total_lbl.clip_text = true
	alert_row.add_child(total_lbl)
	# Gros bouton à droite : vert chiffré (action) ou rouge (licenciement).
	var btn := Button.new()
	btn.name = "EmployeeButton"
	btn.custom_minimum_size = Vector2(112, 50)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_ALL
	var action_txt := button_text
	var btn_kind := "green"
	if state == "locked":
		action_txt = status.to_upper() if status != "" else "BLOQUÉ"
		btn_kind = "disabled"
	elif danger:
		btn_kind = "red"
	elif active:
		btn_kind = "active"
	elif not can_act:
		btn_kind = "disabled"
	if armed_row:
		action_txt = "CONFIRMER"
		btn_kind = "armed"
	btn.disabled = (state == "locked") or (not can_act)
	btn.tooltip_text = reason if (not can_act and reason != "") else title
	_style_employee_button(btn, btn_kind)
	hb.add_child(btn)
	var bvb := VBoxContainer.new()
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvb.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_theme_constant_override("separation", 2)
	bvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Le bas de la texture PET porte une lèvre plus sombre : on remonte le texte.
	bvb.offset_bottom = -4.0
	btn.add_child(bvb)
	var action_lbl := _mk_label(action_txt, 12, _employee_button_fg(btn_kind))
	action_lbl.name = "ActionLabel"
	action_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bvb.add_child(action_lbl)
	if price != "" and state != "locked":
		var prow := HBoxContainer.new()
		prow.alignment = BoxContainer.ALIGNMENT_CENTER
		prow.add_theme_constant_override("separation", 4)
		prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(prow)
		prow.add_child(_pet_icon_rect("prison_money", "coin", _employee_button_fg(btn_kind), 14.0))
		var pl := _mk_label(price, 12, _employee_button_fg(btn_kind))
		pl.name = "PriceLabel"
		pl.clip_text = true
		prow.add_child(pl)
	if state != "locked":
		btn.pressed.connect(_on_row_pressed.bind(key, act, no_autosave, danger, title, price, button_text))

func _status_color(status: String) -> Color:
	match status:
		"En cours":
			return C_GOLD
		"Récupéré":
			return C_MINT
		"À venir":
			return C_PET_BLUE_SOFT
		"Prêt", "Permanent":
			return C_MINT
		"Échoué":
			return C_DANGER
		"Validée", "Possédé", "Installée", "Terminée":
			return C_MINT
		"Niveau max":
			return C_CYAN_SOFT
		_:
			return C_MUTED

func _tab_icon() -> Array:
	return TAB_ICONS.get(active_tab, ["gear", C_MUTED])

func _row_icon_tile(dim: bool = false, glyph_override: String = "", accent_override = null) -> PanelContainer:
	var def := _tab_icon()
	var accent: Color = def[1]
	if accent_override != null:
		accent = accent_override
	var glyph_kind := glyph_override if glyph_override != "" else str(def[0])
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(32, 32)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tile_tex: Texture2D = APK.sprite_texture("button_dark_blue")
	if tile_tex != null:
		# Fond de bouton bleu nuit arrondi extrait de Prison Empire Tycoon.
		var sb := StyleBoxTexture.new()
		sb.texture = tile_tex
		sb.texture_margin_left = 12.0
		sb.texture_margin_right = 12.0
		sb.texture_margin_top = 12.0
		sb.texture_margin_bottom = 12.0
		sb.content_margin_left = 2.0
		sb.content_margin_right = 2.0
		sb.content_margin_top = 2.0
		sb.content_margin_bottom = 2.0
		sb.modulate_color = Color(0.62, 0.68, 0.78, 0.9) if dim else Color.WHITE
		p.add_theme_stylebox_override("panel", sb)
	else:
		var bg := Color(0.09, 0.13, 0.22, 0.95) if dim else Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.34, 0.96)
		var border := Color(0.17, 0.27, 0.40, 0.95) if dim else Color(accent.r, accent.g, accent.b, 0.65)
		p.add_theme_stylebox_override("panel", _sb(bg, border, 2, 8, 5.0, false))
	p.add_child(HudGlyph.new(glyph_kind, C_MUTED.darkened(0.1) if dim else accent, 18.0))
	return p

func _quality_tile_state_text(state: String, item: Dictionary) -> String:
	match state:
		"labeled":
			return "Label acquis : %s" % str(item.get("label_name", ""))
		"active":
			return "Contrôle en cours"
		"available":
			return "Disponible"
		"waiting":
			return "En attente"
		_:
			return "Verrouillé"

func _quality_icon_tile(icon_kind: String, bg: Color, border: Color, glyph_color: Color, side: float = 40.0) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = "QualityIconTile"
	tile.custom_minimum_size = Vector2(side, side)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", _sb(bg, border, 2, 10, 4.0, false))
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(cc)
	cc.add_child(HudGlyph.new(icon_kind, glyph_color, side * 0.56))
	return tile

func _build_quality_section_band(title: String, badge: String) -> void:
	## Bandeau bleu PET « CONSTRUIRE 0/1 » : icône, titre et pastille de progression.
	var band := PanelContainer.new()
	band.name = "QualitySectionBand"
	band.add_theme_stylebox_override("panel", _sb(C_PET_BLUE, Color(0.72, 0.89, 1.0), 2, 10, 6.0, false))
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows_box.add_child(band)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(hb)
	hb.add_child(_quality_icon_tile("tab_contracts", C_PET_BLUE_DARK, Color(0.60, 0.82, 1.0), C_PET_TEXT, 28.0))
	var lbl := _mk_label(title, 12, C_PET_TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	hb.add_child(lbl)
	var pill := PanelContainer.new()
	pill.name = "QualityHeaderBadge"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _pet_pill(C_PET_NAVY, C_PET_DARK, 7.0, 2.0))
	hb.add_child(pill)
	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 4)
	phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(phb)
	phb.add_child(HudGlyph.new("check", C_PET_GOLD, 12.0))
	phb.add_child(_mk_label(badge, 12, C_PET_GOLD))

func _build_quality_overview(row: Dictionary) -> void:
	## Frise de 3 tuiles carrées façon PET : label acquis, contrôle actif, verrouillé.
	var raw_items = row.get("items", [])
	if typeof(raw_items) != TYPE_ARRAY or (raw_items as Array).is_empty():
		return
	var overview_wrap := VBoxContainer.new()
	overview_wrap.name = "QualityOverview"
	overview_wrap.add_theme_constant_override("separation", 3)
	overview_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows_box.add_child(overview_wrap)
	var box := HBoxContainer.new()
	box.name = "QualityTrack"
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview_wrap.add_child(box)
	var folded_count := 0
	for raw_item in raw_items:
		if typeof(raw_item) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = raw_item
		var state := str(item.get("state", "locked"))
		if state == "locked" or state == "waiting":
			folded_count += 1
		var wrap := Control.new()
		wrap.name = "QualityTile_" + str(item.get("id", ""))
		wrap.custom_minimum_size = Vector2(0, 48)
		wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.tooltip_text = "%s — %s" % [str(item.get("name", "")), _quality_tile_state_text(state, item)]
		box.add_child(wrap)
		var tile := PanelContainer.new()
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tile_bg := C_PET_TAB_LOCKED
		var tile_border := C_PET_BLUE_DARK
		var glyph_col := Color(0.45, 0.58, 0.75)
		var badge_txt := "–"
		var badge_bg := Color(0.12, 0.20, 0.34)
		var badge_fg := Color(0.60, 0.74, 0.90)
		var badge_border := C_PET_BLUE_DARK
		match state:
			"labeled":
				tile_bg = C_PET_TILE_LIGHT
				tile_border = Color(0.95, 0.99, 1.0)
				glyph_col = C_PET_TILE_ICON
				badge_txt = "✓"
				badge_bg = C_PET_GREEN
				badge_fg = C_PET_TEXT
				badge_border = C_PET_GREEN_LIGHT
			"active":
				tile_bg = C_PET_BLUE
				tile_border = Color(0.96, 0.99, 1.0)
				glyph_col = C_PET_TEXT
				badge_txt = "!"
				badge_bg = C_PET_ORANGE
				badge_fg = C_PET_TEXT
				badge_border = Color(1.0, 0.80, 0.50)
			"available":
				tile_bg = C_PET_TAB_OWNED
				tile_border = Color(0.62, 0.81, 1.0)
				glyph_col = C_PET_TEXT
				badge_txt = "+"
				badge_bg = C_PET_ORANGE
				badge_fg = C_PET_TEXT
				badge_border = Color(1.0, 0.80, 0.50)
			"waiting":
				badge_txt = "…"
		tile.add_theme_stylebox_override("panel", _sb(tile_bg, tile_border, 3 if state == "active" else 2, 12, 4.0, false))
		wrap.add_child(tile)
		var cc := CenterContainer.new()
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(cc)
		cc.add_child(HudGlyph.new(str(item.get("icon", "tab_contracts")), glyph_col, 24.0))
		if state == "locked":
			var lock_icon := HudGlyph.new("lock", Color(0.70, 0.84, 1.0, 0.95), 13.0)
			lock_icon.name = "QualityTrackLock"
			lock_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			lock_icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
			lock_icon.offset_left = 5.0
			lock_icon.offset_top = 5.0
			lock_icon.offset_right = 20.0
			lock_icon.offset_bottom = 20.0
			wrap.add_child(lock_icon)
		var badge := PanelContainer.new()
		badge.name = "QualityTrackBadge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_sb := _sb(badge_bg, badge_border, 1, 6, 0.0, false)
		badge_sb.content_margin_left = 5.0
		badge_sb.content_margin_right = 5.0
		badge_sb.content_margin_top = 1.0
		badge_sb.content_margin_bottom = 1.0
		badge.add_theme_stylebox_override("panel", badge_sb)
		badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		badge.offset_left = -27.0
		badge.offset_top = -21.0
		badge.offset_right = -4.0
		badge.offset_bottom = -4.0
		wrap.add_child(badge)
		var badge_lbl := _mk_label(badge_txt, 10 if badge_txt == "✓" else 12, badge_fg)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(badge_lbl)
	var cap := _mk_label("Parcours qualité : %d / %d labels permanents" % [int(row.get("labeled", 0)), int(row.get("total", 0))], 10, C_PET_BLUE_SOFT, true)
	cap.name = "QualityTrackCaption"
	overview_wrap.add_child(cap)
	if folded_count > 0:
		var toggle := Button.new()
		toggle.name = "QualityLockedToggle"
		toggle.text = "Masquer les contrôles verrouillés" if _show_locked_quality else "Voir les %d contrôles verrouillés" % folded_count
		toggle.focus_mode = Control.FOCUS_ALL
		toggle.custom_minimum_size = Vector2(0, 24)
		toggle.tooltip_text = "Afficher ou masquer les fiches des contrôles verrouillés ou en attente (la frise ci-dessus reste visible)."
		_style_button(toggle, C_PET_NAVY, C_PET_BLUE_SOFT, C_PET_BLUE_DARK, 10, 8, 2)
		toggle.pressed.connect(_toggle_locked_quality)
		overview_wrap.add_child(toggle)

func _quality_objective_icon(metric: String) -> String:
	match metric:
		"reviews":
			return "star"
		"warranties":
			return "check"
		"lost_customers":
			return "people"
	return "tab_contracts"

func _build_quality_objective_band(obj: Dictionary, idx: int) -> PanelContainer:
	## Bande sombre « REQUIERT : … » de PET avec icône d'état colorée.
	var state := str(obj.get("state", "pending"))
	var metric := str(obj.get("metric", ""))
	var icon_kind := _quality_objective_icon(metric)
	var icon_col := C_PET_BLUE_SOFT
	var txt_col := C_PET_TEXT
	var border_col := C_PET_BLUE_DARK
	if state == "met":
		icon_kind = "check"
		icon_col = C_PET_GREEN_LIGHT
		txt_col = C_PET_GREEN_LIGHT
		border_col = Color(0.24, 0.52, 0.32)
	elif state == "failed":
		icon_kind = "warning"
		icon_col = C_PET_RED_VIF
		txt_col = Color(1.0, 0.64, 0.64)
		border_col = Color(0.56, 0.20, 0.23)
	var band := PanelContainer.new()
	band.name = "QualityObjective_%d" % idx
	band.add_theme_stylebox_override("panel", _sb(C_PET_DARK, border_col, 1, 7, 3.0, false))
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(hb)
	hb.add_child(HudGlyph.new(icon_kind, icon_col, 13.0))
	var lbl := _mk_label(str(obj.get("text", "")), 11, txt_col, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)
	return band

func _build_quality_card(row: Dictionary) -> void:
	## Carte bleue PET (CONSTRUIRE / AMÉLIORER) pour chaque contrôle qualité :
	## bandeau icône + titre + pastille, objectifs sombres, jauge orange et bouton vert.
	var key := str(row.get("key", ""))
	var pet := str(row.get("pet_quality", "action"))
	var kind := str(row.get("quality_kind", "start"))
	var is_action := pet == "action" or pet == "danger"
	var can_act := bool(row.get("can_act", false))
	var danger := bool(row.get("danger", false)) or pet == "danger"
	var act: Callable = row.get("action", Callable())
	var title := str(row.get("title", ""))
	var subtitle := str(row.get("subtitle", ""))
	var price := str(row.get("price", ""))
	var button_text := str(row.get("button", "OK"))
	var status := str(row.get("status", ""))
	var armed_row := confirm_key == key
	var card_bg := Color(0.20, 0.39, 0.68)
	var card_border := Color(0.62, 0.82, 1.0)
	var header_bg := C_PET_BLUE
	var header_border := Color(0.70, 0.88, 1.0)
	var icon_bg := C_PET_BLUE_DARK
	var icon_border := Color(0.62, 0.82, 1.0)
	var icon_fg := C_PET_TEXT
	var title_col := C_PET_TEXT
	var desc_col := C_PET_CARD_DESC
	var pill_text := status
	var pill_col := C_PET_GOLD
	if pet == "locked" or pet == "waiting":
		card_bg = C_PET_CARD
		card_border = C_PET_BLUE_DARK
		header_bg = C_PET_NAVY
		header_border = C_PET_BLUE_DARK
		icon_bg = C_PET_TAB_LOCKED
		icon_border = C_PET_BLUE_DARK
		icon_fg = Color(0.55, 0.70, 0.88)
		title_col = Color(0.86, 0.92, 0.98)
		desc_col = Color(0.55, 0.68, 0.84)
		pill_col = Color(0.68, 0.80, 0.94)
	elif pet == "label":
		card_bg = C_PET_CARD
		card_border = C_PET_GOLD.darkened(0.10)
		header_bg = C_PET_BLUE_DARK
		header_border = C_PET_GOLD
		icon_bg = C_PET_TILE_LIGHT
		icon_border = C_PET_GOLD
		icon_fg = C_PET_TILE_ICON
		desc_col = C_PET_BLUE_SOFT
		pill_col = C_PET_GREEN_LIGHT
	elif danger:
		card_bg = C_PET_CARD
		card_border = Color(0.55, 0.23, 0.25)
		header_bg = Color(0.22, 0.16, 0.20)
		header_border = C_PET_RED.darkened(0.20)
		icon_bg = Color(0.32, 0.13, 0.15)
		icon_border = C_PET_RED
		icon_fg = Color(1.0, 0.72, 0.72)
		desc_col = Color(0.78, 0.82, 0.92)
		pill_col = C_PET_RED_VIF
	elif kind == "active":
		match status:
			"Prêt":
				header_bg = C_PET_GREEN
				header_border = C_PET_GREEN_LIGHT
				icon_bg = C_PET_BLUE_DARK
				pill_col = C_PET_GREEN_LIGHT
			"Échoué":
				header_bg = C_PET_RED.darkened(0.12)
				header_border = C_PET_RED
				icon_bg = Color(0.30, 0.12, 0.14)
				pill_col = Color(1.0, 0.60, 0.62)
			_:
				pill_col = C_PET_GOLD
	if pill_text == "":
		if kind == "claim":
			pill_text = "Prêt"
			pill_col = C_PET_GREEN_LIGHT
		elif kind == "start":
			pill_text = "Disponible"
			pill_col = C_PET_GOLD
		elif kind == "abandon":
			pill_text = "Abandon"
			pill_col = C_PET_RED_VIF
	if armed_row:
		card_border = C_PET_GOLD
	var card := PanelContainer.new()
	card.name = "Row_" + key
	card.add_theme_stylebox_override("panel", _sb(card_bg, card_border, 2, 12, 7.0, true))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (is_action and can_act) else Control.CURSOR_ARROW
	if is_action:
		card.gui_input.connect(_on_row_body_input.bind(key, act, bool(row.get("no_autosave", false)), danger, title, price, button_text, can_act))
	rows_box.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)
	var head_band := PanelContainer.new()
	head_band.name = "QualityCardHeader"
	head_band.add_theme_stylebox_override("panel", _sb(header_bg, header_border, 2, 9, 5.0, false))
	head_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head_band)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 7)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_band.add_child(head)
	head.add_child(_quality_icon_tile(str(row.get("quality_icon", "tab_contracts")), icon_bg, icon_border, icon_fg, 32.0))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(tv)
	var step_txt := str(row.get("quality_step", ""))
	if step_txt != "":
		tv.add_child(_mk_label(step_txt, 9, Color(0.92, 0.97, 1.0, 0.84) if pet == "action" or kind == "active" else C_PET_BLUE_SOFT))
	tv.add_child(_mk_label(title, 14, title_col, true))
	if pill_text != "":
		var pill := PanelContainer.new()
		pill.name = "QualityStatusPill"
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", _pet_pill(C_PET_NAVY, pill_col, 7.0, 2.0))
		head.add_child(pill)
		pill.add_child(_mk_label(pill_text.to_upper(), 10, pill_col))
	var desc_txt := str(row.get("quality_description", ""))
	if desc_txt == "":
		desc_txt = subtitle
	if desc_txt != "":
		var desc_lbl := _mk_label(desc_txt, 11, desc_col, true)
		desc_lbl.name = "QualityDescription"
		vb.add_child(desc_lbl)
	if row.has("quality_progress") and row.has("quality_required"):
		var qreq := maxf(1.0, float(int(row.get("quality_required", 1))))
		var qval := float(int(row.get("quality_progress", 0)))
		var bar_col := C_PET_ORANGE
		if status == "Échoué":
			bar_col = C_PET_RED_VIF
		elif qval >= qreq:
			bar_col = C_PET_GREEN_LIGHT
		var qbar := _mk_bar(bar_col, 6.0)
		qbar.name = "QualityProgressBar"
		qbar.max_value = qreq
		qbar.value = qval
		vb.add_child(qbar)
	var raw_objs = row.get("quality_objectives", [])
	var req_summary := str(row.get("quality_requirement_summary", ""))
	var compact_req := (kind == "locked" or kind == "waiting") and req_summary != ""
	var has_objs := typeof(raw_objs) == TYPE_ARRAY and not (raw_objs as Array).is_empty()
	if compact_req or has_objs:
		var obj_box := VBoxContainer.new()
		obj_box.name = "QualityObjectives"
		obj_box.add_theme_constant_override("separation", 3)
		obj_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(obj_box)
		if compact_req:
			obj_box.add_child(_build_quality_objective_band({"text": req_summary, "state": "pending", "metric": ""}, 0))
		else:
			var obj_idx := 0
			for raw_obj in raw_objs:
				if typeof(raw_obj) == TYPE_DICTIONARY:
					obj_box.add_child(_build_quality_objective_band(raw_obj, obj_idx))
					obj_idx += 1
	if price != "":
		var reward := PanelContainer.new()
		reward.name = "QualityRewardBand"
		reward.add_theme_stylebox_override("panel", _sb(C_PET_DARK, C_PET_BLUE_DARK if not danger else C_PET_RED.darkened(0.45), 1, 7, 4.0, false))
		reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(reward)
		var rhb := HBoxContainer.new()
		rhb.add_theme_constant_override("separation", 5)
		rhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reward.add_child(rhb)
		rhb.add_child(_pet_icon_rect("prison_money", "coin", C_PET_GOLD, 13.0))
		var reward_lbl := _mk_label(price, 11, C_PET_GOLD if not danger else C_PET_TEXT, true)
		reward_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rhb.add_child(reward_lbl)
	if is_action:
		var btn_wrap := CenterContainer.new()
		btn_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(btn_wrap)
		var btn := Button.new()
		btn.name = "QualityActionButton"
		btn.custom_minimum_size = Vector2(208, 40)
		btn.focus_mode = Control.FOCUS_ALL
		btn.tooltip_text = str(row.get("reason", "")) if (not can_act and str(row.get("reason", "")) != "") else title
		var style_kind := "green"
		if armed_row:
			btn.text = "CONFIRMER"
			style_kind = "armed"
		elif not can_act:
			btn.text = button_text
			style_kind = "disabled"
		elif danger:
			btn.text = button_text
			style_kind = "red"
		else:
			btn.text = button_text
		btn.disabled = not can_act
		_style_pet_button(btn, style_kind, 12.0, 4.0)
		var fg := C_PET_TEXT
		if style_kind == "armed":
			fg = C_ON_ACCENT
		elif style_kind == "disabled":
			fg = Color(0.88, 0.92, 1.0, 0.78)
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", fg)
		btn.add_theme_color_override("font_pressed_color", fg)
		btn.add_theme_color_override("font_focus_color", fg)
		btn.add_theme_color_override("font_hover_pressed_color", fg)
		btn.add_theme_color_override("font_disabled_color", fg)
		btn.pressed.connect(_on_row_pressed.bind(key, act, bool(row.get("no_autosave", false)), danger, title, price, button_text))
		btn_wrap.add_child(btn)

func _build_quality_info_row(row: Dictionary) -> void:
	var kind := str(row.get("pet_quality_info", "success"))
	var col := C_PET_GREEN_LIGHT if kind == "success" else C_PET_RED_VIF
	var bg := Color(0.10, 0.25, 0.25) if kind == "success" else Color(0.24, 0.12, 0.15)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(bg, col.darkened(0.25), 2, 10, 7.0, false))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows_box.add_child(p)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	hb.add_child(HudGlyph.new("check" if kind == "success" else "warning", col, 18.0))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	vb.add_child(_mk_label(str(row.get("title", "")), 13, col, true))
	vb.add_child(_mk_label(str(row.get("subtitle", "")), 11, C_PET_BLUE_SOFT if kind == "success" else C_PET_TEXT, true))

func _build_pass_section_band(title: String, badge: String) -> void:
	## Bandeau bleu PET de la passe de réparation : icône cadeau, titre et pastille.
	var band := PanelContainer.new()
	band.name = "PassSectionBand"
	band.add_theme_stylebox_override("panel", _sb(C_PET_BLUE, Color(0.72, 0.89, 1.0), 2, 10, 6.0, false))
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows_box.add_child(band)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(hb)
	hb.add_child(_quality_icon_tile("gift", C_PET_BLUE_DARK, Color(0.60, 0.82, 1.0), C_PET_GOLD, 28.0))
	var lbl := _mk_label(title, 12, C_PET_TEXT, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(lbl)
	var pill := PanelContainer.new()
	pill.name = "PassHeaderBadge"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _pet_pill(C_PET_NAVY, C_PET_DARK, 7.0, 2.0))
	hb.add_child(pill)
	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 4)
	phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(phb)
	phb.add_child(HudGlyph.new("gift", C_PET_GOLD, 12.0))
	phb.add_child(_mk_label(badge, 12, C_PET_GOLD))

func _build_pass_status_card(row: Dictionary) -> void:
	## Carte de statut de la passe : points, barre, frise des 15 paliers et repli des paliers futurs.
	var key := str(row.get("key", "pass_status"))
	var pts := int(row.get("pass_progress", 0))
	var max_pts := maxi(1, int(row.get("pass_required", 1)))
	var card := PanelContainer.new()
	card.name = "Row_" + key
	card.add_theme_stylebox_override("panel", _sb(C_PET_CARD, C_PET_BLUE_DARK, 2, 12, 7.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows_box.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 7)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	head.add_child(_quality_icon_tile("gift", C_PET_BLUE_DARK, Color(0.62, 0.82, 1.0), C_PET_GOLD, 32.0))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(hv)
	var title_lbl := _mk_label(str(row.get("title", "")), 14, C_PET_TEXT, true)
	title_lbl.name = "PassStatusTitle"
	hv.add_child(title_lbl)
	var sub_lbl := _mk_label(str(row.get("subtitle", "")), 11, C_PET_BLUE_SOFT, true)
	sub_lbl.name = "PassStatusSubtitle"
	hv.add_child(sub_lbl)
	var pill := PanelContainer.new()
	pill.name = "PassStatusPill"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _pet_pill(C_PET_NAVY, C_PET_GOLD, 7.0, 2.0))
	head.add_child(pill)
	pill.add_child(_mk_label("GRATUIT", 11, C_PET_GOLD))
	var pbar := _mk_bar(C_PET_GOLD, 10.0)
	pbar.name = "PassProgressBar"
	pbar.max_value = float(max_pts)
	pbar.value = float(pts)
	pbar.add_theme_stylebox_override("background", _sb(Color(0.04, 0.08, 0.15, 1.0), Color(0.32, 0.50, 0.78, 0.90), 1, 5, 0.0, false))
	pbar.add_theme_stylebox_override("fill", _sb(C_PET_GOLD, Color(1.0, 0.95, 0.72), 1, 5, 0.0, false))
	vb.add_child(pbar)
	# Frise numérotée des 15 paliers : récupéré (vert), prêt (or), à venir (bleu).
	var tiers: Array = game.repair_pass_tiers() if game != null else []
	var strip := HBoxContainer.new()
	strip.name = "PassTierStrip"
	strip.add_theme_constant_override("separation", 2)
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(strip)
	var upcoming_count := 0
	for tier_def in tiers:
		if typeof(tier_def) != TYPE_DICTIONARY:
			continue
		var tn := int((tier_def as Dictionary).get("tier", 0))
		var state := game.repair_pass_tier_state(tn) if game != null else "upcoming"
		if state == "upcoming":
			upcoming_count += 1
		var bg := C_PET_TAB_LOCKED
		var border := Color(0.24, 0.36, 0.55, 0.95)
		var fg := Color(0.56, 0.70, 0.86)
		if state == "claimed":
			bg = Color(0.10, 0.42, 0.20, 1.0)
			border = Color(0.58, 0.95, 0.62)
			fg = C_PET_TEXT
		elif state == "claimable":
			bg = C_PET_GOLD
			border = Color(1.0, 0.96, 0.78)
			fg = C_PET_DARK
		var chip := PanelContainer.new()
		chip.name = "PassTierChip_%d" % tn
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(0, 22)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := _sb(bg, border, 1, 5, 0.0, false)
		sb.content_margin_left = 0.0
		sb.content_margin_right = 0.0
		sb.content_margin_top = 1.0
		sb.content_margin_bottom = 1.0
		chip.add_theme_stylebox_override("panel", sb)
		strip.add_child(chip)
		var num := _mk_label(str(tn), 11, fg)
		num.name = "PassTierNum"
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(num)
	vb.add_child(_mk_label("Paliers : vert récupéré · or à récupérer · bleu à venir", 10, C_PET_BLUE_SOFT, true))
	var rules := str(row.get("price", ""))
	if rules != "":
		vb.add_child(_mk_label(rules, 11, C_PET_GOLD, true))
	if upcoming_count > 0:
		var toggle := Button.new()
		toggle.name = "PassToggleBtn"
		toggle.text = "Masquer les paliers suivants" if _pass_show_all_tiers else "Voir les %d paliers suivants" % upcoming_count
		toggle.focus_mode = Control.FOCUS_ALL
		toggle.custom_minimum_size = Vector2(0, 26)
		toggle.tooltip_text = "Afficher ou masquer la liste détaillée des paliers à venir (la frise ci-dessus reste visible)."
		_style_button(toggle, C_PET_NAVY, C_PET_BLUE_SOFT, C_PET_BLUE_DARK, 11, 8, 3)
		toggle.pressed.connect(_toggle_pass_tiers)
		vb.add_child(toggle)

func _build_locked_row(row: Dictionary) -> void:
	var key := str(row.get("key", ""))
	var pass_state := str(row.get("pass_state", ""))
	var card := PanelContainer.new()
	card.name = "Row_" + key
	var card_bg := C_PANEL_LOCKED
	var card_border := Color(0.17, 0.27, 0.40)
	if pass_state == "claimed":
		card_bg = Color(0.06, 0.18, 0.13, 0.94)
		card_border = Color(0.24, 0.52, 0.34)
	card.add_theme_stylebox_override("panel", _sb(card_bg, card_border, 1, 10, 6.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	rows_box.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	card.add_child(hb)
	if pass_state == "claimed":
		hb.add_child(_row_icon_tile(false, "check", C_MINT))
	else:
		hb.add_child(_row_icon_tile(true))
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)
	var title_col := C_PET_TEXT if pass_state == "claimed" else C_TEXT.darkened(0.12)
	var sub_col := C_PET_BLUE_SOFT if pass_state == "claimed" else C_MUTED
	left.add_child(_mk_label(str(row.get("title", "")), 13, title_col, true))
	left.add_child(_mk_label(str(row.get("subtitle", "")), 11, sub_col, true))
	var price := str(row.get("price", ""))
	if price != "":
		left.add_child(_mk_label(price, 11, C_GOLD.darkened(0.08), true))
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
	elif row.has("quality_progress") and row.has("quality_required"):
		var qreq := maxf(1.0, float(int(row.get("quality_required", 1))))
		var qval := float(int(row.get("quality_progress", 0)))
		var qbar := _mk_bar(C_MINT if qval >= qreq else C_GOLD, 6.0)
		qbar.name = "QualityProgressBar"
		qbar.max_value = qreq
		qbar.value = qval
		left.add_child(qbar)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 66.0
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
	card.add_theme_stylebox_override("panel", _sb(C_PANEL_2, C_GOLD if armed_row else C_BORDER, 2 if armed_row else 1, 10, 6.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_act else Control.CURSOR_ARROW
	card.gui_input.connect(_on_row_body_input.bind(key, act, no_autosave, danger, title, price, button_text, can_act))
	rows_box.add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)
	if bool(row.get("pass_claim", false)):
		hb.add_child(_row_icon_tile(false, "gift", C_PET_GOLD))
	else:
		hb.add_child(_row_icon_tile(false))
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(left)
	left.add_child(_mk_label(title, 13, C_TEXT, true))
	left.add_child(_mk_label(subtitle, 11, C_MUTED, true))
	if not can_act and reason != "":
		left.add_child(_mk_label(reason, 11, C_WARN, true))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.custom_minimum_size.x = 108.0
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(right)
	if price != "":
		var pl := _mk_label(price, 11, C_GOLD if can_act else C_MUTED, true)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(pl)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(108, 32)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.disabled = not can_act
	btn.tooltip_text = reason if (not can_act and reason != "") else title
	var is_armed := confirm_key == key
	if is_armed:
		btn.text = "CONFIRMER"
		if danger:
			_style_button(btn, Color(0.82, 0.22, 0.22), C_WHITE, C_WHITE_WARM, 12, 7, 5)
		else:
			_style_button(btn, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 12, 7, 5)
	elif danger:
		btn.text = button_text
		_style_button(btn, Color(0.42, 0.12, 0.14), C_WHITE_WARM, Color(0.85, 0.32, 0.32), 12, 7, 5)
	elif active:
		btn.text = button_text
		_style_button(btn, C_ROW_ACTIVE, Color(0.95, 1.0, 0.97), Color(0.72, 0.97, 0.84), 12, 7, 5)
	elif bool(row.get("pass_claim", false)):
		btn.text = button_text
		_style_button(btn, C_PET_GREEN, C_WHITE, Color(0.72, 0.97, 0.64), 12, 7, 5)
	else:
		btn.text = button_text
		_style_button(btn, C_BLUE, C_WHITE, C_BORDER_BLUE, 12, 7, 5)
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
		_style_button(confirm_ok, C_PET_RED, C_PET_TEXT, Color(1.0, 0.45, 0.47), 11, 8, 7)
	else:
		_style_button(confirm_ok, C_PET_GREEN, C_PET_TEXT, Color(0.66, 0.95, 0.62), 11, 8, 7)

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
	toast_box.offset_left = 12.0
	toast_box.offset_right = 352.0
	toast_box.offset_top = -420.0
	toast_box.offset_bottom = -146.0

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
	panel.custom_minimum_size = Vector2(680, 0)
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
	daily_tiles_box = GridContainer.new()
	daily_tiles_box.columns = 4
	daily_tiles_box.add_theme_constant_override("h_separation", 8)
	daily_tiles_box.add_theme_constant_override("v_separation", 8)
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
	_hide_level_tip()
	hide_tutorial_pointer()
	_refresh_daily_popup()
	daily_popup.visible = true
	_refresh_bottom_dock()
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	if daily_claim_button != null and not daily_claim_button.disabled and is_inside_tree():
		daily_claim_button.grab_focus()

func _close_daily_popup() -> void:
	if daily_popup != null:
		daily_popup.visible = false
	_refresh_bottom_dock()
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
	_hide_level_tip()
	hide_tutorial_pointer()
	_refresh_offline_popup()
	offline_popup.visible = true
	_refresh_bottom_dock()
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	if offline_claim_button != null and is_inside_tree():
		offline_claim_button.grab_focus()

func _close_offline_popup() -> void:
	if offline_popup != null:
		offline_popup.visible = false
	_refresh_bottom_dock()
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
	var pass_points := int(s.get("pass_points", 0))
	if pass_points > 0:
		_offline_detail_row(grid, "Passe de réparation", "+%d pts" % pass_points, C_GOLD)
	var extra_money := float(s.get("extra_money", 0.0))
	if extra_money > 0.01:
		_offline_detail_row(grid, "Commandes, contrats et besoins", "+%s" % game.fmt_money(extra_money), C_GOLD)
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
		_hide_level_tip()
		hide_tutorial_pointer()
		if help_popup != null:
			help_popup.visible = false
		_close_daily_popup()
	menu_panel.visible = open
	# En-tête allégé : la rangée d'actions (vitesse, boost, cadeau, menu) laisse la place au menu.
	if header_actions != null:
		header_actions.visible = not open
	menu_panel.offset_top = 84.0 if open else 142.0
	if not open:
		_menu_dirty = false
	if open:
		_close_room_panel()
	if left_col != null:
		# Le menu plein panneau masque les widgets de gauche, comme sur les APK.
		left_col.visible = not open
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
	_refresh_bottom_dock()

func _close_room_panel() -> void:
	var was_open: bool = current_room_id != "" or (room_panel != null and room_panel.visible)
	if room_panel != null:
		room_panel.visible = false
	if left_col != null:
		left_col.visible = true
	current_room_id = ""
	_room_panel_sig = ""
	_room_armed = ""
	_room_selected_item = ""
	room_tabs.clear()
	room_buy_button = null
	if was_open and world != null:
		# Fin de l'inspection : on revient à la vue d'ensemble de l'atelier.
		world.set_panel_inset(0.0)
		world.reset_camera()
	_refresh_bottom_dock()

func _on_home_pressed() -> void:
	if help_popup != null:
		help_popup.visible = false
	_close_room_panel()
	if menu_open:
		_set_menu_open(false)
	if world != null:
		world.reset_camera()

func open_room(room_id: String) -> void:
	if game == null or game.room_def(room_id).is_empty():
		return
	_hide_level_tip()
	hide_tutorial_pointer()
	if help_popup != null:
		help_popup.visible = false
	if menu_open:
		_set_menu_open(false)
	current_room_id = room_id
	_room_armed = ""
	_room_selected_item = ""
	_refresh_room_panel()
	if room_panel != null:
		room_panel.visible = true
	# Les cartes d'info de gauche masqueraient la pièce inspectée : on les efface le temps du panneau.
	if left_col != null:
		left_col.visible = false
	if world != null:
		world.set_panel_inset(0.0 if world._is_portrait_layout() else 190.0)
		world.focus_room(room_id)
	_refresh_bottom_dock()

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
			elif help_popup != null and help_popup.visible:
				help_popup.visible = false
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
	if _objective_done_timer > 0.0:
		_objective_done_timer = maxf(0.0, _objective_done_timer - delta)
		if _objective_done_timer <= 0.0:
			_refresh_objective()
	if _tutorial_active:
		_place_tutorial()
	_objective_accum += delta
	if _objective_accum >= 0.2:
		_objective_accum = 0.0
		_refresh_objective()
		_refresh_boost_button()
		_refresh_bottom_dock()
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
	_last_objective_cycle = -1
	_objective_done_timer = 0.0
	_express_style_key = -1
	_workshop_style_key = -1
	if menu_open or (menu_panel != null and menu_panel.visible):
		_set_menu_open(false)
	if world != null:
		world.reset_camera()
	_refresh_tab_styles()
	_refresh_all()
	_refresh_bottom_dock()
	_start_boutique_tutorial.call_deferred()

func _refresh_all(include_menu_rows: bool = true) -> void:
	if game == null or root == null:
		return
	_refresh_top_bar()
	_refresh_objective()
	_refresh_bottom_dock()
	if room_panel != null and room_panel.visible:
		if _room_panel_signature() != _room_panel_sig:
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
	xp_bar.value = float(game.xp_progress_in_level())
	var level_bonus_pct := int(round(game.player_level_speed_bonus() * 100.0))
	if game.player_level_is_maxed():
		level_caption.text = "NIVEAU MAX · +%d %% VITESSE" % level_bonus_pct
		level_label.tooltip_text = "Niveau maximum %d — bonus permanent +%d %% vitesse de réparation" % [game.level, level_bonus_pct]
		xp_bar.tooltip_text = "Niveau max (%d) — bonus permanent +%d %% vitesse de réparation (%d XP au total)" % [game.level, level_bonus_pct, game.xp]
	else:
		level_caption.text = "NIVEAU · +%d %% VITESSE" % level_bonus_pct
		level_label.tooltip_text = "Niveau %d — bonus permanent +%d %% vitesse de réparation" % [game.level, level_bonus_pct]
		xp_bar.tooltip_text = "Niveau %d : +%d %% vitesse de réparation — %d / %d XP (%d XP avant le niveau %d)" % [game.level, level_bonus_pct, game.xp_progress_in_level(), TycoonGame.XP_PER_LEVEL, game.xp_remaining_in_level(), game.level + 1]
	if level_tip != null and level_tip.visible and _level_tip_zone != "":
		_show_level_tip(_level_tip_zone)
	clients_label.text = str(game.customers.size())
	var customer_count := game.customers.size()
	clients_label.tooltip_text = "%d %s dans l'atelier · %d en file d'attente" % [customer_count, "client" if customer_count == 1 else "clients", game.queue_occupancy()]
	var need_sum := game.reception_need_summary()
	if bool(need_sum.get("active", false)):
		var waiting_n := int(need_sum.get("waiting", 0))
		if waiting_n > 0:
			clients_label.tooltip_text += " · Besoins d'accueil : %d / %d satisfaits" % [int(need_sum.get("satisfied", 0)), waiting_n]
		else:
			clients_label.tooltip_text += " · Accueil : aucun client en attente"
		clients_label.tooltip_text += "\n" + game.reception_need_rules_text()
		for need in game.reception_needs():
			clients_label.tooltip_text += "\n• %s → %s" % [str(need.get("name", "")), str(need.get("equipment_name", ""))]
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
	## Carte OBJECTIF unique réutilisée par la pioche de missions locales :
	## titre, progression, minuterie, récompense et compteur de bonus 3 réussites.
	## Aucune carte supplémentaire n'est ajoutée au HUD.
	if game == null or obj_progress == null:
		return
	var cycle := int(game.ops.get("objective_cycle", 0))
	if _last_objective_cycle < 0:
		_last_objective_cycle = cycle
	elif cycle > _last_objective_cycle:
		_last_objective_cycle = cycle
		_objective_done_timer = 2.6
	elif cycle < _last_objective_cycle:
		_last_objective_cycle = cycle
		_objective_done_timer = 0.0
	var done := _objective_done_timer > 0.0
	var mission: Dictionary = game.local_mission_current()
	var bonus_step := game.local_missions_bonus_step()
	var bonus_prog := game.local_mission_bonus_progress()
	var target := maxi(1, int(mission.get("target", 5)))
	var prog := clampi(int(mission.get("progress", 0)), 0, target)
	# Pendant l'animation de réussite, la jauge montre la cible de la mission
	# terminée (mission_last), pas celle de la carte suivante déjà piochée.
	var display_target := target
	if done:
		var last_bar: Dictionary = game.local_mission_last()
		if not last_bar.is_empty():
			display_target = maxi(1, int(last_bar.get("target", target)))
	obj_progress.max_value = float(display_target)
	obj_progress.value = float(display_target if done else prog)
	obj_count.text = "%d / %d" % [display_target if done else prog, display_target]
	var reward_money := float(mission.get("money", TycoonGame.OBJECTIVE_REWARD_MONEY))
	var reward_rep := float(mission.get("rep", TycoonGame.OBJECTIVE_REWARD_REP))
	var reward_txt := "+%s · +%d rép." % [game.fmt_money(reward_money), int(reward_rep)]
	var mission_type := str(mission.get("type", "repairs"))
	var type_label := game.local_mission_type_label(mission_type)
	var desc_txt := str(mission.get("description", ""))
	var tip_title := str(mission.get("title", "Mission locale"))
	var tip_desc := desc_txt
	var tip_reward := reward_txt
	var done_bonus_line := ""
	if done:
		var last: Dictionary = game.local_mission_last()
		if last.is_empty():
			obj_kicker.text = "MISSION ACCOMPLIE"
			obj_reward.text = "Crédité : %s" % reward_txt
		else:
			var last_txt := "+%s · +%d rép." % [game.fmt_money(float(last.get("money", TycoonGame.OBJECTIVE_REWARD_MONEY))), int(last.get("rep", TycoonGame.OBJECTIVE_REWARD_REP))]
			if int(last.get("xp", 0)) > 0:
				last_txt += " · +%d XP" % int(last.get("xp", 0))
			var had_bonus := bool(last.get("bonus", false))
			obj_kicker.text = "MISSION ACCOMPLIE · BONUS" if had_bonus else "MISSION ACCOMPLIE"
			# Libellé compact pour rester lisible à côté du badge RÉCUPÉRÉ ; le
			# détail du bonus est dans l'infobulle de la carte.
			obj_reward.text = "Crédité : %s%s" % [last_txt, " + bonus" if had_bonus else ""]
			if had_bonus:
				done_bonus_line = "\nBonus crédité : +%s · +%d rép. · +%d XP" % [game.fmt_money(float(last.get("bonus_money", 0.0))), int(last.get("bonus_rep", 0.0)), int(last.get("bonus_xp", 0))]
			tip_title = str(last.get("title", tip_title))
			tip_desc = str(last.get("description", tip_desc))
			tip_reward = last_txt
		obj_title_value.text = "Objectif atteint !"
		obj_title_value.tooltip_text = tip_desc
		obj_timer.text = "OK"
		obj_timer.add_theme_color_override("font_color", C_PET_TEXT)
		obj_count.add_theme_color_override("font_color", C_PET_TEXT)
	else:
		obj_kicker.text = "%s · BONUS %d/%d" % [type_label, bonus_prog, bonus_step]
		obj_title_value.text = str(mission.get("title", "Mission locale"))
		obj_title_value.tooltip_text = desc_txt
		var time_left: float = game.local_mission_remaining()
		obj_timer.text = _fmt_time(time_left)
		obj_timer.add_theme_color_override("font_color", C_PET_RED_VIF if time_left <= 30.0 else C_PET_BLUE_SOFT)
		obj_reward.text = "Récompense : %s" % reward_txt
		obj_count.add_theme_color_override("font_color", C_PET_GOLD)
	if objective_card != null:
		objective_card.tooltip_text = "%s — %s\nRécompense : %s\nBonus après %d réussites (%d/%d) : +%s · +%d rép. · +%d XP%s\nMissions réussies : %d · Bonus obtenus : %d" % [
			tip_title, tip_desc, tip_reward, bonus_step, bonus_prog, bonus_step,
			game.fmt_money(game.local_missions_bonus_money()), int(game.local_missions_bonus_rep()), game.local_missions_bonus_xp(), done_bonus_line,
			game.local_mission_total_completed(), game.local_mission_bonus_count(),
		]
	if obj_ready_badge != null:
		obj_ready_badge.visible = done
	_apply_objective_done_style(done)
	obj_sat.text = "%d %%" % int(round(float(game.ops.get("satisfaction", 0.0)) * 100.0))
	obj_quality.text = "%d %%" % int(round(float(game.ops.get("quality_score", 0.0)) * 100.0))
	if int(game.ops.get("reviews_received", 0)) > 0:
		obj_rating.text = "%s / 5" % game.fmt_num(float(game.ops.get("average_rating", 0.0)), 2)
	else:
		obj_rating.text = "—"
	obj_repairs.text = str(game.repairs_completed)
	if obj_renovation != null:
		obj_renovation.text = "%d %%" % int(game.renovation_progress().get("percent", 0))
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
	_refresh_extra_missions()

func _apply_objective_done_style(done: bool) -> void:
	## État vert « Récupérer » de la carte mission (référence PET 12), sans reconstruire la carte.
	if objective_card == null:
		return
	if _objective_style_done == done and objective_card.has_theme_stylebox_override("panel"):
		return
	_objective_style_done = done
	objective_card.add_theme_stylebox_override("panel", _mission_sb(done))
	if obj_icon_tile != null:
		var tile_bg := Color(0.06, 0.38, 0.14) if done else C_PET_BLUE_DARK
		var tile_border := Color(0.70, 0.97, 0.64) if done else Color(0.56, 0.76, 1.0, 0.85)
		obj_icon_tile.add_theme_stylebox_override("panel", _sb(tile_bg, tile_border, 2, 10, 6.0, false))
	if obj_icon != null:
		obj_icon.kind = "check" if done else "tab_contracts"
		obj_icon.color = C_PET_TEXT if done else C_PET_GOLD
		obj_icon.queue_redraw()
	if obj_progress != null:
		if done:
			obj_progress.add_theme_stylebox_override("fill", _sb(C_PET_TEXT, Color.WHITE, 1, 4, 0.0, false))
		else:
			obj_progress.add_theme_stylebox_override("fill", _sb(C_PET_GREEN_LIGHT, Color(0.56, 0.86, 0.42), 1, 4, 0.0, false))

func _refresh_extra_missions() -> void:
	if game == null or express_card == null or workshop_card == null:
		return
	_refresh_express_mission()
	_refresh_workshop_mission()

func _refresh_express_mission() -> void:
	var slot: Dictionary = {}
	for i in mini(game.express_slots.size(), TycoonGame.EXPRESS_SLOT_COUNT):
		if game._express_slot_unlocked(i) and bool(game.express_slots[i].get("active", false)):
			slot = game.express_slots[i]
			break
	if not slot.is_empty():
		var req := maxi(1, int(slot.get("required", 1)))
		var prog := clampi(int(slot.get("progress", 0)), 0, req)
		express_title.text = "Commande express"
		express_desc.text = "Réparer %d appareils avant expiration" % req
		express_count.text = "%d / %d" % [prog, req]
		express_bar.max_value = float(req)
		express_bar.value = float(prog)
		var rem := float(slot.get("remaining", 0.0))
		express_timer.text = _fmt_time(rem)
		express_timer.add_theme_color_override("font_color", C_PET_RED_VIF if rem <= 10.0 else C_PET_BLUE_SOFT)
		express_reward.text = "Récompense : %s · +%s rép." % [game.fmt_money(float(slot.get("reward", 0.0))), game.fmt_num(float(slot.get("rep", 0.0)), 1)]
		if _express_style_key != 1:
			_express_style_key = 1
			express_card.add_theme_stylebox_override("panel", _mission_sb(false))
		return
	var cd := 0.0
	if not game.express_slots.is_empty() and bool(game._express_slot_unlocked(0)):
		cd = float(game.express_slots[0].get("cooldown", 0.0))
	express_title.text = "Commande express"
	express_desc.text = "Prochaine commande en préparation"
	express_count.text = "—"
	express_bar.max_value = 1.0
	express_bar.value = 0.0
	express_timer.text = _fmt_time(cd)
	express_timer.add_theme_color_override("font_color", C_PET_BLUE_SOFT)
	express_reward.text = "Récompense : argent et réputation"
	if _express_style_key != 0:
		_express_style_key = 0
		express_card.add_theme_stylebox_override("panel", _mission_sb(false, true))

func _refresh_workshop_mission() -> void:
	var active_cid := ""
	var active_data: Dictionary = {}
	for cid in game.contracts_active.keys():
		active_cid = str(cid)
		active_data = game.contracts_active[cid]
		break
	if active_cid != "":
		var def := game.contract_by_id(active_cid)
		if not def.is_empty():
			var req := maxi(1, int(def.get("required", 1)))
			var prog := clampi(int(active_data.get("progress", 0)), 0, req)
			workshop_icon.kind = "tab_contracts"
			workshop_icon.queue_redraw()
			workshop_title.text = str(def.get("title", "Contrat en cours"))
			workshop_desc.text = str(def.get("description", ""))
			workshop_count.text = "%d / %d" % [prog, req]
			workshop_timer.text = _fmt_time(float(active_data.get("remaining", 0.0)))
			workshop_timer.add_theme_color_override("font_color", C_PET_BLUE_SOFT)
			workshop_bar.max_value = float(req)
			workshop_bar.value = float(prog)
			workshop_reward.text = "Récompense : %s · +%d rép." % [game.fmt_money(float(def.get("money", 0.0))), int(def.get("rep", 0))]
			if _workshop_style_key != 1:
				_workshop_style_key = 1
				workshop_card.add_theme_stylebox_override("panel", _mission_sb(false))
			return
	var nxt := game.next_shop()
	workshop_icon.kind = "tab_shop"
	workshop_icon.queue_redraw()
	if nxt.is_empty():
		workshop_title.text = "Objectif boutique"
		workshop_desc.text = "Votre atelier est au sommet de son développement."
		workshop_count.text = "MAX"
		workshop_timer.text = ""
		workshop_bar.max_value = 1.0
		workshop_bar.value = 1.0
		workshop_reward.text = "Tous les locaux sont ouverts"
		if _workshop_style_key != 0:
			_workshop_style_key = 0
			workshop_card.add_theme_stylebox_override("panel", _mission_sb(false, true))
		return
	var cost := maxf(1.0, float(nxt.get("cost", 0.0)))
	var rep_req := float(nxt.get("rep", 0.0))
	var funded := clampf(game.money, 0.0, cost)
	workshop_title.text = "Objectif boutique : %s" % str(nxt.get("name", "Local suivant"))
	workshop_desc.text = "Financer le prochain local"
	workshop_count.text = "%d / %d" % [int(funded), int(cost)]
	workshop_timer.text = "%d %%" % int(round(funded / cost * 100.0))
	workshop_timer.add_theme_color_override("font_color", C_PET_BLUE_SOFT)
	workshop_bar.max_value = cost
	workshop_bar.value = funded
	workshop_reward.text = "Coût : %s · Rép. %d/%d" % [game.fmt_money(cost), int(game.reputation), int(rep_req)]
	if _workshop_style_key != 1:
		_workshop_style_key = 1
		workshop_card.add_theme_stylebox_override("panel", _mission_sb(false))

func _set_speed(mult: float) -> void:
	if game == null:
		return
	game.time_multiplier = mult
	_refresh_top_bar()

# ───────────────────────────── Panneau de pièce : contenu ─────────────────────────────

func _room_effective_selection(rid: String) -> String:
	## Module affiché dans la fiche : sélection courante, sinon prochain module à installer, sinon le premier.
	var defs := game.room_build_items(rid)
	if defs.is_empty():
		return ""
	if _room_selected_item != "" and not _room_item_def(defs, _room_selected_item).is_empty():
		return _room_selected_item
	var nxt := game.next_room_item(rid)
	if not nxt.is_empty():
		return str(nxt.get("id", ""))
	return str((defs[0] as Dictionary).get("id", ""))

func _room_panel_signature() -> String:
	## Résumé de l'état qui change l'affichage du panneau de modules (niveaux, sélection, fonds).
	if game == null or current_room_id == "":
		return ""
	var rid := current_room_id
	var room := game.room_def(rid)
	if room.is_empty():
		return ""
	if not game.unlocked_rooms.has(rid):
		var missing := maxf(0.0, float(room.get("cost", 0.0)) - game.money)
		var req_sig := ""
		for raw_req in game.room_unlock_requirements(rid):
			var req: Dictionary = raw_req
			req_sig += "%s:%s," % [str(req.get("kind", "")), str(req.get("met", false))]
		return "%s|locked|%s|%s|%s|%s|%s" % [rid, str(game.can_unlock_room(rid)), game.fmt_money(missing), game.fmt_num(game.reputation, 1), str(game.money >= float(room.get("cost", 0.0))), req_sig]
	var defs := game.room_build_items(rid)
	var owned := int(game.room_items.get(rid, {}).size())
	var nxt := game.next_room_item(rid)
	var sel_id := _room_effective_selection(rid)
	var sel_can_buy := false
	var sel_can_upgrade := false
	var lvls := ""
	for raw_item in defs:
		var item: Dictionary = raw_item
		var iid := str(item.get("id", ""))
		var lvl := game.room_item_level(rid, iid)
		lvls += "%s:%d," % [iid, lvl]
		if iid == sel_id:
			if lvl <= 0:
				sel_can_buy = game.can_purchase_room_item(rid, iid)
			else:
				sel_can_upgrade = game.can_upgrade_room_item(rid, iid)
	var can_buy := not nxt.is_empty() and game.money >= float(nxt.get("cost", 0.0))
	return "%s|unlocked|%d|%s|%s|buy:%s|upg:%s|lvls:%s|sel:%s" % [rid, owned, str(nxt.get("id", "")), str(can_buy), str(sel_can_buy), str(sel_can_upgrade), lvls, sel_id]

func _refresh_room_panel(keep_scroll: bool = false) -> void:
	if game == null or room_body == null:
		return
	var room := game.room_def(current_room_id)
	if room.is_empty():
		_close_room_panel()
		return
	var rid := current_room_id
	var sv := room_scroll.scroll_vertical if (keep_scroll and room_scroll != null) else 0
	_room_panel_sig = _room_panel_signature()
	var unlocked: bool = game.unlocked_rooms.has(rid)
	if room_icon != null:
		room_icon.kind = APK.room_icon_key(rid) if unlocked else "tab_tools"
		room_icon.queue_redraw()
	room_title.text = str(room.get("name", "Pièce")) if unlocked else "CONSTRUIRE"
	var max_items := game.get_room_max_progress(rid)
	var owned_n := game.get_room_progress(rid)
	if room_count_chip != null:
		# Bandeau verrouillé façon PET « CONSTRUIRE » : pastille 0 / 1 ; débloqué : modules installés / total.
		room_count_chip.visible = true
		if unlocked:
			room_count_label.text = ("%d / %d" % [owned_n, max_items]) if max_items > 0 else "—"
			room_count_glyph.kind = "check"
			room_count_glyph.color = C_PET_GOLD
			room_count_label.add_theme_color_override("font_color", C_PET_GOLD)
		else:
			room_count_label.text = "0 / 1"
			room_count_glyph.kind = APK.room_icon_key(rid)
			room_count_glyph.color = C_PET_TEXT
			room_count_label.add_theme_color_override("font_color", C_PET_TEXT)
		room_count_glyph.queue_redraw()
	if room_progress_bar != null:
		var max_upgrade := game.get_room_upgrade_max_progress(rid)
		room_progress_bar.visible = unlocked and max_upgrade > 0
		if room_progress_bar.visible:
			var upgrade_progress := game.get_room_upgrade_progress(rid)
			room_progress_bar.max_value = float(max_upgrade)
			room_progress_bar.value = float(upgrade_progress)
			room_progress_bar.tooltip_text = "Pièce pleinement améliorée" if game.is_room_fully_upgraded(rid) else "Amélioration de la pièce : %d / %d" % [upgrade_progress, max_upgrade]
	_clear_children(room_body)
	if not unlocked:
		_build_locked_room_content(room)
	else:
		# Panneau de pièce = uniquement l'interface de modules façon PET (carte + rangée de tuiles).
		_build_unlocked_room_content(room)
	if room_scroll != null:
		room_scroll.set_deferred("scroll_vertical", sv if keep_scroll else 0)
	_room_fit_token += 1
	_fit_room_panel_to_content.call_deferred(_room_fit_token)

func _fit_room_panel_to_content(token: int) -> void:
	## Ajuste la hauteur de la feuille basse au contenu (onglets + fiche), sans grand vide bleu.
	## Attend deux images : la largeur réelle de la grille et des textes doit être calculée.
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if token != _room_fit_token or room_panel == null or not room_panel.visible or room_header == null or room_body == null:
		return
	var body_h := maxf(room_body.size.y, room_body.get_combined_minimum_size().y)
	var head_h := maxf(room_header.size.y, room_header.get_combined_minimum_size().y)
	# Feuille basse compacte façon PET : au-delà de 580 px (panneau CONSTRUIRE avec grand aperçu), le contenu défile.
	var panel_h := clampf(body_h + head_h + 38.0, 240.0, 580.0)
	room_panel.offset_left = 12.0
	room_panel.offset_right = -12.0
	room_panel.offset_bottom = -12.0
	room_panel.offset_top = -panel_h

func _room_benefit_style(kind: String, rid: String) -> Array:
	match kind:
		"speed":
			return ["bolt", C_PET_TEXT]
		"quality":
			return ["check", C_PET_TEXT]
		"instant_rep":
			return ["star", C_PET_GOLD]
		"satisfaction":
			return ["cross", C_PET_RED_VIF]
		"seats":
			return ["people", C_PET_TEXT]
		"patience", "reception_speed":
			return ["clock", C_PET_TEXT]
		"contract_money":
			return ["coin", C_PET_GOLD]
		"xp":
			return ["level", C_PET_GOLD]
		"slots":
			return ["tab_workbenches", C_PET_TEXT]
	return [APK.room_icon_key(rid), C_PET_TEXT]

func _room_requirement_style(req: Dictionary) -> Array:
	match str(req.get("kind", "")):
		"rep":
			return ["star", C_PET_GOLD]
		"shop":
			return ["tab_shop", C_PET_TEXT]
		"room":
			return [APK.room_icon_key(str(req.get("room_id", ""))), C_PET_TEXT]
		"training":
			return ["gear", C_PET_TEXT]
	return ["check", C_PET_TEXT]

func _build_locked_room_content(room: Dictionary) -> void:
	## Panneau « CONSTRUIRE » façon PET : titre, description, aperçu 3D quadrillé,
	## bande AMÉLIORER (avantages), bande REQUIERT (prérequis) et gros bouton vert chiffré.
	var rid := current_room_id
	var issues := game.room_unlock_issues(rid)
	# 1. Bandeau du nom de la pièce.
	var banner := PanelContainer.new()
	banner.name = "RoomLockedBanner"
	banner.add_theme_stylebox_override("panel", _sb(Color(0.14, 0.29, 0.53), Color(0.40, 0.62, 0.93), 2, 8, 4.0, false))
	room_body.add_child(banner)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 8)
	banner.add_child(bh)
	bh.add_child(HudGlyph.new(APK.room_icon_key(rid), C_PET_TEXT, 24.0))
	var name_lbl := _mk_label(str(room.get("name", "Pièce")).to_upper(), 16, C_PET_TEXT)
	name_lbl.name = "RoomLockedName"
	bh.add_child(name_lbl)
	# 2. Description.
	var desc_lbl := _mk_label(str(room.get("description", "")), 12, C_PET_BUBBLE, true)
	desc_lbl.name = "RoomLockedDesc"
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_body.add_child(desc_lbl)
	# 3. Aperçu 3D de la pièce sur fond quadrillé bleu.
	var preview := RoomPreviewCanvas.new()
	preview.name = "RoomLockedPreview"
	var preview_path := "res://assets/ui/room_previews/%s.png" % rid
	if ResourceLoader.exists(preview_path):
		preview.texture = load(preview_path)
	room_body.add_child(preview)
	# 4. Bande sombre « AMÉLIORER : » avec les avantages de la pièce.
	var benefit_strip := PanelContainer.new()
	benefit_strip.name = "RoomLockedBenefits"
	var strip_sb := _sb(C_PET_DARK, Color(0.12, 0.22, 0.36), 1, 8, 0.0, false)
	strip_sb.content_margin_left = 9.0
	strip_sb.content_margin_right = 9.0
	strip_sb.content_margin_top = 5.0
	strip_sb.content_margin_bottom = 5.0
	benefit_strip.add_theme_stylebox_override("panel", strip_sb)
	room_body.add_child(benefit_strip)
	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 7)
	benefit_strip.add_child(bhb)
	bhb.add_child(_mk_label("AMÉLIORER :", 12, C_PET_GREEN_LIGHT))
	for raw_tag in game.room_benefit_tags(rid):
		var tag: Dictionary = raw_tag
		var style := _room_benefit_style(str(tag.get("kind", "")), rid)
		bhb.add_child(HudGlyph.new(str(style[0]), style[1], 14.0))
		bhb.add_child(_mk_label(str(tag.get("label", "")), 11, C_PET_TEXT))
	# 5. Bande sombre « REQUIERT : » avec les prérequis (icônes + valeurs).
	var req_strip := PanelContainer.new()
	req_strip.name = "RoomLockedRequirements"
	req_strip.add_theme_stylebox_override("panel", strip_sb)
	room_body.add_child(req_strip)
	var rhf := HFlowContainer.new()
	rhf.add_theme_constant_override("h_separation", 10)
	rhf.add_theme_constant_override("v_separation", 2)
	req_strip.add_child(rhf)
	rhf.add_child(_mk_label("REQUIERT :", 12, C_PET_TEXT))
	for raw_req in game.room_unlock_requirements(rid):
		var req: Dictionary = raw_req
		var rstyle := _room_requirement_style(req)
		var item_box := HBoxContainer.new()
		item_box.add_theme_constant_override("separation", 3)
		var tip := ""
		match str(req.get("kind", "")):
			"rep":
				tip = "Réputation requise : %s" % str(req.get("text", ""))
			"shop":
				tip = "Boutique requise : %s" % str(req.get("name", ""))
			"room":
				tip = "Pièce préalable : %s (niveau %d)" % [str(req.get("name", "")), int(req.get("level", 0.0))]
			"training":
				tip = "Formation requise : %s" % str(req.get("name", ""))
		item_box.tooltip_text = tip
		item_box.add_child(HudGlyph.new(str(rstyle[0]), rstyle[1], 15.0))
		var val_col := C_PET_TEXT if bool(req.get("met", true)) else Color(1.0, 0.56, 0.56)
		var val_lbl := _mk_label(str(req.get("text", "")), 11, val_col)
		val_lbl.tooltip_text = tip
		item_box.add_child(val_lbl)
		rhf.add_child(item_box)
	# 6. Gros bouton vert chiffré « CONSTRUIRE », centré comme sur la capture PET.
	var can_unlock := game.can_unlock_room(rid)
	var unlock_armed := _room_armed == ("unlock:" + rid)
	var cost := float(room.get("cost", 0.0))
	var action_txt := "CONFIRMER" if unlock_armed else "CONSTRUIRE"
	var price_txt := game.fmt_money(cost) if cost > 0.0 else ""
	var btn_kind := "normal"
	if unlock_armed:
		btn_kind = "armed"
	elif not can_unlock:
		btn_kind = "disabled"
	var unlock_btn := _big_pet_button("RoomUnlockButton", action_txt, price_txt, btn_kind, Vector2(176, 56))
	unlock_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	unlock_btn.disabled = not can_unlock
	unlock_btn.tooltip_text = str(issues[0]) if not issues.is_empty() else "Construire cette pièce"
	unlock_btn.pressed.connect(_on_unlock_pressed.bind(rid))
	room_body.add_child(unlock_btn)
	if unlock_armed:
		var hint := _mk_label("Cliquez à nouveau pour confirmer.", 11, C_PET_GOLD, true)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		room_body.add_child(hint)

func _big_pet_button(node_name: String, action_text: String, price_text: String, kind: String = "normal", min_size: Vector2 = Vector2(132, 62)) -> Button:
	## Gros bouton vert chiffré style PET (CONSTRUIRE / AMÉLIORER / RECRUTER), or quand armé.
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = min_size
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if min_size.x <= 0.0 else Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	var fg := C_PET_TEXT
	match kind:
		"armed":
			fg = C_ON_ACCENT
		"disabled":
			fg = Color(0.93, 0.95, 1.0)
		"owned":
			fg = Color(0.88, 0.98, 0.90)
	_style_pet_button(btn, kind, 10.0, 6.0)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_bottom = -5.0
	btn.add_child(vb)
	var action_lbl := _mk_label(action_text, 13, fg)
	action_lbl.name = "ActionLabel"
	action_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(action_lbl)
	if price_text != "":
		var prow := HBoxContainer.new()
		prow.alignment = BoxContainer.ALIGNMENT_CENTER
		prow.add_theme_constant_override("separation", 4)
		prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(prow)
		if kind == "owned":
			prow.add_child(HudGlyph.new("check", fg, 13.0))
		else:
			prow.add_child(_pet_icon_rect("prison_money", "coin", C_PET_GOLD if kind != "disabled" else fg, 13.0))
		var price_lbl := _mk_label(price_text, 12, fg)
		price_lbl.name = "PriceLabel"
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prow.add_child(price_lbl)
	return btn

func _room_item_def(defs: Array, item_id: String) -> Dictionary:
	for d in defs:
		if str(d.get("id", "")) == item_id:
			return d
	return {}

func _room_item_glyph(kind: String) -> String:
	match kind:
		"bench":
			return "tab_workbenches"
		"chair":
			return "chair"
		"cabinet":
			return "cabinet"
		"monitor":
			return "monitor"
		"machine":
			return "machine"
		"shelf":
			return "shelf"
		"plant":
			return "plant"
		"table":
			return "table"
		"box":
			return "box"
		"counter":
			return "counter"
		"light":
			return "light"
	return "tab_tools"

func _style_room_tab(btn: Button, selected: bool, owned: bool) -> void:
	# Références PET 07/08/09 : onglet sélectionné cyan pâle, installé bleu vif, verrouillé bleu nuit.
	var bg := C_PET_TAB_SELECTED if selected else (C_PET_TAB_OWNED if owned else C_PET_TAB_LOCKED)
	var border := Color(0.95, 0.99, 1.0) if selected else (Color(0.62, 0.81, 1.0) if owned else Color(0.16, 0.27, 0.44))
	var bw := 3 if selected else 2
	for state in ["normal", "hover", "pressed", "focus"]:
		var col := bg
		if state == "hover":
			col = bg.lightened(0.08)
		elif state == "pressed":
			col = bg.darkened(0.10)
		var sb := _btn_sb(col, border, true, 4.0, 4.0, 12)
		sb.set_border_width_all(bw)
		btn.add_theme_stylebox_override(state, sb)

func _on_room_tab_selected(item_id: String) -> void:
	if game == null or current_room_id == "":
		return
	_room_armed = ""
	_room_selected_item = item_id
	_refresh_room_panel(true)

func _build_unlocked_room_content(room: Dictionary) -> void:
	## Interface de modules façon PET : fiche de l'objet sélectionné (icône, nom, description,
	## bouton CONSTRUIRE/AMÉLIORER, bande d'effets à icônes) et grille de tuiles à 5 colonnes.
	var rid := current_room_id
	var defs := game.room_build_items(rid)
	var owned: Dictionary = game.room_items.get(rid, {})
	room_tabs.clear()
	room_buy_button = null
	if defs.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", _sb(C_PET_NAVY, C_PET_BLUE_DARK, 2, 14, 12.0, false))
		room_body.add_child(empty_card)
		empty_card.add_child(_mk_label("Cette pièce ne propose pas de modules.", 13, C_PET_TEXT, true))
		return
	_room_selected_item = _room_effective_selection(rid)
	var sel := _room_item_def(defs, _room_selected_item)
	_build_room_module_card(rid, sel)
	_build_room_module_row(rid, defs, owned)

func _room_stat_style(kind: String) -> Array:
	## Icône et couleur des pastilles d'effet de la bande sombre (façon stats PET).
	match kind:
		"speed":
			return ["bolt", C_PET_GOLD]
		"quality":
			return ["gear", Color(0.55, 0.82, 1.0)]
		"instant_rep":
			return ["star", C_PET_GOLD]
		"satisfaction":
			return ["cross", C_PET_RED_VIF]
		"seats":
			return ["people", C_PET_TEXT]
		"patience":
			return ["clock", C_PET_TEXT]
		"reception_speed":
			return ["clock", C_PET_BLUE_SOFT]
		"contract_money":
			return ["coin", C_PET_GREEN_LIGHT]
		"xp":
			return ["level", C_PET_GOLD]
		"need":
			return ["check", C_PET_GREEN_LIGHT]
	return ["check", C_PET_TEXT]

func _room_item_effect_chips(rid: String, item: Dictionary, level: int) -> Array:
	## Pastilles de la bande d'effets : {kind, icon, color, text}, depuis les effets structurés de game.gd.
	var out: Array = []
	for raw in game.room_item_effects(rid, str(item.get("id", "")), level):
		var eff: Dictionary = raw
		var kind := str(eff.get("kind", "effect"))
		var style := _room_stat_style("need" if kind == "need" else kind)
		var icon := _room_item_glyph(str(item.get("type", ""))) if kind == "effect" else str(style[0])
		var chip_kind := ("need:" + str(eff.get("need_id", ""))) if kind == "need" else kind
		out.append({"kind": chip_kind, "icon": icon, "color": style[1], "text": str(eff.get("short", ""))})
	return out

func _room_tile_badge(rid: String, item_id: String) -> Dictionary:
	## Badge vert des tuiles installées (+1 = amélioration disponible, MAX = niveau max, ✓ = installé)
	## ou « + » orange des modules pas encore installés, comme PET.
	var lvl := game.room_item_level(rid, item_id)
	if lvl <= 0:
		return {"text": "+", "bg": C_PET_ORANGE, "fg": C_PET_TEXT, "font": 17}
	var cap := game.room_item_level_cap(rid, item_id)
	var up_cost := game.room_item_upgrade_cost(rid, item_id)
	if lvl >= cap:
		if cap > 1:
			return {"text": "MAX", "bg": C_PET_GREEN, "fg": Color(0.04, 0.14, 0.06), "font": 10}
		return {"text": "✓", "bg": C_PET_GREEN, "fg": Color(0.04, 0.14, 0.06), "font": 13}
	if up_cost > 0.0:
		return {"text": "+1", "bg": C_PET_GREEN, "fg": Color(0.04, 0.14, 0.06), "font": 14}
	return {"text": "✓", "bg": C_PET_GREEN, "fg": Color(0.04, 0.14, 0.06), "font": 13}

func _build_room_module_card(rid: String, sel: Dictionary) -> void:
	var sel_id := str(sel.get("id", ""))
	var level := game.room_item_level(rid, sel_id)
	var max_level := game.room_item_level_cap(rid, sel_id)
	var sel_owned := level > 0
	var upgrade_cost := game.room_item_upgrade_cost(rid, sel_id) if sel_owned else 0.0
	var upgradeable := sel_owned and upgrade_cost > 0.0
	var at_max := sel_owned and level >= max_level
	var base_cost := float(sel.get("cost", 0.0))
	var arm_key := ("upgrade:" + rid + ":" + sel_id) if sel_owned else ("buy:" + rid)
	var armed := _room_armed == arm_key
	var action_txt := "CONSTRUIRE"
	var price_txt := game.fmt_money(base_cost)
	var btn_kind := "normal"
	var can_press := false
	var tip := ""
	if sel_owned:
		if at_max:
			action_txt = "NIVEAU MAX"
			price_txt = ""
			btn_kind = "owned"
			tip = "Module au niveau maximum."
		elif not upgradeable:
			action_txt = "INSTALLÉ"
			price_txt = ""
			btn_kind = "owned"
			tip = "Module installé."
		elif armed:
			action_txt = "CONFIRMER"
			btn_kind = "armed"
			price_txt = game.fmt_money(upgrade_cost)
			can_press = true
			tip = "Cliquez à nouveau pour confirmer"
		elif game.money < upgrade_cost:
			action_txt = "AMÉLIORER"
			btn_kind = "disabled"
			price_txt = game.fmt_money(upgrade_cost)
			tip = "Fonds insuffisants (%s requis)." % game.fmt_money(upgrade_cost)
		else:
			action_txt = "AMÉLIORER"
			price_txt = game.fmt_money(upgrade_cost)
			can_press = true
			tip = "Améliorer au niveau %d" % (level + 1)
	elif armed:
		action_txt = "CONFIRMER"
		btn_kind = "armed"
		can_press = true
		tip = "Cliquez à nouveau pour confirmer"
	elif game.money < base_cost:
		action_txt = "CONSTRUIRE"
		btn_kind = "disabled"
		tip = "Fonds insuffisants (%s requis)." % game.fmt_money(base_cost)
	else:
		action_txt = "CONSTRUIRE"
		can_press = true
		tip = "Construire ce module"
	# Carte de l'objet sélectionné, comme la carte « BARRES À TRACTION » de PET.
	room_detail_card = PanelContainer.new()
	room_detail_card.name = "RoomDetailCard"
	room_detail_card.add_theme_stylebox_override("panel", _sb(C_PET_BLUE, C_PET_TILE_LIGHT, 2, 12, 8.0, false))
	room_body.add_child(room_detail_card)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	room_detail_card.add_child(dvb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 9)
	dvb.add_child(top)
	var icon_tile := PanelContainer.new()
	icon_tile.name = "RoomItemIconTile"
	icon_tile.custom_minimum_size = Vector2(84, 84)
	icon_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_tile.add_theme_stylebox_override("panel", _sb(C_PET_TILE_LIGHT, Color(0.56, 0.78, 0.98), 2, 10, 6.0, false))
	top.add_child(icon_tile)
	icon_tile.add_child(HudGlyph.new(_room_item_glyph(str(sel.get("type", ""))), C_PET_TILE_ICON, 46.0))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(info)
	var item_name := _mk_label(str(sel.get("name", "")).to_upper(), 17, C_PET_TEXT, true)
	item_name.name = "ItemName"
	info.add_child(item_name)
	var desc_lbl := _mk_label(str(sel.get("desc", "")), 12, C_PET_BUBBLE, true)
	desc_lbl.name = "ItemDesc"
	info.add_child(desc_lbl)
	var buy_btn := _big_pet_button("RoomBuyButton", action_txt, price_txt, btn_kind, Vector2(146, 64))
	room_buy_button = buy_btn
	buy_btn.disabled = not can_press
	buy_btn.tooltip_text = tip
	var buy_action := buy_btn.find_child("ActionLabel", true, false) as Label
	if buy_action != null:
		buy_action.add_theme_font_size_override("font_size", 15)
	var buy_price := buy_btn.find_child("PriceLabel", true, false) as Label
	if buy_price != null:
		buy_price.add_theme_font_size_override("font_size", 13)
	if can_press:
		if sel_owned:
			buy_btn.pressed.connect(_on_upgrade_item_pressed.bind(rid, sel_id))
		else:
			buy_btn.pressed.connect(_on_buy_item_pressed.bind(rid, sel_id))
	top.add_child(buy_btn)
	_build_room_module_strip(dvb, rid, sel, level if sel_owned else 1, sel_owned, upgradeable)
	if armed:
		var arm_txt := ("Cliquez à nouveau sur CONFIRMER pour améliorer (niveau %d, %s)." % [level + 1, game.fmt_money(upgrade_cost)]) if sel_owned else ("Cliquez à nouveau sur CONFIRMER pour construire (%s)." % game.fmt_money(base_cost))
		room_body.add_child(_mk_label(arm_txt, 11, C_PET_GOLD, true))

func _build_room_module_strip(parent: VBoxContainer, rid: String, sel: Dictionary, level: int, sel_owned: bool, upgradeable: bool) -> void:
	## Bande d'effets sombre façon PET : une pastille icône + valeur par effet réel.
	## Pour un module améliorable, chaque pastille montre la valeur actuelle → la suivante.
	var item_id := str(sel.get("id", ""))
	var strip := PanelContainer.new()
	strip.name = "RoomModuleStrip"
	var strip_sb := _sb(C_PET_DARK, Color(0.12, 0.22, 0.36), 1, 9, 0.0, false)
	strip_sb.content_margin_left = 10.0
	strip_sb.content_margin_right = 10.0
	strip_sb.content_margin_top = 6.0
	strip_sb.content_margin_bottom = 6.0
	strip.add_theme_stylebox_override("panel", strip_sb)
	parent.add_child(strip)
	var shb := HBoxContainer.new()
	shb.name = "RoomModuleStats"
	shb.add_theme_constant_override("separation", 16)
	shb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(shb)
	var cur := _room_item_effect_chips(rid, sel, level)
	var nxt: Array = _room_item_effect_chips(rid, sel, level + 1) if (sel_owned and upgradeable) else []
	var whole_cur := game.room_item_effect_text(rid, item_id, level)
	var whole_nxt := game.room_item_effect_text(rid, item_id, level + 1) if not nxt.is_empty() else ""
	for i in cur.size():
		var chip_data: Dictionary = cur[i]
		var chip := HBoxContainer.new()
		chip.name = "RoomStatChip_%s" % str(chip_data.get("kind", "effect"))
		chip.add_theme_constant_override("separation", 4)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shb.add_child(chip)
		chip.add_child(HudGlyph.new(str(chip_data.get("icon", "check")), chip_data.get("color", C_PET_TEXT), 15.0))
		var tip := "Niveau %d : %s" % [level, whole_cur]
		if not nxt.is_empty():
			tip = "Niv %d : %s → Niv %d : %s" % [level, whole_cur, level + 1, whole_nxt]
		var cur_lbl := _mk_label(str(chip_data.get("text", "")), 12, C_PET_TEXT)
		cur_lbl.name = "RoomModuleEffect" if i == 0 else "RoomModuleStat"
		cur_lbl.tooltip_text = tip
		chip.add_child(cur_lbl)
		var is_need_chip := str(chip_data.get("kind", "")).begins_with("need:")
		if i < nxt.size() and not is_need_chip:
			chip.add_child(_mk_label("→", 11, C_PET_GOLD))
			var nxt_lbl := _mk_label(str((nxt[i] as Dictionary).get("text", "")), 12, C_PET_GREEN_LIGHT)
			nxt_lbl.name = "RoomModuleNext" if i == 0 else "RoomModuleNextStat"
			nxt_lbl.tooltip_text = tip
			chip.add_child(nxt_lbl)
		if i < cur.size() - 1:
			var gap := Control.new()
			gap.name = "RoomStatGap"
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			shb.add_child(gap)
	if sel_owned and upgradeable:
		var up_tip := "Niveau %d : %s → niveau %d : %s" % [level, whole_cur, level + 1, whole_nxt]
		shb.tooltip_text = up_tip
	else:
		shb.tooltip_text = "Niveau %d : %s" % [level, whole_cur]

func _build_room_module_row(rid: String, defs: Array, owned: Dictionary) -> void:
	## Grille de tuiles sur 5 colonnes, comme les objets de la cour PET : une rangée
	## pour 5 modules ou moins, deux rangées au-delà (Atelier principal : 7 modules).
	var grid := GridContainer.new()
	grid.name = "RoomTabsGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_body.add_child(grid)
	for raw_item in defs:
		var item: Dictionary = raw_item
		var item_id := str(item.get("id", ""))
		var has_it: bool = owned.has(item_id)
		var selected := item_id == _room_selected_item
		var tab := Button.new()
		tab.name = "RoomTab_" + item_id
		tab.custom_minimum_size = Vector2(0, 118)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_NONE
		tab.tooltip_text = "%s — %s" % [str(item.get("name", "")), game.room_item_effect_text(rid, item_id, 1)]
		_style_room_tab(tab, selected, has_it)
		tab.pressed.connect(_on_room_tab_selected.bind(item_id))
		grid.add_child(tab)
		var icon_center := CenterContainer.new()
		icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tab.add_child(icon_center)
		var glyph_col := C_PET_TILE_ICON if selected else (Color.WHITE if has_it else Color(0.62, 0.74, 0.88))
		icon_center.add_child(HudGlyph.new(_room_item_glyph(str(item.get("type", ""))), glyph_col, 42.0))
		var badge_data := _room_tile_badge(rid, item_id)
		var badge := PanelContainer.new()
		badge.name = "Badge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_sb := _sb(badge_data.get("bg", C_PET_GREEN), Color(1, 1, 1, 0.45), 1, 6, 0.0, false)
		badge_sb.content_margin_left = 4.0
		badge_sb.content_margin_right = 4.0
		badge_sb.content_margin_top = 1.0
		badge_sb.content_margin_bottom = 1.0
		badge.add_theme_stylebox_override("panel", badge_sb)
		badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		badge.offset_left = -35.0
		badge.offset_top = -27.0
		badge.offset_right = -5.0
		badge.offset_bottom = -5.0
		var badge_lbl := _mk_label(str(badge_data.get("text", "+")), int(badge_data.get("font", 12)), badge_data.get("fg", C_PET_TEXT))
		badge_lbl.name = "BadgeLabel"
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(badge_lbl)
		tab.add_child(badge)
		room_tabs[item_id] = tab
	# Cases vides de la dernière rangée : garde 5 colonnes de largeur égale.
	var cols_used := defs.size() % 5
	if cols_used != 0:
		for _i in range(5 - cols_used):
			var spacer := Control.new()
			spacer.name = "RoomTabSpacer"
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(spacer)

func _on_upgrade_item_pressed(room_id: String, item_id: String) -> void:
	if game == null:
		return
	var key := "upgrade:" + room_id + ":" + item_id
	if _room_armed != key:
		_room_armed = key
		_refresh_room_panel(true)
		return
	_room_armed = ""
	if game.upgrade_room_item(room_id, item_id):
		game.save_game()
		_refresh_all()
	_refresh_room_panel(true)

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
		_room_selected_item = ""
		game.save_game()
		_refresh_all()
		# L'événement room_updated a pu construire la fiche avant la remise à zéro :
		# on la reconstruit pour que la sélection soit le premier module à installer.
		_refresh_room_panel()
	else:
		_refresh_room_panel()

func _on_buy_item_pressed(room_id: String, item_id: String = "") -> void:
	if game == null:
		return
	if item_id == "" and game.next_room_item(room_id).is_empty():
		return
	var key := "buy:" + room_id
	if _room_armed != key:
		_room_armed = key
		_refresh_room_panel()
		return
	_room_armed = ""
	if game.purchase_room_item(room_id, item_id):
		_room_selected_item = ""
		game.save_game()
		_refresh_all()
		# L'événement room_updated a pu rafraîchir le panneau avant la remise à zéro de
		# la sélection : on réaffiche la fiche sur le module suivant.
		_refresh_room_panel()
	else:
		_refresh_room_panel()

# ───────────────────────────── Tutoriel : main pointeuse ─────────────────────────────

func _build_tutorial_overlay() -> void:
	tutorial_layer = Control.new()
	tutorial_layer.name = "TutorialLayer"
	tutorial_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tutorial_layer)
	tutorial_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial_layer.visible = false
	tutorial_hint = PanelContainer.new()
	tutorial_hint.name = "TutorialHint"
	tutorial_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_hint.add_theme_stylebox_override("panel", _sb(C_PET_BUBBLE, C_PET_BLUE, 3, 14, 9.0, true))
	tutorial_hint.visible = false
	tutorial_layer.add_child(tutorial_hint)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_hint.add_child(hb)
	hb.add_child(HudGlyph.new("arrow_down", C_PET_ORANGE, 18.0))
	tutorial_label = _mk_label("", 13, Color(0.11, 0.23, 0.40), true)
	tutorial_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tutorial_label)
	hb.add_child(HudGlyph.new("bolt", C_PET_BLUE, 16.0))
	tutorial_hand = PointingHand.new()
	tutorial_hand.name = "TutorialPointingHand"
	tutorial_layer.add_child(tutorial_hand)
	tutorial_hand.visible = false
	tutorial_hand.set_process(false)

func show_tutorial_pointer(target: Control, text: String, step: String = "custom") -> void:
	## Affiche la main pointeuse bleue et sa bulle sur une cible (tuile du dock, carte…).
	if tutorial_layer == null or tutorial_hand == null or target == null:
		return
	tutorial_target = target
	_tutorial_step = step
	tutorial_label.text = text
	_tutorial_active = true
	tutorial_layer.visible = true
	tutorial_hint.visible = true
	tutorial_hand.visible = true
	tutorial_hand.set_process(true)
	_place_tutorial.call_deferred()

func hide_tutorial_pointer(step: String = "") -> void:
	if step != "" and _tutorial_step != step:
		return
	_tutorial_active = false
	_tutorial_step = ""
	tutorial_target = null
	if tutorial_layer != null:
		tutorial_layer.visible = false
	if tutorial_hand != null:
		tutorial_hand.visible = false
		tutorial_hand.set_process(false)
	if tutorial_hint != null:
		tutorial_hint.visible = false

func _start_boutique_tutorial() -> void:
	if game == null or dock_buttons.is_empty() or not dock_buttons.has("shop"):
		return
	if menu_open or is_modal_open() or (room_panel != null and room_panel.visible):
		return
	var target := dock_buttons["shop"]["button"] as Control
	show_tutorial_pointer(target, "Touchez BOUTIQUE pour ouvrir les améliorations.", "boutique")

func _place_tutorial() -> void:
	if not _tutorial_active or tutorial_target == null or not is_instance_valid(tutorial_target) or tutorial_layer == null:
		return
	var origin := root.get_global_rect().position if root != null else Vector2.ZERO
	var gr := tutorial_target.get_global_rect()
	var tr := Rect2(gr.position - origin, gr.size)
	if tr.size.x <= 0.0 or tr.size.y <= 0.0:
		return
	var center := tr.get_center()
	var root_size := root.size if (root != null and root.size.x > 1.0) else Vector2(720.0, 1280.0)
	# Fingertip near the right part of the target: the hand body sits out of the text.
	var hand_pos := Vector2(tr.end.x - 10.0, center.y + 24.0) - tutorial_hand.size * 0.5
	hand_pos.x = clampf(hand_pos.x, 4.0, root_size.x - tutorial_hand.size.x - 4.0)
	hand_pos.y = clampf(hand_pos.y, 140.0, root_size.y - tutorial_hand.size.y - 16.0)
	tutorial_hand.position = hand_pos
	if tutorial_hint != null and tutorial_label != null:
		var side_hint := tr.position.y >= 138.0 and tr.end.x < root_size.x * 0.52 and tr.position.y < 430.0
		var hint_w := 430.0
		var hx := clampf(center.x - hint_w * 0.5, 10.0, root_size.x - hint_w - 10.0)
		var hy := tr.position.y - 62.0
		if side_hint:
			hx = tr.end.x + 24.0
			hint_w = clampf(root_size.x - hx - 10.0, 280.0, 430.0)
			hy = clampf(tr.position.y + 2.0, 144.0, root_size.y - 120.0)
		else:
			if hy < 148.0:
				hy = tr.end.y + 16.0
			hy = clampf(hy, 144.0, root_size.y - 120.0)
		tutorial_label.custom_minimum_size.x = hint_w - 76.0
		var hint_h := maxf(46.0, tutorial_hint.get_combined_minimum_size().y)
		tutorial_hint.position = Vector2(hx, hy)
		tutorial_hint.size = Vector2(hint_w, hint_h)
