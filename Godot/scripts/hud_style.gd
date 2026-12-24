extends CanvasLayer
## Socle partagé du HUD : palette, pictogrammes, état des widgets, styles et
## contrat des rappels implémentés par les couches filles (popups, panneau de pièce, HUD).

signal quit_retry_requested
signal quit_without_save_confirmed
signal quit_cancel_requested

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
const C_MUTED := Color(0.80, 0.86, 0.94)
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
const C_PET_SUBTEXT := Color(0.88, 0.94, 1.0)
const C_PET_BUBBLE := Color(0.918, 0.965, 1.0)
const C_PET_TAB_SELECTED := Color(0.737, 0.902, 1.0)
const C_PET_TAB_OWNED := Color(0.310, 0.580, 0.870)
const C_PET_TAB_LOCKED := Color(0.070, 0.133, 0.230)
const C_PET_TILE_LIGHT := Color(0.871, 0.969, 1.0)
const C_PET_TILE_ICON := Color(0.08, 0.20, 0.34)
const C_PET_PORTRAIT_TECH := Color(0.16, 0.30, 0.52)
const C_PET_PORTRAIT_CASHIER := Color(0.13, 0.32, 0.24)
const MENU_REFRESH_INTERVAL := 0.25
const LEVEL_TIP_TEXT_WIDTH := 330.0
const MENU_TOP_OFFSET := 100.0
# Barre supérieure compacte : seul HUD permanent.
const C_BAR_PANEL := Color(0.070, 0.095, 0.160, 0.94)
const C_BAR_INCOME := Color(0.29, 0.86, 0.44)
const C_BAR_ORANGE := Color(0.937, 0.463, 0.137)
const C_PLUS_ORANGE := Color(0.965, 0.60, 0.18)
const C_PLUS_BLUE := Color(0.16, 0.62, 0.98)
const C_PLUS_GOLD := Color(0.965, 0.77, 0.24)
const C_INFO_BLUE := Color(0.17, 0.53, 0.98)
const BAR_SPRITE_HEIGHT := 24.0
## Durée d'affichage de la main du tutoriel avant masquage automatique (secondes).
const TUTORIAL_AUTO_HIDE := 12.0

const TABS := [
	["shop", "BOUTIQUE"],
	["workbenches", "ÉTABLIS"],
	["employees", "EMPLOYÉS"],
	["tools", "ÉQUIPEMENTS"],
	["contracts", "CONTRATS"],
	["system", "SYSTÈME"],
]

const TAB_ICONS := {
	"shop": ["tab_shop", C_GOLD],
	"workbenches": ["tab_workbenches", C_CYAN],
	"employees": ["tab_employees", C_CYAN_SOFT],
	"tools": ["tab_tools", C_CYAN],
	"contracts": ["tab_contracts", C_GOLD],
	"system": ["gear", C_MUTED],
}

