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
## Panneau « GESTION DE LA PARTIE » (engrenage) et sa confirmation de réinitialisation.
const C_MGMT_BG := Color(0.110, 0.227, 0.420)
const C_MGMT_BORDER := Color(0.290, 0.482, 0.710)
const C_MGMT_LINE := Color(0.235, 0.369, 0.573)
const C_MGMT_TEXT := Color(0.957, 0.976, 1.0)
const C_MGMT_SUB := Color(0.718, 0.812, 0.918)
const C_MGMT_DANGER_BORDER := Color(0.761, 0.357, 0.306)
const C_MGMT_DANGER_TEXT := Color(0.949, 0.557, 0.525)
const C_TILE_SAVE_BG := Color(0.184, 0.424, 0.341)
const C_TILE_SAVE := Color(0.384, 0.886, 0.651)
const C_TILE_RESET_BG := Color(0.365, 0.231, 0.212)
const C_TILE_RESET := Color(0.949, 0.557, 0.494)
const C_MGMT_BLUE := Color(0.114, 0.467, 0.753)
const C_MGMT_RED := Color(0.663, 0.282, 0.267)
const C_MGMT_SLATE := Color(0.306, 0.376, 0.486)
const C_MGMT_RED_CONFIRM := Color(0.620, 0.267, 0.263)
## Pastilles de notification (toasts) : capsule bleu nuit à liseré coloré, pastille à pictogramme
## blanc, message et valeur (corail si négative ou néfaste), chevron.
const C_TOAST_BG := Color(0.114, 0.149, 0.247)
const C_TOAST_TEXT := Color(0.945, 0.957, 0.976)
const C_TOAST_NEG := Color(0.941, 0.333, 0.184)
const C_TOAST_AMBER := Color(0.945, 0.702, 0.275)
const C_TOAST_CHEVRON := Color(0.580, 0.650, 0.760)
## Barre de navigation basse : boutons carrés bleu nuit à liseré bleu clair, icône colorée et
## libellé blanc ; la barre flotte au-dessus du monde, marge basse 10 px. Pastille rouge des
## contrats : contraste ≥ 4,5:1 avec le chiffre blanc.
const C_NAV_BTN := Color(0.063, 0.259, 0.451)
const C_NAV_BTN_EDGE := Color(0.337, 0.588, 0.816)
const C_NAV_BTN_ACTIVE := Color(0.106, 0.376, 0.627)
const C_NAV_BTN_EDGE_ACTIVE := Color(0.620, 0.840, 0.990)
const C_NAV_TEXT := Color(0.925, 0.953, 0.992)
const C_NAV_BADGE := Color(0.84, 0.14, 0.12)
const C_NAV_BADGE_EDGE := Color(1.0, 0.980, 0.960)
const NAV_BAR_HEIGHT := 92.0
const NAV_BOTTOM_MARGIN := 10.0
## Espace réservé sous les panneaux (menu, fiche pièce) au-dessus de la barre basse.
const NAV_TOP_OFFSET := -(NAV_BOTTOM_MARGIN + NAV_BAR_HEIGHT + 8.0)
## Catégories de notification : kind → [liseré, pastille, glyphe, en-tête].
const TOAST_KINDS := {
	"info": [Color(0.310, 0.541, 0.800), Color(0.106, 0.549, 0.980), "info_mark", "INFORMATION"],
	"success": [Color(0.322, 0.729, 0.529), Color(0.145, 0.667, 0.408), "check", "SUCCÈS"],
	"reward": [Color(0.851, 0.651, 0.263), Color(0.933, 0.694, 0.196), "gift", "RÉCOMPENSE"],
	"warning": [C_TOAST_AMBER, C_BAR_ORANGE, "bang", "ATTENTION"],
}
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
# Barre supérieure : panneaux bleu pétrole, compteurs, badge de niveau doré et engrenage bleu.
const C_BAR_PANEL := Color(0.078, 0.212, 0.314)
const C_BAR_PANEL_EDGE := Color(0.125, 0.310, 0.435)
const C_BAR_INCOME := Color(0.180, 0.840, 0.360)
const C_BAR_ORANGE := Color(0.976, 0.580, 0.170)
const C_BAR_MUTED := Color(0.620, 0.730, 0.850)
const C_BAR_GOLD := Color(0.980, 0.790, 0.270)
const C_BAR_PEOPLE := Color(0.560, 0.800, 0.980)
const C_BAR_GEAR := Color(0.106, 0.549, 0.980)
const C_BAR_GEAR_EDGE := Color(0.055, 0.165, 0.290)
## Badge de niveau : anneau et numéro or, disque et contour bleu nuit, pastille et ruban bleu.
const C_BADGE_GOLD := Color(0.965, 0.815, 0.300)
const C_BADGE_GOLD_DARK := Color(0.620, 0.455, 0.130)
const C_BADGE_DISC := Color(0.078, 0.153, 0.280)
const C_BADGE_EDGE := Color(0.063, 0.145, 0.255)
const C_BADGE_RIBBON := Color(0.055, 0.161, 0.298)
const C_BADGE_RIBBON_EDGE := Color(0.720, 0.850, 0.970)
const C_BADGE_TAIL := Color(0.118, 0.565, 0.965)
const C_TILE_HELP_BG := Color(0.133, 0.310, 0.510)
const C_TILE_HELP := Color(0.700, 0.860, 0.980)
## Durée d'affichage de la main du tutoriel avant masquage automatique (secondes).
const TUTORIAL_AUTO_HIDE := 12.0

