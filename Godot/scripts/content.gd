class_name GameContent
extends RefCounted
## Toutes les données de progression du jeu, portées depuis ProgressionContent.cs,
## WorkshopSceneBootstrap.cs et ProgressionManager.cs du projet Unity.

const FREE_AGENT := "free_agent"

const WEATHER_RAIN := 1
const WEATHER_FOG := 2
const WEATHER_STORM := 4

const COUNTER_FRONT := Vector3(0.0, 0.0, -3.08)
const COUNTER_CHECKOUT := Vector3(0.88, 0.0, -2.98)
const LOBBY_POINT := Vector3(0.0, 0.0, -5.1)
const DOOR_WALL_Z := -4.0
const DOOR_CORRIDOR_HALF_WIDTH := 0.8
const DOOR_OUTSIDE := Vector3(0.0, 0.0, -4.68)
const DOOR_INSIDE := Vector3(0.0, 0.0, -3.78)
const SPAWN_OUTSIDE := Vector3(3.4, 0.0, -7.2)
const EXIT_OUTSIDE := Vector3(-4.2, 0.0, -7.2)
const COUNTER_CENTER := Vector3(0.0, 0.0, -2.35)
const WORKER_IDLE_POINT := Vector3(-1.6, 0.0, 1.6)

static func build_content() -> Dictionary:
	return {
		"shop_levels": _shop_levels(),
		"rooms": _rooms(),
		"room_items": _room_items(),
		"room_bonuses": _room_bonuses(),
		"room_staffing": _room_staffing(),
		"renovation": _renovation_plan(),
		"reception_needs": _reception_needs(),
		"parts_policy": _parts_policy(),
		"local_missions": _local_missions(),
		"quality_controls": _quality_controls(),
		"repair_pass": _repair_pass(),
		"bench_tiers": _bench_tiers(),
		"bench_slots": _bench_slots(),
		"new_bench_cost": 800.0,
		"tech_roles": _tech_roles(),
		"cashier_roles": _cashier_roles(),
		"cash_desk_levels": _cash_desk_levels(),
		"trainings": _trainings(),
		"tools": _tools(),
		"machines": _machines(),
		"research": _research(),
		"segments": _segments(),
		"contracts": _contracts(),
		"devices": _devices(),
		"base_categories": ["Smartphone", "Tablette", "Console"],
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

# ───────────────────────────── Niveaux de boutique ─────────────────────────────

static func _shop_levels() -> Array:
	return [
		{"id": "shop_garage", "name": "Garage", "description": "Un petit garage au fond d'une ruelle. L'odeur de renfermé et les ampoules qui clignotent donnent le ton.", "cost": 0.0, "rep": 0.0, "max_benches": 1, "max_techs": 1, "max_cashiers": 1, "seats": 3, "accent": Color(0.42, 0.52, 0.62)},
		{"id": "shop_small_workshop", "name": "Petit Atelier", "description": "Un vrai local avec de la lumière. On commence à respirer.", "cost": 500.0, "rep": 10.0, "max_benches": 2, "max_techs": 2, "max_cashiers": 1, "seats": 4, "accent": Color(0.28, 0.66, 0.80)},
		{"id": "shop_modern_workshop", "name": "Atelier Moderne", "description": "Étagères rangées, bons outils, bonne ambiance.", "cost": 2000.0, "rep": 100.0, "max_benches": 3, "max_techs": 3, "max_cashiers": 2, "seats": 5, "accent": Color(0.30, 0.72, 0.86)},
		{"id": "shop_big_workshop", "name": "Grand Atelier", "description": "On commence à avoir de la place. Plusieurs techniciens peuvent travailler en même temps.", "cost": 6000.0, "rep": 450.0, "max_benches": 4, "max_techs": 5, "max_cashiers": 2, "seats": 6, "accent": Color(0.36, 0.78, 0.74)},
		{"id": "shop_repair_center", "name": "Centre de Réparation", "description": "Un vrai centre professionnel. Les clients viennent de toute la ville.", "cost": 15000.0, "rep": 1100.0, "max_benches": 6, "max_techs": 8, "max_cashiers": 3, "seats": 8, "accent": Color(0.55, 0.62, 0.95)},
		{"id": "shop_national_center", "name": "Centre National", "description": "Plusieurs agences, des techniciens partout. On rayonne au niveau national.", "cost": 40000.0, "rep": 1600.0, "max_benches": 8, "max_techs": 12, "max_cashiers": 3, "seats": 10, "accent": Color(0.86, 0.62, 0.30)},
		{"id": "shop_headquarters", "name": "Siège Social", "description": "L'empire de la réparation. Rien ne vous résiste.", "cost": 100000.0, "rep": 2000.0, "max_benches": 12, "max_techs": 20, "max_cashiers": 4, "seats": 12, "accent": Color(0.95, 0.76, 0.34)},
	]

# ───────────────────────────── Établis ─────────────────────────────

static func _bench_tiers() -> Array:
	return [
		{"id": "tier_basic", "name": "Établi Basique", "description": "Un établi fonctionnel, un peu bancal mais on fait avec.", "cost": 0.0, "speed": 1.00, "quality": 1.00, "color": Color(0.55, 0.50, 0.42)},
		{"id": "tier_standard", "name": "Établi Standard", "description": "Un établi solide avec un bon plan de travail.", "cost": 800.0, "speed": 1.08, "quality": 1.06, "color": Color(0.35, 0.65, 0.45)},
		{"id": "tier_pro", "name": "Établi Pro", "description": "Plan de travail large, éclairage intégré, prises multiples.", "cost": 2500.0, "speed": 1.18, "quality": 1.12, "color": Color(0.25, 0.55, 0.85)},
		{"id": "tier_premium", "name": "Établi Premium", "description": "Station de travail professionnelle avec tapis ESD et loupe binoculaire.", "cost": 5000.0, "speed": 1.30, "quality": 1.18, "color": Color(0.55, 0.35, 0.85)},
		{"id": "tier_expert", "name": "Établi Expert", "description": "Établi haut de gamme avec extraction de fumée et bras articulé.", "cost": 10000.0, "speed": 1.45, "quality": 1.24, "color": Color(0.90, 0.60, 0.20)},
		{"id": "tier_diagnostic", "name": "Station de Diagnostic", "description": "Établi dédié au diagnostic avec équipement de test avancé.", "cost": 15000.0, "speed": 1.65, "quality": 1.30, "color": Color(0.20, 0.75, 0.70)},
	]

static func _bench_slots() -> Array:
	## Positions monde = position de la pièce + position locale du slot (comme Unity).
	return [
		{"id": "bench_1", "label": "Établi 1", "pos": Vector2(3.5, 0.8), "gating_room": "main_workshop"},
		{"id": "bench_2", "label": "Établi 2", "pos": Vector2(5.5, 0.8), "gating_room": "main_workshop"},
		{"id": "bench_3", "label": "Établi 3", "pos": Vector2(3.6, 8.6), "gating_room": "storage"},
		{"id": "bench_4", "label": "Établi 4", "pos": Vector2(1.4, 10.6), "gating_room": "storage"},
		{"id": "bench_5", "label": "Établi 5", "pos": Vector2(3.6, 10.6), "gating_room": "storage"},
		{"id": "bench_6", "label": "Établi 6", "pos": Vector2(5.7, 9.6), "gating_room": "storage"},
		{"id": "bench_7", "label": "Établi 7", "pos": Vector2(16.2, 8.7), "gating_room": "laboratory"},
		{"id": "bench_8", "label": "Établi 8", "pos": Vector2(18.8, 8.7), "gating_room": "laboratory"},
		{"id": "bench_9", "label": "Établi 9", "pos": Vector2(16.2, 11.0), "gating_room": "laboratory"},
		{"id": "bench_10", "label": "Établi 10", "pos": Vector2(18.8, 11.0), "gating_room": "laboratory"},
		{"id": "bench_11", "label": "Établi 11", "pos": Vector2(15.1, 17.6), "gating_room": "premium_lab"},
		{"id": "bench_12", "label": "Établi 12", "pos": Vector2(18.1, 17.6), "gating_room": "premium_lab"},
	]

# ───────────────────────────── Employés ─────────────────────────────

static func _tech_roles() -> Array:
	return [
		{"id": "tech_intern", "name": "Stagiaire", "description": "Apprend sur le tas. Lent mais ne coûte pas cher.", "hiring_cost": 0.0, "wage": 15.0, "speed": 0.70, "quality": 0.80, "spec": "Smartphone", "min_level": 0, "promote_from": "", "promo_cost": 0.0, "promo_wage": 15.0, "lvl_cost_base": 300.0, "lvl_cost_step": 100.0, "lvl_wage_inc": 5.0, "lvl_speed_step": 0.10, "lvl_quality_step": 0.10, "max_level": 10},
		{"id": "tech_regular", "name": "Technicien", "description": "Un stagiaire confirmé, polyvalent et fiable.", "hiring_cost": 0.0, "wage": 25.0, "speed": 0.90, "quality": 0.95, "spec": "Smartphone", "min_level": 3, "promote_from": "tech_intern", "promo_cost": 500.0, "promo_wage": 25.0, "lvl_cost_base": 300.0, "lvl_cost_step": 100.0, "lvl_wage_inc": 5.0, "lvl_speed_step": 0.10, "lvl_quality_step": 0.10, "max_level": 10},
		{"id": "tech_junior", "name": "Technicien Junior", "description": "Les bases sont acquises. Travaille correctement.", "hiring_cost": 0.0, "wage": 40.0, "speed": 1.05, "quality": 1.05, "spec": "Smartphone", "min_level": 6, "promote_from": "tech_regular", "promo_cost": 1500.0, "promo_wage": 40.0, "lvl_cost_base": 300.0, "lvl_cost_step": 100.0, "lvl_wage_inc": 5.0, "lvl_speed_step": 0.10, "lvl_quality_step": 0.10, "max_level": 10},
		{"id": "tech_senior", "name": "Technicien Senior", "description": "Un expert confirmé, rapide et précis.", "hiring_cost": 0.0, "wage": 60.0, "speed": 1.20, "quality": 1.15, "spec": "Smartphone", "min_level": 9, "promote_from": "tech_junior", "promo_cost": 3000.0, "promo_wage": 60.0, "lvl_cost_base": 300.0, "lvl_cost_step": 100.0, "lvl_wage_inc": 5.0, "lvl_speed_step": 0.10, "lvl_quality_step": 0.10, "max_level": 10},
	]

static func _cashier_roles() -> Array:
	return [
		{"id": "cashier_starter", "name": "Hôte d'Accueil", "description": "Accueille les clients et prend les appareils en charge.", "hiring_cost": 0.0, "wage": 15.0, "intake_speed": 1.00, "phone_bonus": 0.0, "promote_from": "", "promo_cost": 0.0, "promo_wage": 15.0, "lvl_cost_base": 300.0, "lvl_cost_step": 100.0, "lvl_wage_inc": 5.0, "lvl_intake_step": 0.05, "max_level": 10},
		{"id": "cashier_regular", "name": "Réceptionniste", "description": "Gère la réception plus vite et répond mieux au téléphone.", "hiring_cost": 0.0, "wage": 25.0, "intake_speed": 1.20, "phone_bonus": 0.10, "promote_from": "cashier_starter", "promo_cost": 400.0, "promo_wage": 25.0, "lvl_cost_base": 300.0, "lvl_cost_step": 100.0, "lvl_wage_inc": 5.0, "lvl_intake_step": 0.05, "max_level": 10},
		{"id": "cashier_senior", "name": "Chef de l'Accueil", "description": "Un as de l'accueil. Prise en charge éclair.", "hiring_cost": 0.0, "wage": 40.0, "intake_speed": 1.40, "phone_bonus": 0.20, "promote_from": "cashier_regular", "promo_cost": 1500.0, "promo_wage": 40.0, "lvl_cost_base": 300.0, "lvl_cost_step": 100.0, "lvl_wage_inc": 5.0, "lvl_intake_step": 0.05, "max_level": 10},
	]

static func _cash_desk_levels() -> Array:
	return [
		{"id": "desk_basic", "name": "Caisse Basique", "description": "Un simple comptoir d'accueil avec une chaise.", "cost": 0.0, "rep": 0.0, "max_cashiers": 1, "intake_speed": 1.00, "phone_bonus": 0.0},
		{"id": "desk_modern", "name": "Caisse Moderne", "description": "Un poste d'accueil équipé. Traite la file plus vite.", "cost": 500.0, "rep": 100.0, "max_cashiers": 2, "intake_speed": 1.15, "phone_bonus": 0.10},
		{"id": "desk_advanced", "name": "Caisse Haute Performance", "description": "Plusieurs caissiers, prise en charge express.", "cost": 2500.0, "rep": 700.0, "max_cashiers": 4, "intake_speed": 1.30, "phone_bonus": 0.20},
	]

# ───────────────────────────── Formation, outils, machines, recherche ─────────────────────────────

static func _trainings() -> Array:
	return [
		{"id": "training_android", "name": "Formation Smartphones Android", "description": "Maîtrisez la réparation des smartphones Android.", "cost": 400.0, "speed": 0.10, "quality": 0.10, "category": "", "devices": ["PhoneScreen", "PhoneBattery"], "req": []},
		{"id": "training_apple", "name": "Formation Apple", "description": "Spécialisez-vous sur les écrans et batteries Apple.", "cost": 1200.0, "speed": 0.15, "quality": 0.15, "category": "Tablette", "devices": ["TabletScreen"], "req": ["training_android"]},
		{"id": "training_console", "name": "Formation Console", "description": "Micro-soudure et réparation avancée des consoles.", "cost": 1500.0, "speed": 0.10, "quality": 0.20, "category": "Console", "devices": ["ConsoleDisk"], "req": ["training_android"]},
		{"id": "training_pc", "name": "Formation PC", "description": "Diagnostic et réparation de PC fixes et portables.", "cost": 2000.0, "speed": 0.15, "quality": 0.15, "category": "PC", "devices": ["LaptopMotherboard", "PCDiagnostics"], "req": ["training_android"]},
		{"id": "training_soldering", "name": "Formation Soudure", "description": "Maîtrisez la micro-soudure et le reballing BGA.", "cost": 3000.0, "speed": 0.10, "quality": 0.30, "category": "", "devices": [], "req": ["training_console"]},
		{"id": "training_diagnostic", "name": "Formation Diagnostic", "description": "Techniques avancées de diagnostic électronique.", "cost": 2500.0, "speed": 0.20, "quality": 0.10, "category": "", "devices": ["PCDiagnostics"], "req": ["training_pc"]},
		{"id": "training_tv", "name": "Formation TV et Écrans", "description": "Réparation de TV, moniteurs et grands écrans.", "cost": 3500.0, "speed": 0.10, "quality": 0.15, "category": "TV", "devices": ["TVPower"], "req": ["training_soldering"]},
		{"id": "training_drone", "name": "Formation Drone", "description": "Calibration de gyroscopes, réparation de moteurs.", "cost": 4000.0, "speed": 0.15, "quality": 0.15, "category": "Drone", "devices": ["DroneMotor"], "req": ["training_diagnostic"]},
		{"id": "training_watch", "name": "Formation Smartwatch", "description": "Micro-réparation de montres connectées.", "cost": 3000.0, "speed": 0.20, "quality": 0.20, "category": "Smartwatch", "devices": ["WatchBattery"], "req": ["training_soldering"]},
	]

static func _tools() -> Array:
	return [
		{"id": "tool_screwdriver", "name": "Tournevis Professionnel", "description": "Set de 50 embouts de précision. Indispensable.", "cost": 50.0, "speed": 0.05, "quality": 0.02, "req": []},
		{"id": "tool_precision", "name": "Kit de Précision", "description": "Pincettes, loupes, tapis magnétique.", "cost": 120.0, "speed": 0.05, "quality": 0.08, "req": []},
		{"id": "tool_multimeter", "name": "Multimètre", "description": "Multimètre numérique haute précision.", "cost": 80.0, "speed": 0.08, "quality": 0.05, "req": ["tool_screwdriver"]},
		{"id": "tool_thermal", "name": "Caméra Thermique", "description": "Repérez les courts-circuits et les points chauds.", "cost": 350.0, "speed": 0.15, "quality": 0.10, "req": ["tool_multimeter"]},
		{"id": "tool_microscope", "name": "Microscope Digital", "description": "Zoom 200x pour souder les plus petits composants.", "cost": 500.0, "speed": 0.10, "quality": 0.20, "req": ["tool_precision"]},
		{"id": "tool_soldering", "name": "Station de Soudure", "description": "Station de soudure à température réglable.", "cost": 200.0, "speed": 0.10, "quality": 0.10, "req": ["tool_screwdriver"]},
		{"id": "tool_bga", "name": "Station BGA", "description": "Station de reballing BGA professionnelle.", "cost": 1200.0, "speed": 0.15, "quality": 0.20, "req": ["tool_soldering", "tool_microscope"]},
		{"id": "tool_laser", "name": "Machine Laser", "description": "Découpe et gravure de précision au laser.", "cost": 3000.0, "speed": 0.20, "quality": 0.15, "req": ["tool_bga"]},
		{"id": "tool_3dprinter", "name": "Imprimante 3D", "description": "Imprimez vos propres pièces de rechange.", "cost": 2500.0, "speed": 0.10, "quality": 0.25, "req": ["tool_bga"]},
	]

static func _machines() -> Array:
	return [
		{"id": "machine_cleaning", "name": "Machine de Nettoyage", "description": "Nettoyage par ultrasons pour cartes électroniques.", "cost": 800.0, "speed": 0.10, "quality": 0.10, "unlock_categories": [], "req": []},
		{"id": "machine_battery", "name": "Testeur de Batterie", "description": "Teste et analyse les batteries lithium.", "cost": 600.0, "speed": 0.08, "quality": 0.12, "unlock_categories": ["Smartwatch"], "req": []},
		{"id": "machine_calibration", "name": "Machine de Calibrage", "description": "Calibre les écrans et les capteurs.", "cost": 1500.0, "speed": 0.12, "quality": 0.15, "unlock_categories": ["TV"], "req": []},
		{"id": "machine_data_recovery", "name": "Récupération de Données", "description": "Récupérez les données des disques défaillants.", "cost": 4000.0, "speed": 0.10, "quality": 0.20, "unlock_categories": [], "req": []},
		{"id": "machine_screen_test", "name": "Testeur d'Écran", "description": "Teste la qualité et la réactivité des écrans.", "cost": 2000.0, "speed": 0.15, "quality": 0.15, "unlock_categories": [], "req": []},
		{"id": "machine_robot", "name": "Robot de Diagnostic", "description": "Robot IA de diagnostic automatique.", "cost": 10000.0, "speed": 0.25, "quality": 0.20, "unlock_categories": [], "req": []},
	]

static func _research() -> Array:
	return [
		{"id": "research_soldering_tech", "name": "Nouvelles Techniques de Soudure", "description": "Développement de techniques de soudure avancées.", "cost": 2000.0, "speed": 0.10, "quality": 0.05, "unlock_categories": [], "req": []},
		{"id": "research_diagnostic_ai", "name": "Diagnostic par IA", "description": "IA pour diagnostiquer les pannes plus rapidement.", "cost": 5000.0, "speed": 0.15, "quality": 0.0, "unlock_categories": [], "req": ["research_soldering_tech"]},
		{"id": "research_materials", "name": "Matériaux Avancés", "description": "Recherche de nouveaux matériaux pour des réparations plus durables.", "cost": 3000.0, "speed": 0.0, "quality": 0.15, "unlock_categories": [], "req": ["research_soldering_tech"]},
		{"id": "research_console_architecture", "name": "Architecture Console", "description": "Compréhension approfondie de l'architecture des consoles.", "cost": 4000.0, "speed": 0.10, "quality": 0.10, "unlock_categories": ["Console"], "req": ["research_soldering_tech"]},
		{"id": "research_data_recovery", "name": "Récupération de Données", "description": "Techniques avancées de récupération de données.", "cost": 6000.0, "speed": 0.05, "quality": 0.20, "unlock_categories": ["PC"], "req": ["research_materials"]},
		{"id": "research_wireless", "name": "Technologies Sans Fil", "description": "Maîtrise des technologies sans fil (Bluetooth, Wi-Fi, NFC).", "cost": 3500.0, "speed": 0.08, "quality": 0.08, "unlock_categories": ["Smartwatch"], "req": ["research_soldering_tech"]},
		{"id": "research_ai_diagnostics", "name": "Diagnostics IA Avancés", "description": "Système de diagnostic IA de nouvelle génération.", "cost": 15000.0, "speed": 0.20, "quality": 0.15, "unlock_categories": [], "req": ["research_diagnostic_ai"]},
		{"id": "research_nanotech", "name": "Nanotechnologies", "description": "Applications des nanotechnologies à la réparation.", "cost": 50000.0, "speed": 0.10, "quality": 0.30, "unlock_categories": [], "req": ["research_ai_diagnostics", "research_materials"]},
	]

# ───────────────────────────── Appareils ─────────────────────────────

static func _devices() -> Array:
	return [
		{"id": "PhoneScreen", "name": "AMOLED Screen Change", "category": "Smartphone", "brand": "Samsung", "difficulty": 3, "repair_time": 12.0, "price": 120.0, "xp": 25, "rep": 2.5},
		{"id": "PhoneBattery", "name": "Lithium Battery Swap", "category": "Smartphone", "brand": "Apple", "difficulty": 2, "repair_time": 8.0, "price": 65.0, "xp": 15, "rep": 1.5},
		{"id": "LaptopMotherboard", "name": "Motherboard Repair", "category": "Laptop", "brand": "Dell", "difficulty": 5, "repair_time": 20.0, "price": 200.0, "xp": 40, "rep": 4.0},
		{"id": "ConsoleDisk", "name": "Disk Drive Replacement", "category": "Console", "brand": "Sony", "difficulty": 4, "repair_time": 15.0, "price": 90.0, "xp": 20, "rep": 2.0},
		{"id": "PCDiagnostics", "name": "Full Diagnostics", "category": "PC", "brand": "Custom", "difficulty": 3, "repair_time": 10.0, "price": 80.0, "xp": 18, "rep": 1.8},
		{"id": "TabletScreen", "name": "Screen Digitizer", "category": "Tablette", "brand": "Lenovo", "difficulty": 3, "repair_time": 14.0, "price": 110.0, "xp": 22, "rep": 2.0},
		{"id": "TVPower", "name": "Power Supply Unit", "category": "TV", "brand": "LG", "difficulty": 6, "repair_time": 25.0, "price": 150.0, "xp": 35, "rep": 3.5},
		{"id": "DroneMotor", "name": "Motor Calibration", "category": "Drone", "brand": "DJI", "difficulty": 5, "repair_time": 18.0, "price": 130.0, "xp": 28, "rep": 2.8},
		{"id": "WatchBattery", "name": "Smartwatch Battery", "category": "Smartwatch", "brand": "Apple", "difficulty": 2, "repair_time": 6.0, "price": 50.0, "xp": 12, "rep": 1.2},
	]

# ───────────────────────────── Segments clients & contrats ─────────────────────────────

static func _segments() -> Array:
	return [
		{"id": "segment_individuals", "name": "Particuliers", "rep": 0.0, "budget": 1.0, "patience": 1.0, "rep_mult": 1.0, "preferred": []},
		{"id": "segment_students", "name": "Étudiants", "rep": 10.0, "budget": 0.85, "patience": 1.5, "rep_mult": 0.9, "preferred": []},
		{"id": "segment_gamers", "name": "Gamers", "rep": 100.0, "budget": 1.25, "patience": 0.6, "rep_mult": 1.05, "preferred": ["Console", "PC"]},
		{"id": "segment_influencers", "name": "Influenceurs", "rep": 250.0, "budget": 1.5, "patience": 0.3, "rep_mult": 1.15, "preferred": ["Smartphone", "Tablette"]},
		{"id": "segment_schools", "name": "Écoles", "rep": 450.0, "budget": 1.1, "patience": 3.0, "rep_mult": 1.1, "preferred": ["Tablette", "Laptop"]},
		{"id": "segment_business", "name": "Entreprises", "rep": 700.0, "budget": 1.6, "patience": 2.0, "rep_mult": 1.25, "preferred": ["PC", "Laptop"]},
		{"id": "segment_admin", "name": "Administrations", "rep": 1100.0, "budget": 1.8, "patience": 2.5, "rep_mult": 1.35, "preferred": ["PC", "Laptop", "TV"]},
		{"id": "segment_hospitals", "name": "Hôpitaux", "rep": 1600.0, "budget": 2.0, "patience": 1.5, "rep_mult": 1.5, "preferred": ["PC", "TV", "Drone"]},
	]

static func _contracts() -> Array:
	return [
		{"id": "contract_start", "title": "Premières Réparations", "description": "Réparer 15 smartphones pour faire vos preuves.", "required": 15, "category": "Smartphone", "any": false, "money": 750.0, "rep": 100.0, "time": 600.0, "rep_req": 0.0, "req": []},
		{"id": "contract_tablets", "title": "Vague de Tablettes", "description": "Une école vous confie 20 tablettes à réparer.", "required": 20, "category": "Tablette", "any": false, "money": 2000.0, "rep": 200.0, "time": 900.0, "rep_req": 50.0, "req": ["training_apple"]},
		{"id": "contract_gamers", "title": "Sauvez le Tournoi", "description": "Un tournoi e-sport compte sur vous pour réparer 10 consoles.", "required": 10, "category": "Console", "any": false, "money": 3000.0, "rep": 250.0, "time": 600.0, "rep_req": 150.0, "req": ["training_console"]},
		{"id": "contract_business_pcs", "title": "Parc Informatique", "description": "Une PME vous engage pour réparer 25 PC.", "required": 25, "category": "PC", "any": false, "money": 6000.0, "rep": 350.0, "time": 1200.0, "rep_req": 300.0, "req": ["training_pc"]},
		{"id": "contract_macs", "title": "Apple Corps", "description": "Réparer 10 MacBook pour une startup branchée.", "required": 10, "category": "Laptop", "any": false, "money": 5000.0, "rep": 300.0, "time": 900.0, "rep_req": 450.0, "req": ["training_apple", "tool_bga", "training_pc"]},
		{"id": "contract_tvs", "title": "Écrans Géants", "description": "Un hôtel vous confie 5 TV à réparer.", "required": 5, "category": "TV", "any": false, "money": 4500.0, "rep": 250.0, "time": 900.0, "rep_req": 650.0, "req": ["training_tv"]},
		{"id": "contract_drones", "title": "Flotte de Drones", "description": "Une entreprise de livraison vous confie 15 drones.", "required": 15, "category": "Drone", "any": false, "money": 8000.0, "rep": 400.0, "time": 1200.0, "rep_req": 1000.0, "req": ["training_drone", "machine_calibration"]},
		{"id": "contract_prestige", "title": "Contrat Prestige", "description": "Réparer 50 appareils de toutes catégories. Le défi ultime.", "required": 50, "category": "", "any": true, "money": 25000.0, "rep": 1000.0, "time": 1800.0, "rep_req": 1800.0, "req": ["research_ai_diagnostics"]},
	]

# ───────────────────────────── Pièces & améliorations de pièce ─────────────────────────────

static func _rooms() -> Array:
	return [
		{"id": "main_workshop", "name": "Atelier principal", "description": "La pièce de départ où les appareils sont réparés.", "theme": "Réparation", "pos": Vector2(0, 0), "shop_level": 0, "cost": 0.0, "rep": 0.0, "required_room": "", "required_level": 0, "required_trainings": [], "exterior": false, "slots": ["bench_1", "bench_2"], "floor": Color(0.23, 0.27, 0.33), "accent": Color(0.20, 0.62, 0.82)},
		{"id": "reception", "name": "Accueil", "description": "La première pièce à débloquer : les clients y sont accueillis et attendent leur appareil.", "theme": "Client", "pos": Vector2(14, 0), "shop_level": 1, "cost": 1200.0, "rep": 20.0, "required_room": "", "required_level": 0, "required_trainings": [], "exterior": false, "slots": [], "floor": Color(0.20, 0.28, 0.32), "accent": Color(0.25, 0.75, 0.85)},
		{"id": "storage", "name": "Réserve", "description": "Un espace de stockage pour les composants et les pièces détachées. Débloque les établis 3 à 6.", "theme": "Stockage", "pos": Vector2(0, 8), "shop_level": 2, "cost": 1200.0, "rep": 80.0, "required_room": "", "required_level": 0, "required_trainings": [], "exterior": false, "slots": ["bench_3", "bench_4", "bench_5", "bench_6"], "floor": Color(0.28, 0.26, 0.22), "accent": Color(0.85, 0.58, 0.25)},
		{"id": "laboratory", "name": "Laboratoire", "description": "Une salle spécialisée pour les diagnostics avancés. Débloque les établis 7 à 10.", "theme": "Technologie avancée", "pos": Vector2(14, 8), "shop_level": 3, "cost": 6000.0, "rep": 500.0, "required_room": "storage", "required_level": 3, "required_trainings": ["training_diagnostic"], "exterior": false, "slots": ["bench_7", "bench_8", "bench_9", "bench_10"], "floor": Color(0.16, 0.24, 0.33), "accent": Color(0.30, 0.80, 1.00)},
		{"id": "office", "name": "Bureau", "description": "Un bureau pour gérer l'activité et les contrats du magasin.", "theme": "Administration", "pos": Vector2(0, 24), "shop_level": 4, "cost": 9000.0, "rep": 1100.0, "required_room": "reception", "required_level": 3, "required_trainings": [], "exterior": false, "slots": [], "floor": Color(0.26, 0.22, 0.18), "accent": Color(0.80, 0.60, 0.35)},
		{"id": "premium_lab", "name": "Salle premium", "description": "Un espace haut de gamme pour les réparations les plus exigeantes. Débloque les établis 11 et 12.", "theme": "Réparation haut de gamme", "pos": Vector2(14, 16), "shop_level": 4, "cost": 14000.0, "rep": 1300.0, "required_room": "laboratory", "required_level": 3, "required_trainings": [], "exterior": false, "slots": ["bench_11", "bench_12"], "floor": Color(0.24, 0.18, 0.30), "accent": Color(0.90, 0.55, 0.95)},
		{"id": "showroom", "name": "Salle d'exposition", "description": "Une vitrine prestigieuse pour présenter les meilleurs résultats du magasin.", "theme": "Prestige", "pos": Vector2(0, 16), "shop_level": 5, "cost": 12000.0, "rep": 1600.0, "required_room": "premium_lab", "required_level": 3, "required_trainings": [], "exterior": false, "slots": [], "floor": Color(0.28, 0.24, 0.16), "accent": Color(0.95, 0.75, 0.30)},
		{"id": "break_room", "name": "Salle de pause", "description": "Un espace détente où les techniciens rechargent les batteries.", "theme": "Pause", "pos": Vector2(14, 24), "shop_level": 6, "cost": 12000.0, "rep": 1800.0, "required_room": "premium_lab", "required_level": 3, "required_trainings": [], "exterior": false, "slots": [], "floor": Color(0.30, 0.25, 0.20), "accent": Color(0.85, 0.58, 0.28)},
		{"id": "parking_part_1", "name": "Parking — partie 1", "description": "Le premier emplacement de stationnement, collé au flanc ouest du complexe.", "theme": "Parking", "pos": Vector2(-28, 0), "shop_level": 1, "cost": 1200.0, "rep": 20.0, "required_room": "", "required_level": 0, "required_trainings": [], "exterior": true, "slots": [], "floor": Color(0.20, 0.22, 0.25), "accent": Color(0.25, 0.70, 0.90)},
		{"id": "parking_part_2", "name": "Parking — partie 2", "description": "Le second emplacement, juste au nord de la zone de livraison, complète le parking collé au complexe.", "theme": "Parking", "pos": Vector2(-14, 8), "shop_level": 2, "cost": 1800.0, "rep": 120.0, "required_room": "parking_part_1", "required_level": 0, "required_trainings": [], "exterior": true, "slots": [], "floor": Color(0.20, 0.22, 0.25), "accent": Color(0.25, 0.70, 0.90)},
		{"id": "delivery_zone", "name": "Zone de livraison", "description": "Un espace extérieur réservé à la réception des composants et des colis, collé au mur ouest de l'atelier.", "theme": "Livraison", "pos": Vector2(-14, 0), "shop_level": 2, "cost": 2500.0, "rep": 150.0, "required_room": "", "required_level": 0, "required_trainings": [], "exterior": true, "slots": [], "floor": Color(0.24, 0.24, 0.25), "accent": Color(0.95, 0.62, 0.18)},
	]

static func _room_item(id: String, name: String, desc: String, cost: float, effect: String, type: String, x: float, z: float, scale: Vector3, color: Color) -> Dictionary:
	return {"id": id, "name": name, "desc": desc, "cost": cost, "effect": effect, "type": type, "local": Vector2(x, z), "scale": scale, "color": color}

static func _room_items() -> Dictionary:
	return {
		"main_workshop": [
			_room_item("workbench", "Établi de réparation", "Le premier poste de travail de l'atelier.", 0.0, "+1 poste de réparation", "bench", 3.5, 0.8, Vector3(1, 1, 1), Color(0.35, 0.42, 0.50)),
			_room_item("chair", "Chaise technicien", "Un siège confortable pour travailler efficacement.", 250.0, "+2 % vitesse de réparation", "chair", 2.35, 0.75, Vector3(1, 1, 1), Color(0.30, 0.34, 0.40)),
			_room_item("tool_cabinet", "Armoire à outils", "Les outils restent rangés et accessibles.", 600.0, "+5 % qualité", "cabinet", 4.95, 2.45, Vector3(1, 1, 1), Color(0.25, 0.35, 0.45)),
			_room_item("computer", "Ordinateur de diagnostic", "Aide à identifier les pannes plus rapidement.", 900.0, "+5 % vitesse de réparation", "monitor", 2.45, 2.45, Vector3(1, 1, 1), Color(0.12, 0.50, 0.82)),
			_room_item("machine", "Machine de diagnostic", "Un équipement avancé pour les réparations complexes.", 2500.0, "+15 % vitesse de réparation", "machine", 3.75, 2.45, Vector3(1, 1, 1), Color(0.18, 0.58, 0.82)),
			_room_item("shelf", "Étagère", "Stocke les composants du quotidien.", 450.0, "+2 % qualité, +3 s patience", "shelf", 0.85, 2.45, Vector3(1, 1, 1), Color(0.72, 0.48, 0.22)),
			_room_item("plant", "Décoration végétale", "Un atelier plus agréable pour tous.", 300.0, "+10 réputation", "plant", -6.15, 3.35, Vector3(1, 1, 1), Color(0.20, 0.65, 0.30)),
		],
		"storage": [
			# Équipements regroupés dans la moitié ouest de la Réserve (positions locales
			# ajustées par rapport à Unity) pour ne pas toucher les établis 3 à 6.
			_room_item("storage_shelves", "Étagères de stockage", "Range les pièces détachées et augmente la capacité de réserve.", 450.0, "+4 s de patience des clients", "shelf", -4.8, 2.8, Vector3(1.2, 1.2, 1.2), Color(0.80, 0.52, 0.20)),
			_room_item("storage_boxes", "Cartons de composants", "Un premier stock de pièces détachées.", 300.0, "+3 s de patience des clients", "box", -2.6, 2.9, Vector3(1, 1, 1), Color(0.64, 0.42, 0.20)),
			_room_item("storage_worktable", "Table de préparation", "Prépare les commandes plus efficacement.", 900.0, "+5 % vitesse de réparation", "table", -1.7, 0.9, Vector3(1, 1, 1), Color(0.35, 0.40, 0.48)),
			_room_item("storage_inventory", "Armoire d'inventaire", "Centralise le suivi des composants.", 1600.0, "+3 % vitesse de réparation", "cabinet", -4.6, 0.5, Vector3(1, 1, 1), Color(0.25, 0.35, 0.45)),
		],
		"reception": [
			_room_item("reception_counter", "Comptoir d'accueil", "Le point central de la prise en charge client.", 1000.0, "+1 place d'attente, satisfait « Accueil »", "counter", 0.0, 1.5, Vector3(1.4, 1, 1), Color(0.18, 0.42, 0.58)),
			_room_item("reception_seats", "Zone d'attente", "Des sièges confortables pour les clients.", 650.0, "+2 places d'attente, satisfait « Confort »", "chair", -2.2, -1.6, Vector3(1, 1, 1), Color(0.30, 0.35, 0.42)),
			_room_item("reception_register", "Caisse", "Accélère la gestion des paiements.", 1200.0, "+10 % vitesse de réception, satisfait « Rapidité »", "monitor", 2.2, 1.1, Vector3(1, 1, 1), Color(0.15, 0.70, 0.65)),
			_room_item("reception_decor", "Décoration d'accueil", "Une ambiance plus chaleureuse pour les clients.", 500.0, "+20 réputation, +2 % satisfaction, satisfait « Ambiance »", "plant", 5.0, -2.4, Vector3(1, 1, 1), Color(0.20, 0.65, 0.30)),
		],
		"laboratory": [
			_room_item("lab_diagnostic", "Poste de diagnostic", "Analyse les appareils complexes.", 2200.0, "+15 % qualité de réparation", "machine", -4.8, 2.2, Vector3(1.2, 1.2, 1.2), Color(0.18, 0.58, 0.82)),
			_room_item("lab_oscilloscope", "Oscilloscope", "Permet de détecter les signaux défaillants.", 1800.0, "+10 % vitesse de réparation", "monitor", -4.9, 0.4, Vector3(1, 1, 1), Color(0.20, 0.75, 0.95)),
			_room_item("lab_cleanroom", "Zone propre", "Un espace protégé pour les réparations sensibles.", 3500.0, "+10 % qualité de réparation", "table", 0.0, -0.2, Vector3(1, 1, 1), Color(0.60, 0.72, 0.82)),
		],
		"office": [
			_room_item("office_desk", "Bureau administratif", "Un espace dédié à la gestion du magasin.", 1200.0, "+5 % revenus des contrats", "table", 0.0, 0.0, Vector3(1.2, 1.2, 1.2), Color(0.50, 0.30, 0.18)),
			_room_item("office_computer", "Ordinateur de gestion", "Centralise les rapports et les objectifs.", 1800.0, "+5 % XP", "monitor", 0.0, 1.0, Vector3(1, 1, 1), Color(0.15, 0.55, 0.82)),
			_room_item("office_decor", "Décoration administrative", "Donne du prestige au bureau.", 800.0, "+30 réputation", "plant", 4.4, 2.1, Vector3(1, 1, 1), Color(0.20, 0.65, 0.30)),
		],
		"premium_lab": [
			_room_item("premium_bench", "Établi premium", "Une station haut de gamme pour les appareils délicats.", 5000.0, "+20 % qualité de réparation", "bench", -1.0, -0.6, Vector3(1, 1, 1), Color(0.72, 0.42, 0.85)),
			_room_item("premium_microscope", "Microscope professionnel", "Travaille sur les composants les plus fins.", 4200.0, "+15 % qualité, +5 % vitesse", "monitor", -3.2, 0.6, Vector3(1, 1, 1), Color(0.72, 0.52, 0.95)),
			_room_item("premium_decor", "Finition premium", "Une présentation à la hauteur des clients exigeants.", 2500.0, "+50 réputation", "plant", -4.6, -1.5, Vector3(1, 1, 1), Color(0.70, 0.32, 0.85)),
		],
		"break_room": [
			_room_item("break_sofa", "Canapé de repos", "Un canapé pour que les techniciens se détendent.", 900.0, "+5 % satisfaction, +5 s patience", "table", -2.6, 1.2, Vector3(1.8, 0.6, 1.0), Color(0.50, 0.32, 0.20)),
			_room_item("break_table", "Table de pause", "Un coin repas pour les pauses.", 600.0, "+5 % satisfaction", "table", 2.1, 1.2, Vector3(1.2, 1, 1.2), Color(0.45, 0.38, 0.28)),
			_room_item("break_coffee", "Machine à café", "Un bon café remonte le moral des équipes.", 800.0, "+5 % vitesse de réparation, +10 s patience", "cabinet", 0.0, -1.7, Vector3(1, 1, 1), Color(0.35, 0.24, 0.18)),
			_room_item("break_plant", "Plante détente", "Un peu de verdure pour décompresser.", 400.0, "+30 réputation", "plant", 4.8, -1.5, Vector3(1, 1, 1), Color(0.25, 0.65, 0.35)),
		],
		"showroom": [
			_room_item("showcase_pedestal", "Présentoir principal", "Expose les meilleures réparations du magasin.", 3000.0, "+50 réputation", "table", 0.0, 0.0, Vector3(1.3, 1.3, 1.3), Color(0.75, 0.55, 0.18)),
			_room_item("showcase_lighting", "Éclairage d'exposition", "Met en valeur les appareils réparés.", 2200.0, "+5 % satisfaction", "light", 0.0, 2.0, Vector3(1, 1, 1), Color(1.0, 0.78, 0.35)),
			_room_item("showcase_plants", "Décoration prestige", "Une finition élégante pour la vitrine.", 1800.0, "+80 réputation", "plant", 4.6, -1.6, Vector3(1, 1, 1), Color(0.25, 0.70, 0.38)),
		],
		"parking_part_1": [],
		"parking_part_2": [],
		"delivery_zone": [],
	}

static func _staff_need(worker_type: String, workers_required: int, need_id: String, need_name: String, need_desc: String, reward_money: float, reward_rep: float) -> Dictionary:
	return {
		"workers_type_required": worker_type,
		"workers_required": workers_required,
		"need_id": need_id,
		"need_name": need_name,
		"need_desc": need_desc,
		"reward_money": reward_money,
		"reward_rep": reward_rep,
	}

static func _room_staffing() -> Dictionary:
	## Staffing par zone (mode Refondation) : chaque pièce débloquée déclare un besoin
	## en employés d'un type (technicien ou caissier). La demande est mutualisée par type.
	return {
		"main_workshop": _staff_need("technician", 1, "repair", "Réparation", "Les techniciens réparent vite et bien les appareils de l'atelier.", 2.0, 0.10),
		"reception": _staff_need("cashier", 1, "welcome", "Accueil", "Un caissier accueille les clients et encaisse sans attente.", 1.5, 0.10),
		"storage": _staff_need("technician", 1, "parts", "Pièces détachées", "Le technicien de la réserve prépare les pièces et limite les ruptures.", 2.5, 0.0),
		"laboratory": _staff_need("technician", 2, "diagnostic", "Diagnostic", "Deux techniciens au laboratoire accélèrent les diagnostics complexes.", 3.0, 0.15),
		"office": _staff_need("cashier", 1, "management", "Gestion", "Un caissier au bureau suit les contrats et les commandes fournisseurs.", 2.0, 0.10),
		"premium_lab": _staff_need("technician", 2, "premium", "Réparation premium", "Deux techniciens confirmés prennent soin des appareils haut de gamme.", 5.0, 0.20),
		"showroom": _staff_need("cashier", 1, "prestige", "Prestige", "Un caissier en salle d'exposition conseille les clients exigeants.", 3.0, 0.25),
		"delivery_zone": _staff_need("technician", 1, "logistics", "Logistique", "Un technicien à la livraison réceptionne et expédie plus vite.", 2.0, 0.05),
	}

static func _renovation_milestone(id: String, percent: int, name: String, desc: String, bonus: Dictionary, bonus_text: String) -> Dictionary:
	return {"id": id, "percent": percent, "name": name, "desc": desc, "bonus": bonus, "bonus_text": bonus_text}

static func _renovation_shop_task(id: String, type: String, value, label: String) -> Dictionary:
	return {"id": id, "type": type, "value": value, "label": label}

static func _renovation_plan() -> Dictionary:
	## Plan de rénovation : paliers globaux de complétion et tâches par niveau de boutique.
	## Les tâches par pièce sont dérivées de `rooms`, `room_items` et `room_staffing` :
	## ouvrir la pièce, installer chaque équipement, couvrir le besoin de personnel.
	return {
		"milestones": [
			_renovation_milestone("reno_25", 25, "Coup de neuf", "Le plan prend forme : l'atelier gagne en efficacité.", {"speed": 0.05}, "+5 % de vitesse de réparation"),
			_renovation_milestone("reno_50", 50, "Accueil soigné", "Les clients se sentent mieux accueillis.", {"satisfaction": 0.05}, "+5 % de satisfaction clients"),
			_renovation_milestone("reno_75", 75, "Clients fidèles", "L'atelier inspire confiance et les clients patientent plus longtemps.", {"patience": 5.0}, "+5 s de patience clients"),
			_renovation_milestone("reno_100", 100, "Atelier de référence", "Tout le complexe est rénové : chaque réparation rapporte plus.", {"payout": 0.10}, "+10 % de recette nette des réparations"),
		],
		"shop_tasks": [
			{
				"level": 0, "shop_id": "shop_garage", "title": "Niveau 1 · Garage",
				"desc": "Remettre le garage en état : premiers clients et premiers revenus.",
				"tasks": [
					_renovation_shop_task("shop_level_1", "shop_level", 0, "Atteindre le Garage"),
					_renovation_shop_task("repairs_5", "repairs", 5, "Réparer 5 appareils"),
					_renovation_shop_task("reputation_50", "reputation", 50.0, "Atteindre 50 de réputation"),
				],
			},
			{
				"level": 1, "shop_id": "shop_small_workshop", "title": "Niveau 2 · Petit Atelier",
				"desc": "Agrandir l'équipe et ouvrir l'Accueil pour installer la première vitrine.",
				"tasks": [
					_renovation_shop_task("shop_level_2", "shop_level", 1, "Atteindre le Petit Atelier"),
					_renovation_shop_task("hire_tech_1", "technicians", 1, "Embaucher 1 technicien"),
					_renovation_shop_task("repairs_15", "repairs", 15, "Réparer 15 appareils"),
				],
			},
			{
				"level": 2, "shop_id": "shop_modern_workshop", "title": "Niveau 3 · Atelier Moderne",
				"desc": "Structurer l'accueil, le stockage et le diagnostic.",
				"tasks": [
					_renovation_shop_task("shop_level_3", "shop_level", 2, "Atteindre l'Atelier Moderne"),
					_renovation_shop_task("hire_cashier_1", "cashiers", 1, "Embaucher 1 caissier"),
					_renovation_shop_task("training_diagnostic", "training", "training_diagnostic", "Valider la Formation Diagnostic"),
				],
			},
			{
				"level": 3, "shop_id": "shop_big_workshop", "title": "Niveau 4 · Grand Atelier",
				"desc": "Professionnaliser la caisse et les contrats pour grandir.",
				"tasks": [
					_renovation_shop_task("shop_level_4", "shop_level", 3, "Atteindre le Grand Atelier"),
					_renovation_shop_task("cash_desk_1", "cash_desk", 1, "Passer à la Caisse Moderne"),
					_renovation_shop_task("contracts_1", "contracts", 1, "Terminer 1 contrat"),
				],
			},
			{
				"level": 4, "shop_id": "shop_repair_center", "title": "Niveau 5 · Centre de Réparation",
				"desc": "Étendre le parc d'établis et le bureau pour changer d'envergure.",
				"tasks": [
					_renovation_shop_task("shop_level_5", "shop_level", 4, "Atteindre le Centre de Réparation"),
					_renovation_shop_task("benches_4", "benches", 4, "Posséder 4 établis"),
					_renovation_shop_task("reputation_500", "reputation", 500.0, "Atteindre 500 de réputation"),
				],
			},
			{
				"level": 5, "shop_id": "shop_national_center", "title": "Niveau 6 · Centre National",
				"desc": "Ouvrir la Salle d'exposition et multiplier les contrats.",
				"tasks": [
					_renovation_shop_task("shop_level_6", "shop_level", 5, "Atteindre le Centre National"),
					_renovation_shop_task("benches_8", "benches", 8, "Posséder 8 établis"),
					_renovation_shop_task("contracts_4", "contracts", 4, "Terminer 4 contrats"),
				],
			},
			{
				"level": 6, "shop_id": "shop_headquarters", "title": "Niveau 7 · Siège Social",
				"desc": "Finir le complexe avec la Salle de pause et les 12 établis.",
				"tasks": [
					_renovation_shop_task("shop_level_7", "shop_level", 6, "Atteindre le Siège Social"),
					_renovation_shop_task("benches_12", "benches", 12, "Posséder 12 établis"),
					_renovation_shop_task("reputation_1500", "reputation", 1500.0, "Atteindre 1 500 de réputation"),
				],
			},
		],
	}

static func _reception_needs() -> Dictionary:
	## Besoins exprimés par les clients en attente dès que l'Accueil est ouvert.
	## Chaque besoin est satisfait par un équipement de l'Accueil installé.
	return {
		"rules": {
			"patience_mult_satisfied": 0.75,
			"patience_mult_unmet": 1.15,
			"satisfaction_bonus": 0.08,
			"satisfaction_penalty": 0.05,
		},
		"needs": [
			{"id": "welcome", "name": "Accueil", "desc": "Un comptoir pour se présenter et être orienté.", "equipment": "reception_counter", "equipment_name": "Comptoir d'accueil"},
			{"id": "seat", "name": "Confort", "desc": "Une place confortable pour attendre.", "equipment": "reception_seats", "equipment_name": "Zone d'attente"},
			{"id": "fast", "name": "Rapidité", "desc": "Une caisse organisée pour une prise en charge rapide.", "equipment": "reception_register", "equipment_name": "Caisse"},
			{"id": "ambiance", "name": "Ambiance", "desc": "Une décoration chaleureuse pour patienter sereinement.", "equipment": "reception_decor", "equipment_name": "Décoration d'accueil"},
		],
	}

static func _parts_policy() -> Dictionary:
	## Politique qualité des pièces (Réserve) : trois profils qui modifient le coût des
	## pièces, la qualité de réparation, le seuil de garantie et la satisfaction client.
	## Le profil Standard est neutre et sert de référence aux calculs existants.
	return {
		"default": "standard",
		"room_id": "storage",
		"base_warranty_threshold": 3.4,
		"profiles": [
			{
				"id": "economy",
				"name": "Économique",
				"description": "Pièces compatibles à bas coût, moins durables.",
				"cost_mult": 0.70,
				"quality_delta": -0.08,
				"warranty_threshold_delta": 0.30,
				"satisfaction_delta": -0.06,
			},
			{
				"id": "standard",
				"name": "Standard",
				"description": "Pièces d'origine équivalentes, équilibre coût et fiabilité.",
				"cost_mult": 1.00,
				"quality_delta": 0.0,
				"warranty_threshold_delta": 0.0,
				"satisfaction_delta": 0.0,
			},
			{
				"id": "premium",
				"name": "Premium",
				"description": "Pièces constructeur haut de gamme, plus chères mais fiables.",
				"cost_mult": 1.40,
				"quality_delta": 0.12,
				"warranty_threshold_delta": -0.30,
				"satisfaction_delta": 0.08,
			},
		],
	}

static func _local_missions() -> Dictionary:
	## Missions locales variées : une pioche de cartes remplace l'objectif unique.
	## Cinq types : réparations, catégorie, note minimale, série sans garantie et
	## équipement. Chaque mission réussie donne sa récompense ; toutes les 3
	## réussites, un bonus global est crédité.
	## Les montants et durées sont des données ; le moteur les lit ici.
	return {
		"starter_id": "mission_starter_repairs",
		"successes_per_bonus": 3,
		"bonus_money": 300.0,
		"bonus_rep": 40.0,
		"bonus_xp": 50,
		"type_labels": {
			"repairs": "RÉPARATIONS",
			"category": "CATÉGORIE",
			"min_rating": "NOTE MINIMALE",
			"no_warranty_streak": "SÉRIE SANS GARANTIE",
			"equipment": "ÉQUIPEMENT",
		},
		"templates": [
			{
				"id": "mission_starter_repairs",
				"type": "repairs",
				"title": "Réparer 5 appareils",
				"description": "Terminez 5 réparations pour lancer l'activité.",
				"target": 5,
				"money": 150.0,
				"rep": 20.0,
				"xp": 0,
				"duration": 300.0,
			},
			{
				"id": "mission_repairs_6",
				"type": "repairs",
				"title": "Réparer 6 appareils",
				"description": "Terminez 6 réparations, tous appareils confondus.",
				"target": 6,
				"money": 180.0,
				"rep": 24.0,
				"xp": 0,
				"duration": 300.0,
			},
			{
				"id": "mission_category_smartphone",
				"type": "category",
				"category": "Smartphone",
				"title": "Réparer 3 smartphones",
				"description": "Terminez 3 réparations de catégorie Smartphone.",
				"target": 3,
				"money": 170.0,
				"rep": 22.0,
				"xp": 0,
				"duration": 300.0,
			},
			{
				"id": "mission_category_tablette",
				"type": "category",
				"category": "Tablette",
				"title": "Réparer 3 tablettes",
				"description": "Terminez 3 réparations de catégorie Tablette.",
				"target": 3,
				"money": 170.0,
				"rep": 22.0,
				"xp": 0,
				"duration": 300.0,
			},
			{
				"id": "mission_category_console",
				"type": "category",
				"category": "Console",
				"title": "Réparer 3 consoles",
				"description": "Terminez 3 réparations de catégorie Console.",
				"target": 3,
				"money": 170.0,
				"rep": 22.0,
				"xp": 0,
				"duration": 300.0,
			},
			{
				"id": "mission_rating_4",
				"type": "min_rating",
				"min_rating": 4.0,
				"title": "Obtenir 2 avis ≥ 4,0/5",
				"description": "Obtenez 2 avis clients d'au moins 4,0/5.",
				"target": 2,
				"money": 180.0,
				"rep": 25.0,
				"xp": 0,
				"duration": 360.0,
			},
			{
				"id": "mission_rating_42_1",
				"type": "min_rating",
				"min_rating": 4.2,
				"title": "Obtenir 1 avis ≥ 4,2/5",
				"description": "Obtenez 1 avis client d'au moins 4,2/5.",
				"target": 1,
				"money": 160.0,
				"rep": 20.0,
				"xp": 0,
				"duration": 300.0,
			},
			{
				"id": "mission_streak_3",
				"type": "no_warranty_streak",
				"title": "3 réparations sans garantie",
				"description": "Enchaînez 3 réparations sans déclencher de retour sous garantie.",
				"target": 3,
				"money": 180.0,
				"rep": 25.0,
				"xp": 0,
				"duration": 360.0,
			},
			{
				"id": "mission_streak_4",
				"type": "no_warranty_streak",
				"title": "4 réparations sans garantie",
				"description": "Enchaînez 4 réparations sans déclencher de retour sous garantie.",
				"target": 4,
				"money": 200.0,
				"rep": 28.0,
				"xp": 0,
				"duration": 420.0,
			},
			{
				"id": "mission_equipment_1",
				"type": "equipment",
				"title": "Installer 1 équipement",
				"description": "Installez 1 équipement dans une pièce débloquée.",
				"target": 1,
				"money": 160.0,
				"rep": 22.0,
				"xp": 0,
				"duration": 600.0,
			},
			{
				"id": "mission_equipment_2",
				"type": "equipment",
				"title": "Installer 2 équipements",
				"description": "Installez 2 équipements dans vos pièces débloquées.",
				"target": 2,
				"money": 200.0,
				"rep": 26.0,
				"xp": 0,
				"duration": 600.0,
			},
		],
	}

static func _quality_controls() -> Dictionary:
	## Contrôles qualité inspirés des Ordres de Prison Empire Tycoon : un seul
	## contrôle actif à la fois, objectifs sur les avis, les garanties et les
	## clients perdus, récompense en argent/réputation/XP et label permanent.
	## Les contrôles se débloquent dans l'ordre par leurs labels.
	## Objectifs : mode « at_least » (compteur à atteindre) ou « at_most »
	## (plafond à ne pas dépasser, un dépassement fait échouer le contrôle).
	## Pour les avis, `min_rating` > 0 ne compte que les avis à partir de cette note.
	return {
		"controls": [
			{
				"id": "quality_welcome",
				"name": "Contrôle Accueil",
				"icon": "people",
				"description": "Vérifiez la qualité de l'accueil : avis, garanties et clients perdus.",
				"label_id": "label_welcome",
				"label_name": "Label Accueil Soigné",
				"requires": "",
				"money": 200.0,
				"rep": 25.0,
				"xp": 20,
				"objectives": [
					{"metric": "reviews", "mode": "at_least", "target": 3, "min_rating": 0.0, "label": "Avis clients"},
					{"metric": "warranties", "mode": "at_most", "target": 0, "label": "Garanties"},
					{"metric": "lost_customers", "mode": "at_most", "target": 0, "label": "Clients perdus"},
				],
			},
			{
				"id": "quality_reliability",
				"name": "Contrôle Fiabilité",
				"icon": "star",
				"description": "Confirmez la fiabilité de l'atelier : avis exigeants, zéro garantie et zéro client perdu.",
				"label_id": "label_reliability",
				"label_name": "Label Fiabilité Certifiée",
				"requires": "quality_welcome",
				"money": 320.0,
				"rep": 35.0,
				"xp": 30,
				"objectives": [
					{"metric": "reviews", "mode": "at_least", "target": 2, "min_rating": 4.2, "label": "Avis ≥ 4,2/5"},
					{"metric": "warranties", "mode": "at_most", "target": 0, "label": "Garanties"},
					{"metric": "lost_customers", "mode": "at_most", "target": 0, "label": "Clients perdus"},
				],
			},
			{
				"id": "quality_excellence",
				"name": "Contrôle Excellence",
				"icon": "level",
				"description": "Exigez le meilleur de l'atelier : quatre avis exigeants, zéro garantie et zéro client perdu.",
				"label_id": "label_excellence",
				"label_name": "Label Excellence Atelier",
				"requires": "quality_reliability",
				"money": 500.0,
				"rep": 55.0,
				"xp": 45,
				"objectives": [
					{"metric": "reviews", "mode": "at_least", "target": 4, "min_rating": 4.2, "label": "Avis ≥ 4,2/5"},
					{"metric": "warranties", "mode": "at_most", "target": 0, "label": "Garanties"},
					{"metric": "lost_customers", "mode": "at_most", "target": 0, "label": "Clients perdus"},
				],
			},
		],
	}

static func _repair_pass() -> Dictionary:
	## Passe de réparation gratuite (inspirée du Pass de réforme de Prison Empire Tycoon) :
	## 7 jours, 15 paliers de 100 points chacun, récompenses en argent, réputation et XP.
	## Aucun étage payant, aucune gemme.
	return {
		"duration_days": 7,
		"points_per_repair": 10,
		"satisfied_bonus": 5,
		"satisfied_threshold": 0.70,
		"offline_points_per_repair": 5,
		"offline_points_cap": 300,
		"tiers": [
			{"id": "pass_tier_1", "tier": 1, "points": 100, "money": 40.0, "rep": 2.0, "xp": 10},
			{"id": "pass_tier_2", "tier": 2, "points": 200, "money": 50.0, "rep": 2.0, "xp": 10},
			{"id": "pass_tier_3", "tier": 3, "points": 300, "money": 60.0, "rep": 3.0, "xp": 10},
			{"id": "pass_tier_4", "tier": 4, "points": 400, "money": 70.0, "rep": 3.0, "xp": 15},
			{"id": "pass_tier_5", "tier": 5, "points": 500, "money": 80.0, "rep": 4.0, "xp": 15},
			{"id": "pass_tier_6", "tier": 6, "points": 600, "money": 100.0, "rep": 4.0, "xp": 15},
			{"id": "pass_tier_7", "tier": 7, "points": 700, "money": 120.0, "rep": 5.0, "xp": 20},
			{"id": "pass_tier_8", "tier": 8, "points": 800, "money": 140.0, "rep": 5.0, "xp": 20},
			{"id": "pass_tier_9", "tier": 9, "points": 900, "money": 160.0, "rep": 6.0, "xp": 20},
			{"id": "pass_tier_10", "tier": 10, "points": 1000, "money": 180.0, "rep": 6.0, "xp": 25},
			{"id": "pass_tier_11", "tier": 11, "points": 1100, "money": 220.0, "rep": 8.0, "xp": 25},
			{"id": "pass_tier_12", "tier": 12, "points": 1200, "money": 260.0, "rep": 8.0, "xp": 25},
			{"id": "pass_tier_13", "tier": 13, "points": 1300, "money": 300.0, "rep": 10.0, "xp": 30},
			{"id": "pass_tier_14", "tier": 14, "points": 1400, "money": 360.0, "rep": 12.0, "xp": 30},
			{"id": "pass_tier_15", "tier": 15, "points": 1500, "money": 500.0, "rep": 15.0, "xp": 50},
		],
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
		"storage_inventory": {"speed": 0.03},
		"reception_counter": {"seats": 1},
		"reception_seats": {"seats": 2},
		"reception_register": {"reception_speed": 0.10},
		"reception_decor": {"instant_rep": 20.0, "satisfaction": 0.02},
		"lab_diagnostic": {"quality": 0.15},
		"lab_oscilloscope": {"speed": 0.10},
		"lab_cleanroom": {"quality": 0.10},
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
		"showcase_pedestal": {"instant_rep": 50.0},
		"showcase_lighting": {"satisfaction": 0.05},
		"showcase_plants": {"instant_rep": 80.0},
	}

# ───────────────────────────── Points du monde ─────────────────────────────

static func seat_points() -> Array:
	var points: Array = []
	for i in 7:
		points.append(Vector3(-5.82, 0.0, -2.5 + i * 0.85))
	var top_x := [-4.8, -3.5, -2.2, -0.9, 0.4]
	for x in top_x:
		points.append(Vector3(x, 0.0, 3.24))
	return points

static func seat_chairs() -> Array:
	## Retourne {pos, facing} pour construire les chaises.
	var chairs: Array = []
	for i in 7:
		chairs.append({"pos": Vector3(-6.25, 0.0, -2.5 + i * 0.85), "facing": "east"})
	for x in [-4.8, -3.5, -2.2, -0.9, 0.4]:
		chairs.append({"pos": Vector3(x, 0.0, 3.62), "facing": "south"})
	return chairs

static func queue_points() -> Array:
	return [
		Vector3(1.18, 0.0, -3.44), Vector3(-1.18, 0.0, -3.44),
		Vector3(2.28, 0.0, -3.44), Vector3(-2.28, 0.0, -3.44),
		Vector3(3.38, 0.0, -3.44), Vector3(-3.38, 0.0, -3.44),
	]

static func cashier_stand_point(index: int) -> Vector3:
	return Vector3(-0.84 + index * 0.84, 0.0, -1.58)

static func tech_counter_point(index: int) -> Vector3:
	return Vector3(-min(index, 2) * 0.8, 0.0, -1.66)

static func bench_work_point(slot_pos: Vector2) -> Vector3:
	return Vector3(slot_pos.x, 0.0, slot_pos.y - 0.72)