## Pictogrammes du HUD : dessins vectoriels originaux (procéduraux), sans texture externe.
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
			"balance":
				## Graphique en hausses (compteur de bénéfice de la barre supérieure).
				var base_y := c.y + r * 0.72
				var bars := [[-0.66, 0.22], [-0.18, -0.08], [0.30, -0.38]]
				for raw_bar in bars:
					var bx: float = float(raw_bar[0])
					var top: float = float(raw_bar[1])
					draw_rect(Rect2(c.x + bx * r, c.y + top * r, r * 0.30, base_y - (c.y + top * r)), color.darkened(0.18))
				var trend := PackedVector2Array([c + Vector2(-r * 0.72, r * 0.06), c + Vector2(-r * 0.20, -r * 0.34), c + Vector2(r * 0.10, -r * 0.12), c + Vector2(r * 0.66, -r * 0.68)])
				draw_polyline(trend, color, maxf(2.0, r * 0.18), true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.72, -r * 0.76), c + Vector2(r * 0.34, -r * 0.66), c + Vector2(r * 0.62, -r * 0.38)]), color)
			"gems":
				## Diamant taillé (compteur de niveau).
				var outer := PackedVector2Array([c + Vector2(0.0, -r * 0.78), c + Vector2(r * 0.76, -r * 0.20), c + Vector2(0.0, r * 0.84), c + Vector2(-r * 0.76, -r * 0.20)])
				draw_colored_polygon(outer, color.darkened(0.28))
				var inner := PackedVector2Array([c + Vector2(0.0, -r * 0.58), c + Vector2(r * 0.56, -r * 0.16), c + Vector2(0.0, r * 0.62), c + Vector2(-r * 0.56, -r * 0.16)])
				draw_colored_polygon(inner, color)
				draw_line(c + Vector2(-r * 0.56, -r * 0.16), c + Vector2(r * 0.56, -r * 0.16), color.lightened(0.35), maxf(1.2, r * 0.10), true)
				draw_line(c + Vector2(0.0, -r * 0.58), c + Vector2(0.0, r * 0.62), color.lightened(0.25), maxf(1.0, r * 0.08), true)
			"sleep":
				## Croissant de lune (mode nuit / horloge).
				draw_arc(c + Vector2(-r * 0.08, 0.0), r * 0.68, 0.42, PI * 1.58, 24, color, maxf(2.2, r * 0.34), true)
				draw_circle(c + Vector2(r * 0.42, -r * 0.22), r * 0.13, color)
				draw_circle(c + Vector2(r * 0.62, r * 0.24), r * 0.08, color.lightened(0.25))
			"info":
				## Pastille d'information « i ».
				draw_arc(c, r * 0.74, 0.0, TAU, 32, color, maxf(2.0, r * 0.18), true)
				draw_circle(c + Vector2(0.0, -r * 0.36), maxf(1.6, r * 0.13), color)
				draw_rect(Rect2(c.x - r * 0.10, c.y - r * 0.08, r * 0.20, r * 0.56), color)
			"plus":
				## Signe plus des boutons d'amélioration.
				var pw := maxf(3.2, r * 0.36)
				draw_line(c + Vector2(-r * 0.62, 0.0), c + Vector2(r * 0.62, 0.0), color, pw, true)
				draw_line(c + Vector2(0.0, -r * 0.62), c + Vector2(0.0, r * 0.62), color, pw, true)
			_:
				draw_circle(c, r, color)

