class_name GameContent
extends RefCounted
## Données centralisées du tycoon Godot 4.8 : progression, économie, clients,
## employés, équipements, pièces et missions (contrats).

const FREE_AGENT := "free_agent"

## Pictogramme de pièce (HudGlyph / marquages au sol) par identifiant stable.
const ROOM_ICON_KEYS := {
	"main_workshop": "room_workshop",
	"reception": "room_reception",
	"office": "room_office",
	"break_room": "room_break",
	"laboratory": "room_lab",
	"premium_lab": "room_premium_lab",
	"showroom": "room_showroom",
	"storage": "room_storage",
	"delivery_zone": "room_delivery",
	"parking_part_1": "room_parking",
	"parking_part_2": "room_parking",
}

static func room_icon_key(room_id: String) -> String:
	## Clé de pictogramme (HudGlyph et icône de sol originale) d'une pièce.
	return str(ROOM_ICON_KEYS.get(room_id, "room_default"))

const WEATHER_CLEAR := "clear"
const WEATHER_RAIN := "rain"
const WEATHER_FOG := "fog"
const WEATHER_STORM := "storm"

# Le quai est autonome. Seul le tarif change, la cadence reste prévisible.
const DELIVERY_TIERS := [
	{"cost": 0.0, "payout": 30.0},
	{"cost": 2000.0, "payout": 60.0},
	{"cost": 5500.0, "payout": 100.0},
	{"cost": 11000.0, "payout": 160.0},
]
const PARKING_PATIENCE := 5.0
const LOUNGE_BOUNDS := Rect2(2.15, -9.60, 6.10, 3.60)
const LOUNGE_FLOOR := 0.095
const LOBBY_POINT := Vector3(0.0, 0.0, -5.1)
const DOOR_WALL_Z := -4.0
const DOOR_CORRIDOR_HALF_WIDTH := 0.8
const DOOR_OUTSIDE := Vector3(0.0, 0.0, -4.68)
const DOOR_INSIDE := Vector3(0.0, 0.0, -3.78)
const SPAWN_OUTSIDE := Vector3(0.0, 0.0, -9.5)
const EXIT_OUTSIDE := Vector3(-4.2, 0.0, -7.2)
const WORKER_IDLE_POINT := Vector3(-1.6, 0.0, 1.6)

static func build_content() -> Dictionary:
	return {
		"shop_levels": _shop_levels(),
		"rooms": _rooms(),
		"room_items": _room_items(),
		"room_bonuses": _room_bonuses(),
		"bench_tiers": _bench_tiers(),
		"bench_slots": _bench_slots(),
		"new_bench_cost": 800.0,
		"tech_roles": _tech_roles(),
		"cashier_roles": _cashier_roles(),
		"cash_desk_levels": _cash_desk_levels(),
		"trainings": _trainings(),
		"tools": _tools(),
		"segments": _segments(),
		"contracts": _contracts(),
		"devices": _devices(),
		"weathers": weather_defs(),
		"base_categories": ["Smartphone"],
		"category_colors": {
			"Smartphone": Color(0.30, 0.78, 0.92),
			"Tablette": Color(0.72, 0.48, 0.86),
			"PC": Color(0.56, 0.42, 0.88),
			"Laptop": Color(0.25, 0.52, 0.92),
			"Console": Color(0.22, 0.80, 0.50),
			"TV": Color(0.92, 0.36, 0.34),
			"Drone": Color(0.30, 0.74, 0.74),
			"Smartwatch": Color(0.92, 0.62, 0.28),
		},
	}

# ───────────────────────────── Météo (4 états exclusifs) ─────────────────────────────

static func weather_defs() -> Array:
	return [
		{"id": WEATHER_CLEAR, "label": "Temps clair", "description": "Ciel dégagé", "button": "CLAIR"},
		{"id": WEATHER_RAIN, "label": "Pluie", "description": "Averse sur l'extérieur", "button": "PLUIE"},
		{"id": WEATHER_FOG, "label": "Brouillard", "description": "Brume basse hors des pièces", "button": "BROUILLARD"},
		{"id": WEATHER_STORM, "label": "Orage", "description": "Pluie et éclairs", "button": "ORAGE"},
	]

static func weather_ids() -> Array:
	return [WEATHER_CLEAR, WEATHER_RAIN, WEATHER_FOG, WEATHER_STORM]

static func weather_from_legacy_mask(mask: int) -> String:
	## Anciennes sauvegardes : masque cumulable pluie (1), brouillard (2), orage (4).
	if (mask & 4) != 0:
		return WEATHER_STORM
	if (mask & 1) != 0:
		return WEATHER_RAIN
	if (mask & 2) != 0:
		return WEATHER_FOG
	return WEATHER_CLEAR

# ───────────────────────────── Niveaux de boutique (5 paliers) ─────────────────────────────
# Chaque palier apporte une évolution visible : établis, techniciens, places, caisse.