const TABS := [
	["shop", "BOUTIQUE"],
	["workbenches", "ÉTABLIS"],
	["tools", "ÉQUIPEMENTS"],
	["contracts", "CONTRATS"],
	["system", "SYSTÈME"],
]

const TAB_ICONS := {
	"shop": ["tab_shop", C_GOLD],
	"workbenches": ["tab_workbenches", C_CYAN],
	"tools": ["tab_tools", C_CYAN],
	"contracts": ["tab_contracts", C_GOLD],
	"system": ["gear", C_MUTED],
}

## Pictogrammes du HUD : dessins vectoriels originaux (procéduraux), sans texture externe.
class HudGlyph extends Control:
	var kind: String = "coin"
	var color: Color = Color.WHITE
	## Couleur du trou central du glyphe « gear » (fond du bouton engrenage).
	var hole_color: Color = Color(0.055, 0.085, 0.155, 1.0)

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
				## Pièce verte : anneau et pastille, disque sombre et symbole « $ ».
				draw_circle(c, r, color.darkened(0.34))
				draw_circle(c, r * 0.90, color)
				draw_circle(c, r * 0.66, color.darkened(0.62))
				draw_arc(c, r * 0.68, 0.0, TAU, 28, color.lightened(0.30), maxf(1.4, r * 0.12), true)
				var font := ThemeDB.fallback_font
				var fs := maxi(8, int(r * 1.20))
				var ts := font.get_string_size("$", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				draw_string(font, Vector2(c.x - ts.x * 0.5, c.y + ts.y * 0.30), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color.lightened(0.55))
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
				var back := color.darkened(0.34)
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
				draw_circle(c, r * 0.30, hole_color)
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
			"save":
				## Disquette en contour (enregistrer la partie).
				var lw := maxf(1.5, r * 0.18)
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.74, -r * 0.74), c + Vector2(r * 0.36, -r * 0.74), c + Vector2(r * 0.74, -r * 0.36), c + Vector2(r * 0.74, r * 0.74), c + Vector2(-r * 0.74, r * 0.74), c + Vector2(-r * 0.74, -r * 0.74)]), color, lw, true)
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.32, -r * 0.74), c + Vector2(-r * 0.32, -r * 0.32), c + Vector2(r * 0.24, -r * 0.32), c + Vector2(r * 0.24, -r * 0.74)]), color, lw * 0.85, true)
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.34, r * 0.74), c + Vector2(-r * 0.34, r * 0.18), c + Vector2(r * 0.34, r * 0.18), c + Vector2(r * 0.34, r * 0.74)]), color, lw * 0.85, true)
			"user_x":
				## Personne barrée d'une croix (départ d'un client de l'atelier).
				var lw_u := maxf(1.5, r * 0.17)
				draw_arc(c + Vector2(-r * 0.20, -r * 0.30), r * 0.30, 0.0, TAU, 20, color, lw_u, true)
				draw_arc(c + Vector2(-r * 0.20, r * 0.64), r * 0.52, PI * 1.06, PI * 1.94, 20, color, lw_u, true)
				var xc := c + Vector2(r * 0.58, r * 0.44)
				var xr := r * 0.22
				draw_line(xc + Vector2(-xr, -xr), xc + Vector2(xr, xr), color, lw_u, true)
				draw_line(xc + Vector2(-xr, xr), xc + Vector2(xr, -xr), color, lw_u, true)
			"alert":
				## Triangle d'alerte en contour avec point d'exclamation (réinitialisation).
				var lw_a := maxf(1.6, r * 0.20)
				draw_polyline(PackedVector2Array([c + Vector2(0.0, -r * 0.84), c + Vector2(r * 0.92, r * 0.72), c + Vector2(-r * 0.92, r * 0.72), c + Vector2(0.0, -r * 0.84)]), color, lw_a, true)
				draw_line(c + Vector2(0.0, -r * 0.26), c + Vector2(0.0, r * 0.26), color, lw_a, true)
				draw_circle(c + Vector2(0.0, r * 0.52), maxf(1.2, r * 0.12), color)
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
			"clock_filled":
				## Horloge pleine (pastille orange de l'heure dans la barre supérieure).
				draw_circle(c, r, color.darkened(0.20))
				draw_circle(c, r * 0.92, color)
				draw_arc(c, r * 0.92, 0.0, TAU, 32, color.lightened(0.32), maxf(1.4, r * 0.10), true)
				var hand := Color(1.0, 0.985, 0.94)
				var hw := maxf(2.0, r * 0.22)
				draw_line(c + Vector2(0.0, r * 0.02), c + Vector2(0.0, -r * 0.50), hand, hw, true)
				draw_line(c + Vector2(0.0, r * 0.02), c + Vector2(r * 0.38, r * 0.14), hand, hw, true)
				draw_circle(c + Vector2(0.0, r * 0.02), hw * 0.55, hand)
			"bang":
				## Point d'exclamation (pastille d'alerte des notifications).
				var bw := maxf(2.0, r * 0.20)
				draw_line(c + Vector2(0.0, -r * 0.58), c + Vector2(0.0, r * 0.02), color, bw * 2.0, true)
				draw_circle(c + Vector2(0.0, -r * 0.58), bw, color)
				draw_circle(c + Vector2(0.0, r * 0.02), bw, color)
				draw_circle(c + Vector2(0.0, r * 0.58), bw * 1.08, color)
			"info_mark":
				## Lettre « i » (pastille d'information des notifications).
				var iw := maxf(2.0, r * 0.20)
				draw_circle(c + Vector2(0.0, -r * 0.56), iw * 1.08, color)
				draw_line(c + Vector2(0.0, -r * 0.18), c + Vector2(0.0, r * 0.56), color, iw * 2.0, true)
				draw_circle(c + Vector2(0.0, r * 0.56), iw, color)
			"chevron_right":
				## Chevron « > » des pastilles de notification.
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.32, -r * 0.56), c + Vector2(r * 0.32, 0.0), c + Vector2(-r * 0.32, r * 0.56)]), color, maxf(2.0, r * 0.34), true)
			"ribbon_tails":
				## Ruban bleu à encoche en V sous la pastille « Niveau ».
				var rw := size.x
				var rh := size.y
				var poly := PackedVector2Array([Vector2(1.5, 0.0), Vector2(rw - 1.5, 0.0), Vector2(rw, rh), Vector2(rw * 0.5, rh * 0.32), Vector2(0.0, rh)])
				draw_colored_polygon(poly, color)
				draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[0]]), color.darkened(0.34), maxf(1.4, rh * 0.10), true)
			_:
				draw_circle(c, r, color)