## Rond d'expérience du HUD : disque plein bleu nuit, liseré or et anneau de progression
## dans le niveau (cyan, or au niveau maximum). Clic ou Entrée/Espace = page de niveau.
class XpRingBadge extends Control:
	signal pressed
	const COL_RING_DARK := Color(0.045, 0.075, 0.125, 0.98)
	const COL_TRACK := Color(0.145, 0.235, 0.38, 1.0)
	const COL_DISC := Color(0.070, 0.095, 0.160, 0.98)
	const COL_CYAN := Color(0.25, 0.75, 0.99)
	const COL_GOLD := Color(1.0, 0.80, 0.30)
	const COL_INNER_GOLD := Color(0.906, 0.796, 0.353)
	const COL_CYAN_SOFT := Color(0.56, 0.87, 1.0)
	const COL_TEXT_SHADOW := Color(0.02, 0.03, 0.07, 0.9)
	var level: int = 1
	var progress: float = 0.0
	var maxed: bool = false
	var interactive: bool = true
	var _hover: bool = false
	var _down: bool = false

	func _init(p_size: float = 54.0) -> void:
		custom_minimum_size = Vector2(p_size, p_size)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func set_state(p_level: int, p_progress: float, p_maxed: bool) -> void:
		var clamped := clampf(p_progress, 0.0, 1.0)
		if level == p_level and is_equal_approx(progress, clamped) and maxed == p_maxed:
			return
		level = p_level
		progress = clamped
		maxed = p_maxed
		queue_redraw()

	func set_interactive(enabled: bool) -> void:
		interactive = enabled
		mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
		focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

	func _on_mouse_entered() -> void:
		if not interactive:
			return
		_hover = true
		queue_redraw()

	func _on_mouse_exited() -> void:
		_hover = false
		_down = false
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not interactive:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_down = true
					queue_redraw()
					accept_event()
				elif _down:
					_down = false
					queue_redraw()
					accept_event()
					pressed.emit()
		elif event.is_action_pressed("ui_accept") or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A):
			## Entrée, Espace (action ui_accept remappable) ou bouton A de la manette.
			accept_event()
			pressed.emit()

	func _shift_color(col: Color, amount: float) -> Color:
		if amount > 0.0:
			return col.lightened(amount)
		if amount < 0.0:
			return col.darkened(-amount)
		return col

	func _draw() -> void:
		var c := size * 0.5
		var radius := minf(size.x, size.y) * 0.5
		if radius < 6.0:
			return
		var lift := 0.0
		if _down:
			lift = -0.12
		elif _hover:
			lift = 0.08
		# Ombre douce, fond sombre circulaire puis piste de progression.
		draw_circle(c + Vector2(0.0, 1.5), radius - 1.0, Color(0.0, 0.0, 0.0, 0.30))
		draw_circle(c, radius - 1.0, COL_RING_DARK)
		var ring_r := radius - 5.2
		var ring_w := maxf(3.6, radius * 0.16)
		draw_arc(c, ring_r, 0.0, TAU, 64, COL_TRACK, ring_w, true)
		if progress > 0.002:
			var arc_col := _shift_color(COL_GOLD if maxed else COL_CYAN, lift)
			draw_arc(c, ring_r, -PI * 0.5, -PI * 0.5 + TAU * progress, 64, arc_col, ring_w, true)
		# Disque intérieur plein et liseré or, comme sur l'image mais en plus simple.
		var disc_r := radius - 9.2
		draw_circle(c, disc_r, _shift_color(COL_DISC, lift))
		var inner_col := COL_GOLD if (maxed or _hover) else COL_INNER_GOLD
		draw_arc(c, disc_r - 1.2, 0.0, TAU, 48, _shift_color(inner_col, lift), 1.8, true)
		# Numéro de niveau centré.
		var font := ThemeDB.fallback_font
		if font != null:
			var txt := str(level)
			var fs := clampi(int(round(disc_r * 1.35)), 12, 32)
			var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var pos := Vector2(c.x - ts.x * 0.5, c.y + ts.y * 0.32)
			draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, COL_TEXT_SHADOW)
			draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _shift_color(COL_GOLD, lift))
		if has_focus():
			draw_arc(c, radius - 1.5, 0.0, TAU, 64, COL_CYAN_SOFT, 2.0, true)

## Main pointeuse bleue à contour blanc du tutoriel (dessin vectoriel original).
class PointingHand extends Control:
	var _t: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(92, 92)
		size = Vector2(92, 92)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var bob := sin(_t * 4.8) * 5.0
		var pulse := 1.0 + sin(_t * 4.8) * 0.035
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