static func _shop_levels() -> Array:
	return [
		{"id": "shop_garage", "name": "Garage", "cost": 0.0, "rep": 0.0, "max_benches": 1, "max_cashiers": 1, "seats": 3},
		{"id": "shop_small_workshop", "name": "Petit Atelier", "cost": 800.0, "rep": 20.0, "max_benches": 3, "max_cashiers": 1, "seats": 4},
		{"id": "shop_modern_workshop", "name": "Atelier Moderne", "cost": 3500.0, "rep": 120.0, "max_benches": 5, "max_cashiers": 2, "seats": 6},
		{"id": "shop_repair_center", "name": "Centre de Réparation", "cost": 12000.0, "rep": 500.0, "max_benches": 8, "max_cashiers": 3, "seats": 9},
		{"id": "shop_headquarters", "name": "Siège Social", "cost": 45000.0, "rep": 1200.0, "max_benches": 12, "max_cashiers": 4, "seats": 12},
	]

# ───────────────────────────── Établis (3 paliers) ─────────────────────────────

static func _bench_tiers() -> Array:
	return [
		{"id": "tier_basic", "name": "Établi Basique", "cost": 0.0, "speed": 1.00, "quality": 1.00, "color": Color(0.55, 0.50, 0.42)},
		{"id": "tier_pro", "name": "Établi Pro", "cost": 1800.0, "speed": 1.15, "quality": 1.08, "color": Color(0.25, 0.55, 0.85)},
		{"id": "tier_expert", "name": "Établi Expert", "cost": 6500.0, "speed": 1.35, "quality": 1.18, "color": Color(0.90, 0.60, 0.20)},
	]

static func bench_tier_index(tier_id: String) -> int:
	## Index d'un palier dans `bench_tiers` ; renvoie la taille de la liste si l'identifiant
	## est absent, pour qu'un seuil d'équipement visuel reste inatteignable.
	var tiers := _bench_tiers()
	for i in range(tiers.size()):
		if str((tiers[i] as Dictionary).get("id", "")) == tier_id:
			return i
	return tiers.size()

static func _bench_slots() -> Array:
	## Établis 1 à 3 : `local` dans l'Atelier, `hybrid_local` dans l'Accueil tant que
	## l'Atelier n'est pas construit (les positions monde passent par TycoonGame.slot_world_pos).
	## Établis 4 à 12 : `pos` est déjà en coordonnées monde.
	return [
		{"id": "bench_1", "label": "Établi 1", "pos": Vector2(2.35, 2.4), "local": Vector2(2.35, 2.4), "hybrid_local": Vector2(-4.5, -1.15), "gating_room": "main_workshop"},
		{"id": "bench_2", "label": "Établi 2", "pos": Vector2(4.5, 2.4), "local": Vector2(4.5, 2.4), "hybrid_local": Vector2(4.35, -1.2), "gating_room": "main_workshop"},
		{"id": "bench_3", "label": "Établi 3", "pos": Vector2(-4.2, 2.4), "local": Vector2(-4.2, 2.4), "hybrid_local": Vector2(4.55, 2.45), "gating_room": "main_workshop"},
		{"id": "bench_4", "label": "Établi 4", "pos": Vector2(1.85, 10.65), "gating_room": "storage"},
		{"id": "bench_5", "label": "Établi 5", "pos": Vector2(3.85, 10.65), "gating_room": "storage"},
		{"id": "bench_6", "label": "Établi 6", "pos": Vector2(5.85, 10.65), "gating_room": "storage"},
		{"id": "bench_7", "label": "Établi 7", "pos": Vector2(16.35, 10.6), "gating_room": "laboratory"},
		{"id": "bench_8", "label": "Établi 8", "pos": Vector2(18.85, 10.6), "gating_room": "laboratory"},
		{"id": "bench_9", "label": "Établi 9", "pos": Vector2(9.15, 10.6), "gating_room": "laboratory"},
		{"id": "bench_10", "label": "Établi 10", "pos": Vector2(11.65, 10.6), "gating_room": "laboratory"},
		{"id": "bench_11", "label": "Établi 11", "pos": Vector2(16.35, 17.92), "gating_room": "premium_lab"},
		{"id": "bench_12", "label": "Établi 12", "pos": Vector2(18.65, 17.92), "gating_room": "premium_lab"},
	]

# ───────────────────────────── Employés : grades fixes ─────────────────────────────
# Un grade = une vitesse, une qualité et un salaire. Pas de niveau individuel à monter.

static func _tech_roles() -> Array:
	return [
		{"id": "tech_apprentice", "name": "Apprenti", "wage": 18.0, "speed": 0.80, "quality": 0.85, "promote_from": "", "promo_cost": 0.0},
		{"id": "tech_technician", "name": "Technicien", "wage": 30.0, "speed": 1.00, "quality": 1.00, "promote_from": "tech_apprentice", "promo_cost": 700.0},
		{"id": "tech_expert", "name": "Expert", "wage": 48.0, "speed": 1.25, "quality": 1.15, "promote_from": "tech_technician", "promo_cost": 2500.0},
	]