## Pastille ronde d'une notification : disque coloré, liseré clair et pictogramme blanc.
class ToastBadge extends Control:
	var badge_color: Color = Color(1, 1, 1)
	var glyph_kind: String = "bang"

	func _init(p_glyph: String = "bang", p_color: Color = Color(1, 1, 1), diameter: float = 36.0) -> void:
		glyph_kind = p_glyph
		badge_color = p_color
		custom_minimum_size = Vector2(diameter, diameter)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gs := diameter * 0.62
		var glyph := HudGlyph.new(p_glyph, Color(1, 1, 1), gs)
		glyph.name = "BadgeGlyph"
		glyph.position = Vector2((diameter - gs) * 0.5, (diameter - gs) * 0.5)
		add_child(glyph)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, badge_color.darkened(0.32))
		draw_circle(c, r * 0.92, badge_color)
		draw_arc(c, r * 0.92, 0.0, TAU, 32, badge_color.lightened(0.32), maxf(1.6, r * 0.09), true)

## Icônes couleur de la barre de navigation basse : dessins vectoriels originaux (aucune
## texture externe). Grille de dessin 46 × 46 (zone utile 3..43), adaptée à la taille réelle.
class NavIcon extends Control:
	const OUTLINE := Color(0.055, 0.118, 0.212)
	const STEEL := Color(0.878, 0.925, 0.980)
	const STEEL_LIGHT := Color(0.965, 0.980, 1.0)
	const STEEL_SHADE := Color(0.620, 0.735, 0.870)
	const WOOD := Color(0.960, 0.670, 0.180)
	const WOOD_LIGHT := Color(1.0, 0.810, 0.380)
	const RED := Color(0.914, 0.250, 0.190)
	const WHITE := Color(0.973, 0.980, 0.992)
	const SHOP_BODY := Color(0.835, 0.895, 0.960)
	const SHOP_BASE := Color(0.560, 0.670, 0.800)
	const SKY := Color(0.290, 0.710, 0.960)
	const SKY_LIGHT := Color(0.560, 0.845, 1.0)
	const SKIN := Color(0.960, 0.970, 0.990)
	const GREEN := Color(0.243, 0.722, 0.420)
	const TEAL := Color(0.235, 0.690, 0.660)
	const BLUE := Color(0.250, 0.690, 0.950)
	const ORANGE := Color(0.949, 0.560, 0.165)
	const RED_TORSO := Color(0.894, 0.345, 0.235)
	const APRON := Color(0.170, 0.255, 0.420)
	const GOLD := Color(0.867, 0.650, 0.255)
	const GOLD_LIGHT := Color(0.965, 0.745, 0.290)
	const PAPER := Color(0.957, 0.973, 0.990)
	const PAPER_EDGE := Color(0.655, 0.745, 0.845)
	const PAPER_LINE := Color(0.420, 0.600, 0.780)
	const BAR_GREEN := Color(0.247, 0.745, 0.337)
	const BAR_GREEN_L := Color(0.600, 0.900, 0.600)
	const BAR_YELLOW := Color(0.953, 0.710, 0.196)
	const BAR_YELLOW_L := Color(1.0, 0.855, 0.470)
	const BAR_PURPLE := Color(0.647, 0.420, 0.867)
	const BAR_PURPLE_L := Color(0.800, 0.620, 0.960)
	const CART := Color(0.878, 0.933, 0.992)
	const CART_FILL := Color(0.420, 0.620, 0.860)

	var kind: String = "nav_build"
	var _k: float = 1.0
	var _o: Vector2 = Vector2.ZERO

	func _init(p_kind: String, icon_size: float = 46.0) -> void:
		kind = p_kind
		custom_minimum_size = Vector2(icon_size, icon_size)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _pt(x: float, y: float) -> Vector2:
		return _o + Vector2(x, y) * _k

	func _tx(pts: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in pts:
			out.append(_o + p * _k)
		return out

	func _rrect(x: float, y: float, w: float, h: float, rad: float, fill: Color, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
		## Rectangle arrondi (StyleBoxFlat) : remplissage et contour optionnels.
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(int(round(rad * _k)))
		if bw > 0.0 and border.a > 0.001:
			sb.border_color = border
			sb.set_border_width_all(maxi(1, int(round(bw * _k))))
		draw_style_box(sb, Rect2(_o + Vector2(x, y) * _k, Vector2(w, h) * _k))

	func _circ(x: float, y: float, rad: float, fill: Color, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
		if bw > 0.0 and border.a > 0.001:
			draw_circle(_pt(x, y), (rad + bw) * _k, border)
		draw_circle(_pt(x, y), rad * _k, fill)

	func _poly(pts: PackedVector2Array, fill: Color, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
		var out := _tx(pts)
		draw_colored_polygon(out, fill)
		if bw > 0.0 and border.a > 0.001 and out.size() >= 3:
			var closed := PackedVector2Array(out)
			closed.append(out[0])
			draw_polyline(closed, border, maxf(1.0, bw * _k), true)

	func _stroke(pts: PackedVector2Array, color: Color, width: float, round_caps: bool = true) -> void:
		var out := _tx(pts)
		if out.size() < 2:
			return
		var w := width * _k
		draw_polyline(out, color, w, true)
		for i in range(1, out.size()):
			if round_caps or i < out.size() - 1:
				draw_circle(out[i], w * 0.5, color)
		if round_caps:
			draw_circle(out[0], w * 0.5, color)

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 4.0:
			return
		_k = s / 40.0
		_o = (size - Vector2(s, s)) * 0.5 - Vector2(3.0, 3.0) * _k
		match kind:
			"nav_shop":
				_draw_shop()
			"nav_staff":
				_draw_staff()
			"nav_contracts":
				_draw_contracts()
			"nav_stats":
				_draw_stats()
			"nav_cart":
				_draw_cart()
			_:
				_draw_build()

	func _draw_build() -> void:
		## Marteau : manche en bois et tête d'acier (panne à gauche, face à droite).
		var h0 := Vector2(12.4, 36.2)
		var h1 := Vector2(24.2, 19.4)
		draw_line(_pt(h0.x, h0.y), _pt(h1.x, h1.y), OUTLINE, 8.8 * _k, true)
		_circ(h0.x, h0.y, 4.4, OUTLINE)
		draw_line(_pt(h0.x, h0.y), _pt(h1.x, h1.y), WOOD, 5.8 * _k, true)
		_circ(h0.x, h0.y, 2.9, WOOD)
		draw_line(_pt(h0.x - 1.0, h0.y - 0.6), _pt(h1.x - 1.0, h1.y - 0.6), WOOD_LIGHT, 1.4 * _k, true)
		_poly(PackedVector2Array([Vector2(23.4, 10.4), Vector2(19.2, 8.6), Vector2(14.2, 9.0), Vector2(10.4, 12.6), Vector2(14.8, 14.0), Vector2(19.8, 13.4), Vector2(22.6, 15.0)]), STEEL, OUTLINE, 1.5)
		_poly(PackedVector2Array([Vector2(22.6, 9.4), Vector2(29.8, 11.4), Vector2(28.2, 20.2), Vector2(20.8, 18.0)]), STEEL, OUTLINE, 1.5)
		_poly(PackedVector2Array([Vector2(28.6, 11.6), Vector2(35.4, 14.0), Vector2(33.4, 22.8), Vector2(26.8, 20.2)]), STEEL_LIGHT, OUTLINE, 1.5)
		draw_line(_pt(28.2, 13.2), _pt(26.6, 19.4), STEEL_SHADE, maxf(1.0, 1.3 * _k), true)
		draw_line(_pt(30.2, 12.6), _pt(33.8, 13.9), Color(1.0, 1.0, 1.0, 0.8), maxf(1.0, 1.1 * _k), true)

	func _draw_shop() -> void:
		## Boutique : auvent rouge et blanc à festons, façade claire, vitrine et porte vitrée.
		_rrect(5.0, 8.6, 36.0, 9.6, 1.2, OUTLINE)
		var stripes := [6.0, 12.8, 19.6, 26.4, 33.2]
		for raw_x in stripes:
			_circ(float(raw_x) + 3.4, 18.0, 4.3, OUTLINE)
		for i in stripes.size():
			var x0: float = float(stripes[i])
			var col: Color = RED if i % 2 == 0 else WHITE
			draw_rect(Rect2(_o + Vector2(x0, 9.8) * _k, Vector2(6.8, 8.4) * _k), col)
			_circ(x0 + 3.4, 18.2, 3.4, col)
		_rrect(9.4, 22.2, 27.2, 17.8, 1.8, SHOP_BODY, OUTLINE, 1.5)
		_rrect(10.4, 37.4, 25.2, 2.2, 0.8, SHOP_BASE)
		_rrect(12.2, 25.0, 6.8, 10.8, 1.3, WHITE)
		_rrect(13.3, 26.1, 4.6, 8.6, 0.7, SKY)
		_rrect(21.6, 25.2, 12.6, 8.8, 1.3, WHITE)
		_rrect(22.8, 26.4, 10.2, 6.4, 0.7, SKY_LIGHT)
		draw_line(_pt(24.2, 28.0), _pt(27.2, 28.0), Color(1.0, 1.0, 1.0, 0.75), maxf(1.0, 1.1 * _k), true)

	func _draw_staff() -> void:
		## Équipiers de gauche et de droite (plus petits, derrière), puis le chef d'équipe au centre.
		_rrect(6.4, 29.2, 11.8, 10.4, 3.4, RED_TORSO, OUTLINE, 1.5)
		_rrect(9.9, 30.8, 4.8, 8.8, 1.2, APRON)
		_circ(12.2, 23.8, 5.2, OUTLINE)
		_circ(12.2, 22.7, 4.3, TEAL)
		_circ(12.2, 25.0, 3.4, SKIN)
		draw_line(_pt(8.6, 24.7), _pt(15.8, 24.7), TEAL.darkened(0.25), maxf(1.0, 1.5 * _k), true)
		_rrect(27.8, 29.2, 11.8, 10.4, 3.4, GREEN, OUTLINE, 1.5)
		_rrect(31.3, 30.8, 4.8, 8.8, 1.2, APRON)
		_circ(33.8, 23.8, 5.2, OUTLINE)
		_circ(33.8, 22.7, 4.3, BLUE)
		_circ(33.8, 25.0, 3.4, SKIN)
		draw_line(_pt(30.2, 24.7), _pt(37.4, 24.7), BLUE.darkened(0.25), maxf(1.0, 1.5 * _k), true)
		_rrect(15.2, 27.8, 15.6, 12.8, 3.8, ORANGE, OUTLINE, 1.7)
		_rrect(19.6, 29.6, 6.8, 11.0, 1.6, APRON)
		_circ(23.0, 21.4, 6.6, OUTLINE)
		_circ(23.0, 20.2, 5.3, GREEN)
		_circ(23.0, 23.2, 4.2, SKIN)
		draw_line(_pt(17.9, 22.9), _pt(28.1, 22.9), GREEN.darkened(0.25), maxf(1.2, 1.9 * _k), true)

	func _draw_contracts() -> void:
		## Planchette dorée, feuille blanche, pince et trois lignes cochées.
		_rrect(11.2, 9.4, 23.6, 30.8, 2.6, GOLD, OUTLINE, 1.6)
		_rrect(13.8, 12.8, 18.4, 24.6, 1.2, PAPER, PAPER_EDGE, 1.0)
		_rrect(17.2, 6.6, 11.6, 7.4, 2.2, GOLD_LIGHT, OUTLINE, 1.6)
		_rrect(21.2, 8.6, 3.6, 2.2, 1.1, Color(1.0, 0.905, 0.640))
		var rows: Array = [[18.6, BLUE, 8.2], [24.4, GREEN, 6.2], [30.2, GREEN, 8.2]]
		for raw in rows:
			var ry: float = float(raw[0])
			var col: Color = raw[1]
			var lw: float = float(raw[2])
			_stroke(PackedVector2Array([Vector2(16.0, ry - 0.2), Vector2(17.5, ry + 1.3), Vector2(20.2, ry - 1.7)]), col, 2.0)
			_rrect(21.8, ry - 1.05, lw, 2.1, 1.05, PAPER_LINE)

	func _draw_stats() -> void:
		## Trois barres arrondies (verte, jaune, violette) sur un socle sombre.
		_rrect(9.0, 36.4, 28.0, 2.6, 1.3, Color(0.035, 0.125, 0.235, 0.85))
		_rrect(10.6, 21.8, 7.0, 15.4, 2.2, BAR_GREEN, OUTLINE, 1.4)
		_rrect(11.8, 23.0, 4.6, 1.6, 0.8, BAR_GREEN_L)
		_rrect(19.4, 15.4, 7.0, 21.8, 2.2, BAR_YELLOW, OUTLINE, 1.4)
		_rrect(20.6, 16.6, 4.6, 1.6, 0.8, BAR_YELLOW_L)
		_rrect(28.2, 9.6, 7.0, 27.6, 2.2, BAR_PURPLE, OUTLINE, 1.4)
		_rrect(29.4, 10.8, 4.6, 1.6, 0.8, BAR_PURPLE_L)

	func _draw_cart() -> void:
		## Caddie clair : panier quadrillé, bras et poignée, rail et deux roues.
		var basket := PackedVector2Array([Vector2(15.2, 14.6), Vector2(40.2, 14.6), Vector2(36.4, 29.0), Vector2(19.2, 29.0)])
		_poly(basket, CART_FILL)
		var edge := PackedVector2Array([Vector2(15.2, 14.6), Vector2(40.2, 14.6), Vector2(36.4, 29.0), Vector2(19.2, 29.0), Vector2(15.2, 14.6)])
		draw_polyline(_tx(edge), CART, maxf(1.6, 2.2 * _k), true)
		for t in [0.25, 0.5, 0.75]:
			var fx: float = lerpf(15.2, 40.2, float(t))
			var bx: float = lerpf(19.2, 36.4, float(t))
			draw_line(_pt(fx, 15.8), _pt(bx, 27.8), CART, maxf(1.2, 1.5 * _k), true)
		draw_line(_pt(17.4, 21.8), _pt(38.1, 21.8), CART, maxf(1.2, 1.5 * _k), true)
		_stroke(PackedVector2Array([Vector2(9.6, 9.8), Vector2(14.2, 9.8), Vector2(18.8, 31.2)]), CART, 2.6)
		_circ(9.4, 9.8, 1.9, CART)
		_stroke(PackedVector2Array([Vector2(18.8, 31.2), Vector2(21.6, 34.8), Vector2(37.6, 34.8)]), CART, 2.4)
		for raw_w in [23.0, 35.4]:
			var wx: float = float(raw_w)
			_circ(wx, 39.0, 3.3, CART)
			_circ(wx, 39.0, 1.5, CART_FILL)

## Rond d'expérience du HUD : un disque bleu nuit, un seul anneau de progression
## (cyan, or au niveau maximum) et le numéro de niveau au centre. Clic ou
## Entrée/Espace = page de niveau.
class XpRingBadge extends Control:
	signal pressed
	const COL_DISC := Color(0.070, 0.095, 0.160, 0.98)
	const COL_DISC_HOVER := Color(0.105, 0.140, 0.225, 0.98)
	const COL_DISC_DOWN := Color(0.050, 0.070, 0.120, 0.98)
	const COL_TRACK := Color(0.18, 0.27, 0.42, 1.0)
	const COL_TRACK_HOVER := Color(0.25, 0.36, 0.53, 1.0)
	const COL_CYAN := Color(0.25, 0.75, 0.99)
	const COL_GOLD := Color(1.0, 0.80, 0.30)
	const COL_FOCUS := Color(0.86, 0.96, 1.0)
	const COL_TEXT := Color(0.94, 0.97, 1.0)
	const COL_TEXT_GOLD := Color(1.0, 0.84, 0.40)
	# Badge détaillé de la page de niveau (grand format) : lunette bleu-gris, piste à crans,
	# liseré doré, disque sombre, arc en dégradé turquoise → bleu (or au max) et tête lumineuse.
	const BADGE_BEZEL := Color(0.235, 0.290, 0.375)
	const BADGE_BEZEL_INNER := Color(0.110, 0.140, 0.205)
	const BADGE_TRACK := Color(0.125, 0.155, 0.255)
	const BADGE_TICK := Color(0.42, 0.49, 0.62)
	const BADGE_GAP := Color(0.080, 0.100, 0.165)
	const BADGE_DISC := Color(0.195, 0.235, 0.335)
	const BADGE_DISC_LIGHT := Color(0.42, 0.49, 0.62)
	const BADGE_GOLD_DARK := Color(0.55, 0.39, 0.14)
	const BADGE_GOLD := Color(0.93, 0.75, 0.33)
	const BADGE_GOLD_LIGHT := Color(1.0, 0.89, 0.58)
	const BADGE_ARC_TEAL := Color(0.28, 0.88, 0.73)
	const BADGE_ARC_CYAN := Color(0.20, 0.84, 0.97)
	const BADGE_ARC_BLUE := Color(0.25, 0.54, 0.97)
	const BADGE_ARC_SKY := Color(0.28, 0.72, 0.97)
	const BADGE_ARC_AQUA := Color(0.38, 0.95, 0.90)
	const BADGE_GOLD_ARC_A := Color(1.0, 0.88, 0.55)
	const BADGE_GOLD_ARC_B := Color(0.88, 0.64, 0.23)
	var level: int = 1
	var progress: float = 0.0
	var maxed: bool = false
	var interactive: bool = true
	var rich: bool = false
	var show_number: bool = true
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

	func set_rich(enabled: bool) -> void:
		## Badge détaillé (page de niveau) ; le petit rond de la barre supérieure garde le style simple.
		if rich == enabled:
			return
		rich = enabled
		queue_redraw()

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

	func _draw() -> void:
		var c := size * 0.5
		var radius := minf(size.x, size.y) * 0.5
		if radius < 6.0:
			return
		if rich and radius >= 60.0:
			_draw_rich(c, radius)
			return
		# Badge doré de la barre supérieure : anneau or épais à contour bleu nuit, disque bleu nuit.
		var edge_w := maxf(1.6, radius * 0.05)
		draw_circle(c + Vector2(0.0, radius * 0.045), radius, Color(0.0, 0.0, 0.0, 0.26))
		draw_circle(c, radius, C_BADGE_EDGE)
		var ring_w := radius * 0.20
		var ring_r := radius - edge_w - ring_w * 0.5
		var gold := C_BADGE_GOLD
		if _down:
			gold = gold.darkened(0.10)
		elif _hover:
			gold = gold.lightened(0.10)
		if maxed:
			draw_arc(c, ring_r, 0.0, TAU, 72, gold, ring_w, true)
		else:
			draw_arc(c, ring_r, 0.0, TAU, 72, C_BADGE_GOLD_DARK, ring_w, true)
			if progress > 0.002:
				draw_arc(c, ring_r, -PI * 0.5, -PI * 0.5 + TAU * progress, 72, gold, ring_w, true)
		draw_arc(c, ring_r - ring_w * 0.5 - 1.0, 0.0, TAU, 72, C_BADGE_EDGE, maxf(1.2, radius * 0.04), true)
		var disc_col := C_BADGE_DISC
		if _down:
			disc_col = disc_col.darkened(0.20)
		elif _hover:
			disc_col = disc_col.lightened(0.12)
		draw_circle(c, ring_r - ring_w * 0.5 - edge_w * 0.8, disc_col)
		if show_number:
			var font := ThemeDB.fallback_font
			if font != null:
				var txt := str(level)
				var fs := clampi(int(round(radius * 1.05)), 12, 46)
				var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				var pos := Vector2(c.x - ts.x * 0.5, c.y + ts.y * 0.32)
				draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, gold)
		if has_focus():
			draw_arc(c, radius - edge_w * 0.5 - 1.4, 0.0, TAU, 64, COL_FOCUS, 1.8, true)

	func _xp_arc_color(t: float, p_maxed: bool) -> Color:
		## Couleur de l'arc à la fraction t (0 = départ en haut, 1 = fin) : turquoise → cyan →
		## bleu → bleu ciel → aquarelle près de la tête ; dégradé doré au niveau maximum.
		if p_maxed:
			return BADGE_GOLD_ARC_A.lerp(BADGE_GOLD_ARC_B, t)
		if t < 0.30:
			return BADGE_ARC_TEAL.lerp(BADGE_ARC_CYAN, t / 0.30)
		if t < 0.62:
			return BADGE_ARC_CYAN.lerp(BADGE_ARC_BLUE, (t - 0.30) / 0.32)
		if t < 0.86:
			return BADGE_ARC_BLUE.lerp(BADGE_ARC_SKY, (t - 0.62) / 0.24)
		return BADGE_ARC_SKY.lerp(BADGE_ARC_AQUA, (t - 0.86) / 0.14)

	func _xp_max_color(ang: float) -> Color:
		## Cycle complet doré au niveau max : or clair en haut, or profond en bas, sans raccord.
		return BADGE_GOLD_ARC_A.lerp(BADGE_GOLD_ARC_B, clampf((sin(ang) + 1.0) * 0.5, 0.0, 1.0))

	func _draw_fat_text(font: Font, pos: Vector2, txt: String, fs: int, col: Color, fat: float) -> void:
		## Texte épaissi (gras simulé) : la police par défaut n'a pas de variante grasse.
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		if fat <= 0.0:
			return
		var d := fat * 0.72
		for off in [Vector2(-fat, 0.0), Vector2(fat, 0.0), Vector2(0.0, -fat), Vector2(0.0, fat), Vector2(-d, -d), Vector2(d, -d), Vector2(-d, d), Vector2(d, d)]:
			draw_string(font, pos + off, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	func _draw_rich(c: Vector2, radius: float) -> void:
		## Badge de niveau de la page d'XP : lunette et piste à crans, liseré doré, disque
		## bleu nuit, arc dégradé et tête lumineuse à étoile, « LVL » doré au-dessus du numéro.
		var r := radius * 0.925
		var rt := r * 0.80
		var wt := r * 0.155
		# Lueur douce autour de la lunette, puis ombre portée du badge sur le panneau.
		draw_circle(c + Vector2(0.0, r * 0.02), r * 1.075, Color(0.30, 0.52, 0.92, 0.09))
		draw_circle(c + Vector2(0.0, r * 0.02), r * 1.04, Color(0.34, 0.58, 0.95, 0.14))
		draw_circle(c + Vector2(0.0, r * 0.015), r * 1.01, Color(0.02, 0.03, 0.07, 0.55))
		# Lunette extérieure bleu-gris : reflet clair en haut, ombre en bas, gorge sombre.
		draw_circle(c, r, BADGE_BEZEL)
		draw_arc(c, r * 0.988, -PI * 1.04, -PI * 0.06, 56, Color(0.56, 0.65, 0.77, 0.75), maxf(1.2, r * 0.018), true)
		draw_arc(c, r * 0.988, PI * 0.10, PI * 0.90, 48, Color(0.09, 0.12, 0.18, 0.55), maxf(1.2, r * 0.02), true)
		draw_arc(c, r * 0.945, 0.0, TAU, 96, BADGE_BEZEL_INNER, r * 0.028, true)
		# Piste de progression sombre et crans de graduation (recouverts par l'arc rempli).
		draw_circle(c, rt + wt * 0.5, BADGE_TRACK)
		var tick_w := maxf(1.1, r * 0.012)
		for i in 12:
			var ta := -PI * 0.5 + TAU * float(i) / 12.0
			var tdir := Vector2(cos(ta), sin(ta))
			draw_line(c + tdir * (rt - wt * 0.28), c + tdir * (rt + wt * 0.28), BADGE_TICK, tick_w, true)
		# Creux sombre, disque central bleu nuit et éclairage doux venu du haut.
		draw_circle(c, rt - wt * 0.5 - 0.4, BADGE_GAP)
		draw_circle(c, r * 0.625, BADGE_DISC)
		for i in 6:
			var k := 1.0 - float(i) * 0.15
			draw_circle(c + Vector2(0.0, -r * 0.05), r * 0.585 * k, Color(BADGE_DISC_LIGHT.r, BADGE_DISC_LIGHT.g, BADGE_DISC_LIGHT.b, 0.10))
		# Liseré doré : base cuivrée, reflet doré en haut, brillance claire au sommet.
		var gold_r := r * 0.662
		var gold_w := maxf(2.0, r * 0.030)
		draw_arc(c, gold_r, 0.0, TAU, 96, BADGE_GOLD, gold_w, true)
		draw_arc(c, gold_r + gold_w * 0.40, 0.0, TAU, 96, BADGE_GOLD_DARK, maxf(1.0, gold_w * 0.20), true)
		draw_arc(c, gold_r - gold_w * 0.40, 0.0, TAU, 96, BADGE_GOLD_DARK, maxf(1.0, gold_w * 0.18), true)
		draw_arc(c, gold_r - gold_w * 0.10, -PI * 1.02, -PI * 0.02, 48, BADGE_GOLD_LIGHT, gold_w * 0.52, true)
		draw_arc(c, gold_r - gold_w * 0.16, -PI * 0.78, -PI * 0.28, 24, Color(1.0, 0.95, 0.74, 0.9), gold_w * 0.24, true)
		# Arc de progression : segments antialiasés qui se chevauchent (dégradé continu).
		if maxed or progress > 0.002:
			var span := TAU * (1.0 if maxed else clampf(progress, 0.0, 1.0))
			var segs := maxi(6, int(ceil(span / (PI / 48.0))))
			var overlap := 0.022
			for i in segs:
				var t0 := float(i) / float(segs)
				var t1 := float(i + 1) / float(segs)
				var a0 := -PI * 0.5 + span * t0
				var a1 := -PI * 0.5 + span * t1
				var col := _xp_max_color((a0 + a1) * 0.5) if maxed else _xp_arc_color((t0 + t1) * 0.5, false)
				draw_arc(c, rt, a0, a1 + overlap, 4, col, wt, true)
			if not maxed:
				# Bouchons ronds aux deux extrémités de l'arc ouvert.
				var end_pos := c + Vector2(cos(-PI * 0.5 + span), sin(-PI * 0.5 + span)) * rt
				draw_circle(c + Vector2(0.0, -rt), wt * 0.5, _xp_arc_color(0.0, false))
				draw_circle(end_pos, wt * 0.5, _xp_arc_color(1.0, false))
				# Tête lumineuse : large halo, cœur clair et étoile scintillante à quatre branches.
				var g := wt * 0.5
				draw_circle(end_pos, g * 2.7, Color(0.38, 0.92, 0.90, 0.10))
				draw_circle(end_pos, g * 2.1, Color(0.46, 0.95, 0.93, 0.17))
				draw_circle(end_pos, g * 1.6, Color(0.58, 0.98, 0.96, 0.30))
				draw_circle(end_pos, g * 1.22, Color(0.74, 1.0, 0.98, 0.62))
				draw_circle(end_pos, g * 0.96, Color(0.90, 1.0, 1.0, 0.95))
				draw_circle(end_pos, g * 0.72, Color(1.0, 1.0, 1.0, 1.0))
				var sr := g * 0.80
				var star := PackedVector2Array()
				for i in 8:
					var sa := -PI * 0.5 + float(i) * PI * 0.25
					star.append(end_pos + Vector2(cos(sa), sin(sa)) * (sr if i % 2 == 0 else sr * 0.34))
				draw_colored_polygon(star, Color(1.0, 1.0, 1.0, 0.98))
		# Textes : « LVL » doré au-dessus du grand numéro de niveau doré.
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var lvl_txt := "LVL"
		var lvl_fs := clampi(int(round(r * 0.19)), 14, 64)
		var lvl_sp := maxf(1.0, r * 0.045)
		var lvl_w := 0.0
		for i in lvl_txt.length():
			lvl_w += font.get_string_size(lvl_txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, lvl_fs).x
			if i < lvl_txt.length() - 1:
				lvl_w += lvl_sp
		var lvl_h := font.get_string_size(lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lvl_fs).y
		var lvl_pos := Vector2(c.x - lvl_w * 0.5, c.y - r * 0.225 + lvl_h * 0.30)
		var lvl_x := lvl_pos.x
		for i in lvl_txt.length():
			var ch := lvl_txt[i]
			draw_string(font, Vector2(lvl_x, lvl_pos.y + r * 0.012), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, lvl_fs, Color(0.06, 0.08, 0.13, 0.75))
			_draw_fat_text(font, Vector2(lvl_x, lvl_pos.y), ch, lvl_fs, BADGE_GOLD, maxf(0.5, r * 0.006))
			lvl_x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, lvl_fs).x + lvl_sp
		var num_txt := str(level)
		var num_fs := clampi(int(round(r * 0.63)), 16, 150)
		var num_size := font.get_string_size(num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, num_fs)
		var num_pos := Vector2(c.x - num_size.x * 0.5, c.y + r * 0.095 + num_size.y * 0.32)
		var fat := maxf(0.8, r * 0.015)
		_draw_fat_text(font, num_pos + Vector2(0.0, r * 0.045), num_txt, num_fs, Color(0.05, 0.065, 0.11, 0.85), fat)
		_draw_fat_text(font, num_pos, num_txt, num_fs, BADGE_GOLD, fat)
		draw_string(font, num_pos - Vector2(0.0, r * 0.022), num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, num_fs, Color(BADGE_GOLD_LIGHT.r, BADGE_GOLD_LIGHT.g, BADGE_GOLD_LIGHT.b, 0.45))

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
var level_panel: Control
var clock_panel: PanelContainer
var money_label: Label
var income_label: Label
var rep_label: Label
var clients_label: Label
var level_label: Label
var clock_label: Label
var date_label: Label
var info_button: Button
var settings_button: Button
var settings_panel: PanelContainer
var settings_save_button: Button
var settings_reset_card: PanelContainer
var settings_reset_button: Button
var settings_confirm_panel: PanelContainer
var settings_confirm_slot: MarginContainer
var settings_confirm_ok: Button
var settings_reset_cancel_button: Button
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
var level_chip: Control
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
## Cible des lignes construites (lignes du menu ou personnel dans la fiche pièce).
var _row_target: VBoxContainer
var _staff_cards_active: bool = false
var _row_in_room: bool = false
var tutorial_layer: Control
var tutorial_hand: PointingHand
var tutorial_hint: PanelContainer
var tutorial_label: Label
var tutorial_target: Control
var toast_box: VBoxContainer
var bottom_nav: HBoxContainer
var nav_buttons: Dictionary = {}
var contracts_badge: PanelContainer
var contracts_badge_label: Label
var stats_panel: PanelContainer
var stats_grid: GridContainer
var stats_value_labels: Dictionary = {}
var stats_open: bool = false
var _nav_state_key: String = ""

var menu_open: bool = false
var settings_open: bool = false
var settings_armed: bool = false
var _bold_font_cache: FontVariation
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

func _refresh_bottom_nav() -> void:
	pass

func _close_stats_panel() -> void:
	pass

func _refresh_top_bar() -> void:
	pass

func _clear_armed() -> void:
	pass

func _build_rows_into(_target: VBoxContainer, _rows: Array, _staff_cards: bool, _in_room: bool) -> void:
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

func _bold_font() -> Font:
	## Police par défaut épaissie : la police embarquée n'a pas de variante grasse.
	if _bold_font_cache == null:
		_bold_font_cache = FontVariation.new()
		_bold_font_cache.base_font = ThemeDB.fallback_font
		_bold_font_cache.variation_embolden = 0.65
	return _bold_font_cache

func _mk_bold_label(text: String, size: int, color: Color, wrap: bool = false) -> Label:
	var l := _mk_label(text, size, color, wrap)
	l.add_theme_font_override("font", _bold_font())
	return l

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