## Portrait vectoriel original (procédural) d'un employé : technicien ou caissier.
class HudPortrait extends Control:
	var role_type: String = "technician"

	func _init(p_role_type: String = "technician") -> void:
		role_type = p_role_type
		custom_minimum_size = Vector2(46, 46)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 4.0 or h < 4.0:
			return
		var cx := w * 0.5
		var r := minf(w, h) * 0.5
		var is_tech := role_type == "technician"
		var skin := Color(0.96, 0.79, 0.64)
		var skin_shadow := Color(0.82, 0.61, 0.46)
		var eye := Color(0.10, 0.13, 0.19)
		# Épaules et tenue (dôme coupé par le bas du portrait).
		var outfit := Color(0.88, 0.90, 0.94) if is_tech else Color(0.94, 0.90, 0.80)
		draw_circle(Vector2(cx, h + r * 0.26), r * 1.16, outfit)
		if is_tech:
			# Gilet haute visibilité jaune à bandes réfléchissantes.
			draw_rect(Rect2(cx - r * 0.64, h - r * 0.52, r * 0.34, r * 0.54), Color(0.96, 0.78, 0.20))
			draw_rect(Rect2(cx + r * 0.30, h - r * 0.52, r * 0.34, r * 0.54), Color(0.96, 0.78, 0.20))
			draw_rect(Rect2(cx - r * 0.60, h - r * 0.32, r * 0.26, r * 0.08), Color(0.92, 0.96, 1.0))
			draw_rect(Rect2(cx + r * 0.34, h - r * 0.32, r * 0.26, r * 0.08), Color(0.92, 0.96, 1.0))
		else:
			# Tablier vert et col crème.
			draw_rect(Rect2(cx - r * 0.40, h - r * 0.54, r * 0.80, r * 0.58), Color(0.16, 0.50, 0.32))
			draw_rect(Rect2(cx - r * 0.36, h - r * 0.12, r * 0.72, r * 0.10), Color(0.10, 0.36, 0.24))
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - r * 0.20, h - r * 0.56), Vector2(cx, h - r * 0.40), Vector2(cx + r * 0.20, h - r * 0.56),
			]), Color(0.98, 0.94, 0.84))
		# Cou, oreilles et visage.
		var head := Vector2(cx, h * 0.45)
		draw_rect(Rect2(cx - r * 0.16, head.y + r * 0.26, r * 0.32, r * 0.32), skin_shadow)
		draw_circle(head + Vector2(-r * 0.50, r * 0.04), r * 0.11, skin_shadow)
		draw_circle(head + Vector2(r * 0.50, r * 0.04), r * 0.11, skin_shadow)
		draw_circle(head, r * 0.56, skin)
		# Yeux et sourire.
		draw_circle(head + Vector2(-r * 0.20, -r * 0.02), r * 0.070, eye)
		draw_circle(head + Vector2(r * 0.20, -r * 0.02), r * 0.070, eye)
		draw_circle(head + Vector2(-r * 0.18, -r * 0.045), r * 0.022, Color.WHITE)
		draw_circle(head + Vector2(r * 0.22, -r * 0.045), r * 0.022, Color.WHITE)
		draw_arc(head + Vector2(0, r * 0.12), r * 0.18, 0.25, PI - 0.25, 10, Color(0.55, 0.28, 0.22), maxf(1.4, r * 0.055), true)
		if is_tech:
			# Casque de chantier blanc et badge.
			var hat := Color(0.95, 0.97, 0.99)
			draw_arc(head + Vector2(0, -r * 0.04), r * 0.60, PI, TAU, 20, hat, r * 0.20, true)
			draw_rect(Rect2(cx - r * 0.66, head.y - r * 0.27, r * 1.32, r * 0.12), hat)
			draw_rect(Rect2(cx - r * 0.05, head.y - r * 0.72, r * 0.10, r * 0.50), Color(0.86, 0.90, 0.94))
			draw_rect(Rect2(cx - r * 0.12, h - r * 0.30, r * 0.24, r * 0.16), Color(0.22, 0.56, 0.86))
		else:
			# Casquette verte, oreillette et micro de caisse.
			var cap := Color(0.18, 0.54, 0.34)
			draw_arc(head + Vector2(0, -r * 0.06), r * 0.58, PI, TAU, 20, cap, r * 0.22, true)
			draw_rect(Rect2(cx - r * 0.68, head.y - r * 0.28, r * 1.36, r * 0.12), cap.darkened(0.18))
			draw_circle(head + Vector2(r * 0.54, r * 0.06), r * 0.13, Color(0.14, 0.18, 0.24))
			draw_arc(head, r * 0.62, -PI * 0.25, PI * 0.42, 12, Color(0.14, 0.18, 0.24), maxf(1.4, r * 0.07), true)
			draw_line(head + Vector2(r * 0.48, r * 0.34), head + Vector2(r * 0.20, r * 0.42), Color(0.14, 0.18, 0.24), maxf(1.4, r * 0.065), true)
			draw_circle(head + Vector2(r * 0.18, r * 0.42), r * 0.07, Color(0.14, 0.18, 0.24))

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
var help_popup: PanelContainer
var home_btn: Button
var top_bar: PanelContainer
var money_panel: PanelContainer
var gauge_panel: PanelContainer
var level_panel: PanelContainer
var clock_panel: PanelContainer
var money_label: Label
var income_label: Label
var rep_label: Label
var clients_label: Label
var level_label: Label
var clock_label: Label
var plus_rep_btn: Button
var plus_clients_btn: Button
var plus_level_btn: Button
var info_button: Button
var settings_button: Button
var settings_panel: PanelContainer
var settings_save_button: Button
var settings_reset_card: PanelContainer
var settings_reset_button: Button
var settings_confirm_panel: PanelContainer
var settings_confirm_ok: Button
var xp_ring: XpRingBadge
var level_page: PanelContainer
var xp_page_ring: XpRingBadge
var level_page_level_label: Label
var level_page_total_label: Label
var level_page_bar: ProgressBar
var level_page_xp_label: Label
var level_page_next_label: Label
var level_page_bonus_label: Label
var level_page_close_button: Button
var level_chip: PanelContainer
var level_tip: PanelContainer
var level_tip_label: Label
var _level_tip_zone: String = ""
var speed_buttons: Dictionary = {}
var daily_button: Button
var daily_badge: PanelContainer
var daily_popup: Control
var daily_tiles_box: GridContainer
var daily_streak_label: Label
var daily_claim_button: Button
var offline_popup: Control
var offline_body: VBoxContainer
var offline_dismiss_button: Button
var save_warning_popup: Control
var save_warning_body: Label
var save_warning_backup_button: Button
var save_warning_new_game_button: Button
var save_warning_close_button: Button
var quit_save_popup: Control
var quit_save_body: Label
var quit_save_hint: Label
var quit_save_retry_button: Button
var quit_save_skip_button: Button
var quit_save_cancel_button: Button
var _save_warning_preserved_path: String = ""
var _save_warning_error_visible: bool = false
var _bg_focus_saved: Dictionary = {}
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
var settings_open: bool = false
var settings_armed: bool = false
var level_page_open: bool = false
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
var _bar_accum: float = 0.0
var _clock_minute: int = -1
var _clients_tip_sig: String = ""
var _room_panel_sig: String = ""
var _room_armed: String = ""
var _room_selected_item: String = ""
var _speed_style_key: String = ""
var _room_fit_token: int = 0
var _tutorial_active: bool = false
var _tutorial_elapsed: float = 0.0
var _tutorial_step: String = ""