static func _cashier_roles() -> Array:
	return [
		{"id": "cashier_host", "name": "Hôte d'accueil", "wage": 18.0, "intake_speed": 1.00, "phone_bonus": 0.0, "promote_from": "", "promo_cost": 0.0},
		{"id": "cashier_receptionist", "name": "Réceptionniste", "wage": 32.0, "intake_speed": 1.25, "phone_bonus": 0.15, "promote_from": "cashier_host", "promo_cost": 800.0},
	]

static func _cash_desk_levels() -> Array:
	return [
		{"id": "desk_basic", "name": "Comptoir", "cost": 0.0, "rep": 0.0, "max_cashiers": 1, "intake_speed": 1.00, "phone_bonus": 0.0},
		{"id": "desk_pro", "name": "Caisse Pro", "cost": 1200.0, "rep": 150.0, "max_cashiers": 4, "intake_speed": 1.25, "phone_bonus": 0.15},
	]

# ───────────────────────────── Formations et outils ─────────────────────────────
# Deux catalogues courts : formations et outils améliorent vitesse et qualité ;
# certaines formations débloquent Tablette, Console ou PC, les outils TV, Drone et Smartwatch.

static func _trainings() -> Array:
	return [
		{"id": "training_android", "name": "Formation Smartphones", "cost": 400.0, "speed": 0.10, "quality": 0.10, "req": []},
		{"id": "training_tablette", "name": "Formation Tablettes", "cost": 1200.0, "speed": 0.12, "quality": 0.12, "unlock_categories": ["Tablette"], "req": ["training_android"]},
		{"id": "training_console", "name": "Formation Consoles", "cost": 1600.0, "speed": 0.12, "quality": 0.15, "unlock_categories": ["Console"], "req": ["training_android"]},
		{"id": "training_pc", "name": "Formation PC & portables", "cost": 2200.0, "speed": 0.12, "quality": 0.15, "unlock_categories": ["PC", "Laptop"], "req": ["training_android"]},
	]

static func _tools() -> Array:
	return [
		{"id": "tool_screwdriver", "name": "Tournevis de précision", "cost": 50.0, "speed": 0.05, "quality": 0.02, "req": []},
		{"id": "tool_multimeter", "name": "Multimètre", "cost": 150.0, "speed": 0.08, "quality": 0.05, "req": ["tool_screwdriver"]},
		{"id": "tool_soldering", "name": "Station de soudure", "cost": 400.0, "speed": 0.10, "quality": 0.10, "req": ["tool_multimeter"]},
		{"id": "tool_microscope", "name": "Microscope numérique", "cost": 800.0, "speed": 0.10, "quality": 0.12, "req": ["tool_soldering"]},
		{"id": "tool_screen_lab", "name": "Banc écran & TV", "cost": 1600.0, "speed": 0.12, "quality": 0.10, "unlock_categories": ["TV"], "req": ["tool_soldering"]},
		{"id": "tool_micro_lab", "name": "Atelier micro (montres, drones)", "cost": 2400.0, "speed": 0.12, "quality": 0.12, "unlock_categories": ["Smartwatch", "Drone"], "req": ["tool_microscope"]},
	]

# ───────────────────────────── Appareils ─────────────────────────────

static func _devices() -> Array:
	return [
		{"id": "PhoneScreen", "name": "Écran AMOLED", "category": "Smartphone", "difficulty": 3, "repair_time": 12.0, "price": 120.0, "xp": 25, "rep": 2.5},
		{"id": "PhoneBattery", "name": "Batterie lithium", "category": "Smartphone", "difficulty": 2, "repair_time": 8.0, "price": 65.0, "xp": 15, "rep": 1.5},
		{"id": "LaptopMotherboard", "name": "Carte mère de portable", "category": "Laptop", "difficulty": 5, "repair_time": 20.0, "price": 200.0, "xp": 40, "rep": 4.0},
		{"id": "ConsoleDisk", "name": "Lecteur de console", "category": "Console", "difficulty": 4, "repair_time": 15.0, "price": 90.0, "xp": 20, "rep": 2.0},
		{"id": "PCDiagnostics", "name": "Diagnostic PC complet", "category": "PC", "difficulty": 3, "repair_time": 10.0, "price": 80.0, "xp": 18, "rep": 1.8},
		{"id": "TabletScreen", "name": "Écran tactile de tablette", "category": "Tablette", "difficulty": 3, "repair_time": 14.0, "price": 110.0, "xp": 22, "rep": 2.0},
		{"id": "TVPower", "name": "Alimentation TV", "category": "TV", "difficulty": 6, "repair_time": 25.0, "price": 150.0, "xp": 35, "rep": 3.5},
		{"id": "DroneMotor", "name": "Moteur de drone", "category": "Drone", "difficulty": 5, "repair_time": 18.0, "price": 130.0, "xp": 28, "rep": 2.8},
		{"id": "WatchBattery", "name": "Batterie de montre", "category": "Smartwatch", "difficulty": 2, "repair_time": 6.0, "price": 50.0, "xp": 12, "rep": 1.2},
	]