# ───────────────────────────── Contrat des couches filles ─────────────────────────────
# Rappels déclarés ici pour que les modules du HUD les appellent sans appel dynamique.
# Ils sont surchargés dans hud_rooms.gd (fermeture du panneau), hud_menu.gd (fermeture du menu)
# et hud.gd (reste).

func _close_room_panel() -> void:
	pass

func _close_menu() -> void:
	pass

func _close_help_popup() -> void:
	pass

func _close_settings_panel() -> void:
	pass

func _close_level_page() -> void:
	pass

func _refresh_all(_include_menu_rows: bool = true) -> void:
	pass

func _hide_level_tip() -> void:
	pass

func hide_tutorial_pointer(_step: String = "") -> void:
	pass

func _set_menu_open(_open: bool) -> void:
	pass

func _refresh_top_bar() -> void:
	pass

# ───────────────────────────── Styles partagés ─────────────────────────────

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

func _pet_icon_rect(glyph_kind: String, color: Color, height: float = 15.0) -> Control:
	## Icône vectorielle procédurale HudGlyph (aucune texture externe).
	return HudGlyph.new(glyph_kind, color, height)

static func _pet_button_fg(kind: String) -> Color:
	## Contrat unique fond procédural → couleur de texte lisible (>= 4,5:1).
	## Vert et or sont clairs : texte sombre. Rouge, gris et bleu foncé : texte clair.
	match kind:
		"armed":
			return C_ON_ACCENT
		"normal", "green":
			return C_PET_DARK
	return C_PET_TEXT

func _style_pet_button(btn: Button, kind: String, pad_x: float = 12.0, pad_y: float = 6.0) -> void:
	## Bouton d'action procédural original (StyleBoxFlat) : vert, rouge, or, gris ou bleu nuit.
	## Le texte et son fond sont choisis par le même contrat pour tenir >= 4,5:1.
	var fg := _pet_button_fg(kind)
	for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		btn.add_theme_color_override(color_key, fg)
	var bg := C_PET_GREEN
	var border := Color(0.49, 0.91, 0.52)
	match kind:
		"red":
			bg = Color(0.62, 0.11, 0.12)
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
			bg = Color(0.09, 0.39, 0.21)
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
	btn.add_theme_color_override("font_disabled_color", Color(0.88, 0.92, 0.98))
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

func _pet_pill(bg: Color, border: Color, pad_x: float = 8.0, pad_y: float = 4.0) -> StyleBoxFlat:
	var sb := _sb(bg, border, 2, 10, 0.0, false)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