# ───────────────────────────── 3 profils clients ─────────────────────────────
# Particuliers : repère neutre. Gamers : paient plus, patients moins.
# Entreprises : patientes, paient et récompensent mieux la réputation.

static func _segments() -> Array:
	return [
		{"id": "segment_individuals", "name": "Particuliers", "rep": 0.0, "budget": 1.0, "patience": 1.0, "rep_mult": 1.0, "preferred": []},
		{"id": "segment_gamers", "name": "Gamers", "rep": 100.0, "budget": 1.25, "patience": 0.65, "rep_mult": 1.05, "preferred": ["Console", "PC", "Laptop"]},
		{"id": "segment_business", "name": "Entreprises", "rep": 400.0, "budget": 1.6, "patience": 1.5, "rep_mult": 1.25, "preferred": ["PC", "Laptop", "Tablette"]},
	]

# ───────────────────────────── Missions : 5 contrats uniques ─────────────────────────────

static func _contracts() -> Array:
	return [
		{"id": "contract_start", "title": "Premiers pas", "description": "Réparer 10 appareils, toutes catégories.", "required": 10, "category": "", "any": true, "money": 600.0, "rep": 60.0, "xp": 80, "time": 600.0, "rep_req": 0.0, "req": []},
		{"id": "contract_tablets", "title": "École connectée", "description": "Réparer 10 tablettes.", "required": 10, "category": "Tablette", "any": false, "money": 1800.0, "rep": 120.0, "xp": 120, "time": 900.0, "rep_req": 50.0, "req": ["training_tablette"]},
		{"id": "contract_gamers", "title": "Tournoi de consoles", "description": "Réparer 8 consoles.", "required": 8, "category": "Console", "any": false, "money": 2600.0, "rep": 180.0, "xp": 180, "time": 900.0, "rep_req": 120.0, "req": ["training_console"]},
		{"id": "contract_business", "title": "Parc informatique", "description": "Réparer 12 PC.", "required": 12, "category": "PC", "any": false, "money": 5000.0, "rep": 250.0, "xp": 250, "time": 1200.0, "rep_req": 350.0, "req": ["training_pc"]},
		{"id": "contract_prestige", "title": "Contrat prestige", "description": "Réparer 30 appareils, toutes catégories.", "required": 30, "category": "", "any": true, "money": 15000.0, "rep": 800.0, "xp": 500, "time": 1800.0, "rep_req": 900.0, "req": ["tool_micro_lab"]},
	]

# ───────────────────────────── Pièces (mêmes identifiants que la carte) ─────────────────────────────

static func _room_look(floor_alt: Color, wall: Color, trim: Color, light: Color, light_energy: float = 0.62) -> Dictionary:
	## Identité architecturale d'une pièce : seconde teinte de sol,
	## teintes murales/trim et lumière d'appoint (lues par world_rooms.gd et les modules de salle).
	return {"floor_alt": floor_alt, "wall": wall, "trim": trim, "light": light, "light_energy": light_energy}

static func _rooms() -> Array:
	return [
		{"id": "main_workshop", "name": "Atelier principal", "description": "Les établis 1 à 3 et leurs techniciens quittent l’Accueil pour cet atelier.", "theme": "Réparation", "pos": Vector2(14, 0), "shop_level": 1, "cost": 1200.0, "rep": 20.0, "required_room": "reception", "required_level": 0, "player_level": 1, "exterior": false, "slots": ["bench_1", "bench_2", "bench_3"], "floor": Color(0.23, 0.27, 0.33), "accent": Color(0.20, 0.62, 0.82), "look": _room_look(Color(0.29, 0.34, 0.41), Color(0.40, 0.46, 0.53), Color(0.28, 0.62, 0.78), Color(1.0, 0.90, 0.76), 0.62)},
		{"id": "reception", "name": "Accueil", "description": "Pièce de départ hybride : les clients y sont accueillis et les réparations y restent jusqu'à la construction de l'Atelier.", "theme": "Client", "pos": Vector2(0, 0), "shop_level": 0, "cost": 0.0, "rep": 0.0, "required_room": "", "required_level": 0, "player_level": 0, "exterior": false, "slots": [], "floor": Color(0.20, 0.28, 0.32), "accent": Color(0.25, 0.75, 0.85), "look": _room_look(Color(0.27, 0.37, 0.41), Color(0.66, 0.73, 0.76), Color(0.30, 0.68, 0.76), Color(1.0, 0.92, 0.80), 0.68)},
		{"id": "storage", "name": "Réserve", "description": "Débloque les établis 4 à 6.", "theme": "Stockage", "pos": Vector2(0, 8), "shop_level": 2, "cost": 2500.0, "rep": 100.0, "required_room": "", "required_level": 0, "player_level": 2, "exterior": false, "slots": ["bench_4", "bench_5", "bench_6"], "floor": Color(0.28, 0.26, 0.22), "accent": Color(0.85, 0.58, 0.25), "look": _room_look(Color(0.34, 0.31, 0.26), Color(0.63, 0.58, 0.50), Color(0.84, 0.62, 0.32), Color(1.0, 0.86, 0.66), 0.60)},
		{"id": "laboratory", "name": "Laboratoire", "description": "Débloque les établis 7 à 10.", "theme": "Technologie avancée", "pos": Vector2(14, 8), "shop_level": 3, "cost": 7000.0, "rep": 500.0, "required_room": "storage", "required_level": 2, "player_level": 4, "exterior": false, "slots": ["bench_7", "bench_8", "bench_9", "bench_10"], "floor": Color(0.16, 0.24, 0.33), "accent": Color(0.30, 0.80, 1.00), "look": _room_look(Color(0.23, 0.33, 0.43), Color(0.52, 0.62, 0.70), Color(0.36, 0.76, 0.90), Color(0.84, 0.94, 1.0), 0.64)},
		{"id": "office", "name": "Bureau", "description": "Améliore les revenus des contrats et débloque des équipements de gestion.", "theme": "Administration", "pos": Vector2(0, 24), "shop_level": 3, "cost": 9000.0, "rep": 800.0, "required_room": "showroom", "required_level": 0, "player_level": 3, "exterior": false, "slots": [], "floor": Color(0.26, 0.22, 0.18), "accent": Color(0.80, 0.60, 0.35), "look": _room_look(Color(0.33, 0.28, 0.22), Color(0.69, 0.61, 0.51), Color(0.84, 0.66, 0.38), Color(1.0, 0.88, 0.70), 0.62)},
		{"id": "premium_lab", "name": "Salle premium", "description": "Débloque les établis 11 et 12.", "theme": "Réparation haut de gamme", "pos": Vector2(14, 16), "shop_level": 4, "cost": 16000.0, "rep": 1200.0, "required_room": "laboratory", "required_level": 2, "player_level": 5, "exterior": false, "slots": ["bench_11", "bench_12"], "floor": Color(0.24, 0.18, 0.30), "accent": Color(0.90, 0.55, 0.95), "look": _room_look(Color(0.32, 0.25, 0.40), Color(0.46, 0.40, 0.56), Color(0.80, 0.68, 0.90), Color(0.93, 0.86, 1.0), 0.68)},
		{"id": "showroom", "name": "Salle d'exposition", "description": "Les visiteurs découvrent vos appareils sur le chemin du Bureau.", "theme": "Prestige", "pos": Vector2(0, 16), "shop_level": 3, "cost": 5000.0, "rep": 300.0, "required_room": "storage", "required_level": 0, "player_level": 3, "exterior": false, "slots": [], "floor": Color(0.28, 0.24, 0.16), "accent": Color(0.95, 0.75, 0.30), "look": _room_look(Color(0.37, 0.32, 0.22), Color(0.76, 0.71, 0.60), Color(0.93, 0.77, 0.40), Color(1.0, 0.91, 0.74), 0.72)},
		{"id": "break_room", "name": "Salle de pause", "description": "Un espace détente qui améliore la patience et la satisfaction.", "theme": "Pause", "pos": Vector2(14, 24), "shop_level": 4, "cost": 12000.0, "rep": 1600.0, "required_room": "premium_lab", "required_level": 2, "player_level": 7, "exterior": false, "slots": [], "floor": Color(0.30, 0.25, 0.20), "accent": Color(0.85, 0.58, 0.28), "look": _room_look(Color(0.38, 0.32, 0.25), Color(0.74, 0.66, 0.54), Color(0.86, 0.62, 0.34), Color(1.0, 0.86, 0.66), 0.66)},
		{"id": "parking_part_1", "name": "Parking — partie 1", "description": "Le stationnement facilite les arrivées et augmente la patience des clients.", "theme": "Parking", "pos": Vector2(-28, 0), "shop_level": 1, "cost": 1500.0, "rep": 30.0, "required_room": "", "required_level": 0, "player_level": 1, "exterior": true, "slots": [], "floor": Color(0.20, 0.22, 0.25), "accent": Color(0.25, 0.70, 0.90), "look": _room_look(Color(0.27, 0.30, 0.35), Color(0.36, 0.40, 0.45), Color(0.92, 0.86, 0.70), Color(1.0, 0.92, 0.80), 0.50)},
		{"id": "parking_part_2", "name": "Parking — partie 2", "description": "Les places supplémentaires augmentent encore la patience des clients.", "theme": "Parking", "pos": Vector2(-14, 8), "shop_level": 2, "cost": 2500.0, "rep": 120.0, "required_room": "parking_part_1", "required_level": 0, "player_level": 2, "exterior": true, "slots": [], "floor": Color(0.20, 0.22, 0.25), "accent": Color(0.25, 0.70, 0.90), "look": _room_look(Color(0.28, 0.31, 0.31), Color(0.38, 0.43, 0.41), Color(0.56, 0.82, 0.74), Color(0.94, 0.97, 0.92), 0.50)},
		{"id": "delivery_zone", "name": "Zone de livraison", "description": "Les camions rapportent automatiquement de l’argent à chaque déchargement.", "theme": "Livraison", "pos": Vector2(-14, 0), "shop_level": 2, "cost": 3000.0, "rep": 150.0, "required_room": "", "required_level": 0, "player_level": 2, "exterior": true, "slots": [], "floor": Color(0.24, 0.24, 0.25), "accent": Color(0.95, 0.62, 0.18), "look": _room_look(Color(0.42, 0.44, 0.45), Color(0.54, 0.56, 0.58), Color(0.96, 0.68, 0.24), Color(1.0, 0.92, 0.80), 0.52)},
	]

## Libellés courts des tuiles mobiles. Les noms complets restent dans les fiches.
const ROOM_TILE_NAMES := {
	"workbench": "Établi", "chair": "Chaise", "tool_cabinet": "Armoire", "computer": "PC",
	"machine": "Diagnostic", "shelf": "Étagère", "plant": "Plante",
	"storage_shelves": "Étagères", "storage_boxes": "Cartons", "storage_worktable": "Table", "storage_inventory": "Armoire",
	"reception_counter": "Comptoir", "reception_seats": "Sièges", "reception_register": "Terminal", "reception_decor": "Plante",
	"lab_diagnostic": "Diagnostic", "lab_oscilloscope": "Oscilloscope", "lab_cleanroom": "Zone propre",
	"office_desk": "Bureau", "office_computer": "PC", "office_decor": "Décoration",
	"premium_bench": "Établi", "premium_microscope": "Microscope", "premium_decor": "Finition",
	"break_sofa": "Canapé", "break_table": "Table", "break_coffee": "Café", "break_plant": "Plante",
	"showcase_pedestal": "Présentoir", "showcase_lighting": "Éclairage", "showcase_plants": "Plantes",
}

static func _room_item(id: String, name: String, desc: String, cost: float, effect: String, type: String, x: float, z: float, scale: Vector3, color: Color) -> Dictionary:
	return {"id": id, "name": name, "desc": desc, "cost": cost, "effect": effect, "type": type, "local": Vector2(x, z), "scale": scale, "color": color}

static func _room_items() -> Dictionary:
	## Positions locales pensées avec les modules de salle : mobilier contre les murs
	## ou dans les coins, axes de passage et milieux de murs (ouvertures) dégagés.
	return {
		"main_workshop": [
			_room_item("workbench", "Établi de réparation", "Le premier poste de travail de l'atelier.", 0.0, "+1 poste de réparation", "bench", 2.35, 2.4, Vector3(1, 1, 1), Color(0.35, 0.42, 0.50)),
			_room_item("chair", "Chaise technicien", "Un siège confortable pour travailler efficacement.", 250.0, "+2 % vitesse de réparation", "chair", -2.2, 2.6, Vector3(1, 1, 1), Color(0.30, 0.34, 0.40)),
			_room_item("tool_cabinet", "Armoire à outils", "Les outils restent rangés et accessibles.", 600.0, "+5 % qualité", "cabinet", -4.25, -3.1, Vector3(1, 1, 1), Color(0.25, 0.35, 0.45)),
			_room_item("computer", "Ordinateur de diagnostic", "Aide à identifier les pannes plus rapidement.", 900.0, "+5 % vitesse de réparation", "monitor", 2.35, -2.9, Vector3(1, 1, 1), Color(0.12, 0.50, 0.82)),
			_room_item("machine", "Machine de diagnostic", "Un équipement avancé pour les réparations complexes.", 2500.0, "+15 % vitesse de réparation", "machine", 4.35, -2.9, Vector3(1, 1, 1), Color(0.18, 0.58, 0.82)),
			_room_item("shelf", "Étagère", "Stocke les composants du quotidien.", 450.0, "+2 % qualité, +3 s patience", "shelf", -2.1, -3.15, Vector3(1, 1, 1), Color(0.72, 0.48, 0.22)),
			_room_item("plant", "Décoration végétale", "Un atelier plus agréable pour tous.", 300.0, "+10 réputation", "plant", 5.85, -1.95, Vector3(1, 1, 1), Color(0.20, 0.65, 0.30)),
		],
		"storage": [
			_room_item("storage_shelves", "Étagères de stockage", "Range les pièces détachées.", 450.0, "+4 s de patience des clients", "shelf", -3.05, 3.32, Vector3(1.2, 1.2, 1.2), Color(0.80, 0.52, 0.20)),
			_room_item("storage_boxes", "Cartons de composants", "Un premier stock de pièces détachées.", 300.0, "+3 s de patience des clients", "box", -4.95, -2.5, Vector3(1, 1, 1), Color(0.64, 0.42, 0.20)),
			_room_item("storage_worktable", "Table de préparation", "Prépare les commandes plus efficacement.", 900.0, "+5 % vitesse de réparation", "table", 3.35, -2.9, Vector3(1, 1, 1), Color(0.35, 0.40, 0.48)),
			_room_item("storage_inventory", "Armoire d'inventaire", "Centralise le suivi des composants.", 1600.0, "+8 % vitesse de réparation", "cabinet", -2.05, -2.95, Vector3(1, 1, 1), Color(0.25, 0.35, 0.45)),
		],
		"reception": [
			_room_item("reception_counter", "Comptoir d'accueil", "Le point central de la prise en charge client.", 1000.0, "+3 places d'attente", "counter", 2.85, 1.52, Vector3(1.4, 1, 1), Color(0.18, 0.42, 0.58)),
			_room_item("reception_seats", "Zone d'attente", "Des sièges confortables pour les clients.", 650.0, "+2 places d'attente", "chair", -5.65, 1.9, Vector3(1, 1, 1), Color(0.30, 0.35, 0.42)),
			_room_item("reception_register", "Terminal de paiement", "Accélère les encaissements.", 1200.0, "+10 % vitesse de réception", "monitor", 2.35, -1.55, Vector3(1, 1, 1), Color(0.15, 0.70, 0.65)),
			_room_item("reception_decor", "Décoration d'accueil", "Une ambiance plus chaleureuse.", 500.0, "+20 réputation, +2 % satisfaction", "plant", 6.20, -1.85, Vector3(1, 1, 1), Color(0.20, 0.65, 0.30)),
		],
		"laboratory": [
			_room_item("lab_diagnostic", "Poste de diagnostic", "Analyse les appareils complexes.", 2200.0, "+15 % qualité de réparation", "machine", -5.55, -1.55, Vector3(1.2, 1.2, 1.2), Color(0.18, 0.58, 0.82)),
			_room_item("lab_oscilloscope", "Oscilloscope", "Permet de détecter les signaux défaillants.", 1800.0, "+10 % vitesse de réparation", "monitor", -5.55, -2.96, Vector3(1, 1, 1), Color(0.20, 0.75, 0.95)),
			_room_item("lab_cleanroom", "Zone propre", "Un espace protégé pour les réparations sensibles.", 3500.0, "+22 % qualité de réparation", "table", 2.85, -2.45, Vector3(1, 1, 1), Color(0.60, 0.72, 0.82)),
		],
		"office": [
			_room_item("office_desk", "Bureau administratif", "Un espace dédié à la gestion des contrats.", 1200.0, "+5 % revenus des contrats", "table", -3.05, 2.45, Vector3(1.2, 1.2, 1.2), Color(0.50, 0.30, 0.18)),
			_room_item("office_computer", "Ordinateur de gestion", "Centralise les rapports et les objectifs.", 1800.0, "+5 % XP", "monitor", 3.9, -2.85, Vector3(1, 1, 1), Color(0.15, 0.55, 0.82)),
			_room_item("office_decor", "Décoration administrative", "Donne du prestige au bureau.", 800.0, "+30 réputation", "plant", 6.15, -3.15, Vector3(1, 1, 1), Color(0.20, 0.65, 0.30)),
		],
		"premium_lab": [
			_room_item("premium_bench", "Établi premium", "Une station haut de gamme pour les appareils délicats.", 5000.0, "+20 % qualité de réparation", "bench", -4.65, 1.50, Vector3(1, 1, 1), Color(0.72, 0.42, 0.85)),
			_room_item("premium_microscope", "Microscope professionnel", "Travaille sur les composants les plus fins.", 4200.0, "+15 % qualité, +5 % vitesse", "monitor", -4.65, 2.72, Vector3(1, 1, 1), Color(0.72, 0.52, 0.95)),
			_room_item("premium_decor", "Finition premium", "Une présentation soignée.", 2500.0, "+50 réputation", "plant", -6.25, -2.95, Vector3(1, 1, 1), Color(0.70, 0.32, 0.85)),
		],
		"break_room": [
			_room_item("break_sofa", "Canapé de repos", "Un canapé pour que les techniciens se détendent.", 900.0, "+5 % satisfaction, +5 s patience", "table", -4.15, -2.75, Vector3(1.8, 0.6, 1.0), Color(0.50, 0.32, 0.20)),
			_room_item("break_table", "Table de pause", "Un coin repas pour les pauses.", 600.0, "+5 % satisfaction", "table", -3.9, 1.95, Vector3(1.2, 1, 1.2), Color(0.45, 0.38, 0.28)),
			_room_item("break_coffee", "Machine à café", "Un bon café remonte le moral des équipes.", 800.0, "+5 % vitesse de réparation, +10 s patience", "cabinet", -2.35, 3.15, Vector3(1, 1, 1), Color(0.35, 0.24, 0.18)),
			_room_item("break_plant", "Plante détente", "Un peu de verdure pour décompresser.", 400.0, "+30 réputation", "plant", 5.9, -2.95, Vector3(1, 1, 1), Color(0.25, 0.65, 0.35)),
		],
		"showroom": [
			_room_item("showcase_pedestal", "Présentoir principal", "Expose les meilleures réparations du magasin.", 3000.0, "+120 réputation", "table", 3.45, 2.4, Vector3(1.3, 1.3, 1.3), Color(0.75, 0.55, 0.18)),
			_room_item("showcase_lighting", "Éclairage d'exposition", "Met en valeur les appareils réparés.", 2200.0, "+5 % satisfaction", "light", 2.0, 2.55, Vector3(1, 1, 1), Color(1.0, 0.78, 0.35)),
			_room_item("showcase_plants", "Décoration prestige", "Une finition élégante pour la vitrine.", 1800.0, "+80 réputation", "plant", 4.65, -1.65, Vector3(1, 1, 1), Color(0.25, 0.70, 0.38)),
		],
		"parking_part_1": [],
		"parking_part_2": [],
		"delivery_zone": [],
	}

static func _room_bonuses() -> Dictionary:
	return {
		"chair": {"speed": 0.02},
		"tool_cabinet": {"quality": 0.05},
		"computer": {"speed": 0.05},
		"machine": {"speed": 0.15},
		"shelf": {"quality": 0.02, "patience": 3.0},
		"plant": {"instant_rep": 10.0},
		"storage_shelves": {"patience": 4.0},
		"storage_boxes": {"patience": 3.0},
		"storage_worktable": {"speed": 0.05},
		"storage_inventory": {"speed": 0.08},
		"reception_counter": {"seats": 3},
		"reception_seats": {"seats": 2},
		"reception_register": {"reception_speed": 0.10},
		"reception_decor": {"instant_rep": 20.0, "satisfaction": 0.02},
		"lab_diagnostic": {"quality": 0.15},
		"lab_oscilloscope": {"speed": 0.10},
		"lab_cleanroom": {"quality": 0.22},
		"office_desk": {"contract_money": 0.05},
		"office_computer": {"xp": 0.05},
		"office_decor": {"instant_rep": 30.0},
		"premium_bench": {"quality": 0.20},
		"premium_microscope": {"quality": 0.15, "speed": 0.05},
		"premium_decor": {"instant_rep": 50.0},
		"break_sofa": {"satisfaction": 0.05, "patience": 5.0},
		"break_table": {"satisfaction": 0.05},
		"break_coffee": {"speed": 0.05, "patience": 10.0},
		"break_plant": {"instant_rep": 30.0},
		"showcase_pedestal": {"instant_rep": 120.0},
		"showcase_lighting": {"satisfaction": 0.05},
		"showcase_plants": {"instant_rep": 80.0},
	}

# ───────────────────────────── Points du monde ─────────────────────────────

# Les indices des places sont stables pendant toute la partie. Le canapé
# d'accueil conserve deux places, les dix autres sont dans le salon du parvis.
static func seat_points() -> Array:
	return seat_chairs()

static func seat_chairs() -> Array:
	var chairs: Array = []
	# Les trois premières places ouvrent le salon dès le Garage.
	for i in 10:
		var back := i % 2 == 0
		chairs.append({
			"pos": Vector3(3.30 + floori(i / 2.0) * 0.98, LOUNGE_FLOOR, -6.68 if back else -8.92),
			"facing": "south" if back else "north", "lounge": true
		})
		if i < 2:
			chairs.append({"pos": Vector3(-4.65 + 1.30 * i, 0.0, 2.92), "facing": "south", "on_sofa": true})
	return chairs

static func queue_points() -> Array:
	# En face du salon, pour ne masquer ni les personnes assises ni l'entrée.
	return [
		Vector3(-2.40, 0.05, -5.19), Vector3(-3.23, 0.05, -5.19),
		Vector3(-4.06, 0.05, -5.19), Vector3(-4.89, 0.05, -5.19),
		Vector3(-5.72, 0.05, -5.19), Vector3(-6.55, 0.05, -5.19),
	]

static func counter_service_point(slot: int = 0) -> Vector3:
	## Point de service devant le comptoir (4 postes espacés de 0,8 m) :
	## plusieurs clients peuvent être accueillis ou encaissés sans viser le même point.
	return Vector3(-1.2 + float(clampi(slot, 0, 3)) * 0.8, 0.0, -3.08)

static func cashier_stand_point(index: int) -> Vector3:
	## Caissiers alignés juste derrière le comptoir (4 postes espacés de 0,8 m).
	return Vector3(-1.2 + index * 0.8, 0.0, -1.68)

static func tech_counter_point(index: int) -> Vector3:
	## Techniciens en accueil/encaissement répartis sur 3 rangées décalées derrière le
	## comptoir : jamais superposés aux caissiers (z = -1,68) ni entre eux (12 postes,
	## écart minimal > 0,6 m entre rangées et > 0,8 m en diagonale).
	var row := clampi(index / 4, 0, 2)
	var col := index % 4
	var z := [-1.05, -0.32, 0.42][row] as float
	var x := (-1.2 if row != 1 else -1.6) + col * 0.8
	return Vector3(x, 0.0, z)

static func bench_work_point(slot_pos: Vector2) -> Vector3:
	return Vector3(slot_pos.x, 0.0, slot_pos.y - 0.72)
