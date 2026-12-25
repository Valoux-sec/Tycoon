extends "res://scripts/world_exterior.gd"
## Mobilier, comptoirs et objets de pièce.

# ───────────────────────────── Mobilier et comptoirs ─────────────────────────────

func _create_shop_counter(sc: Vector3, color: Color, desk_level: int = 0) -> Node3D:
	## Comptoir d'accueil sur mesure : caisson laqué à panneaux, plan bois, cloche et bandeau lumineux.
	## La caisse améliorée ajoute un écran et une vitre à cadre doré (niveau 2), puis un second
	## écran et une grande arche dorée (niveau 3) qui dépasse la cloison de la coque Accueil (1,67 m).
	var root := Node3D.new()
	root.name = "ShopCounter"
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	var w := 1.78 * clampf(sc.x, 1.0, 1.5)
	var d := 0.62
	root.set_meta("counter_w", w)
	root.set_meta("counter_d", d)
	PropFactory.box(root, Vector3(w + 0.10, 0.12, d), Vector3(0, 0.06, 0), COL_NAVY)
	PropFactory.box(root, Vector3(w, 0.74, d - 0.10), Vector3(0, 0.49, 0), color)
	for i in 4:
		var px := -w * 0.5 + (float(i) + 0.5) * w / 4.0
		PropFactory.box(root, Vector3(w / 4.0 - 0.10, 0.56, 0.03), Vector3(px, 0.49, -(d - 0.10) * 0.5 - 0.015), color.lightened(0.12))
		PropFactory.box(root, Vector3(w / 4.0 - 0.18, 0.035, 0.035), Vector3(px, 0.63, -(d - 0.10) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(w + 0.14, 0.08, d + 0.14), Vector3(0, 0.90, 0), Color(0.76, 0.54, 0.32))
	PropFactory.box(root, Vector3(w + 0.16, 0.035, 0.07), Vector3(0, 0.95, -(d + 0.14) * 0.5), COL_NAVY.lightened(0.12))
	PropFactory.box(root, Vector3(w * 0.94, 0.04, 0.035), Vector3(0, 0.80, -(d - 0.10) * 0.5 - 0.03), Color.WHITE, Vector3.ZERO, PropFactory.mat(color.lightened(0.5), 1.5))
	# Cloche de réception, sous-main et chevalet
	PropFactory.cyl(root, 0.12, 0.14, 0.03, Vector3(-w * 0.28, 0.955, 0.04), COL_GOLD, Vector3.ZERO, null, 16)
	PropFactory.sphere(root, 0.075, Vector3(-w * 0.28, 1.02, 0.04), COL_GOLD, Vector3(1.0, 0.85, 1.0), PropFactory.mat(COL_GOLD, 0.7))
	PropFactory.box(root, Vector3(0.44, 0.015, 0.30), Vector3(w * 0.24, 0.947, 0.02), Color(0.86, 0.88, 0.92))
	PropFactory.box(root, Vector3(0.26, 0.02, 0.035), Vector3(w * 0.24, 0.985, -0.10), COL_GOLD, Vector3(-18, 0, 0))
	var gold_bright := PropFactory.mat(Color(0.92, 0.62, 0.16), 0.12, 0.36, 0.50)
	var led_bright := PropFactory.mat(Color(0.30, 0.78, 0.96), 1.6)
	if desk_level >= 1:
		# Caisse Moderne : second écran de caisse, vitre de protection à cadre doré, galon et liseré.
		_add_counter_screen(root, Vector3(w * 0.40, 0.94, 0.06), color)
		PropFactory.box(root, Vector3(w + 0.15, 0.032, 0.032), Vector3(0, 0.952, -(d + 0.14) * 0.5 - 0.018), COL_GOLD, Vector3.ZERO, PropFactory.mat(COL_GOLD, 0.4, 0.3, 0.7), "UpgradeCounterTopTrim")
		PropFactory.box(root, Vector3(w * 0.90, 0.022, 0.016), Vector3(0, 0.86, -(d + 0.14) * 0.5 - 0.035), color.lightened(0.45), Vector3.ZERO, PropFactory.mat(color.lightened(0.45), 1.8), "UpgradeCounterLed")
		var glass := PropFactory.unique_mat(Color(0.74, 0.90, 1.0, 0.22), 0.0, 0.08)
		PropFactory.box(root, Vector3(w * 0.52, 0.36, 0.025), Vector3(0, 1.14, -0.20), Color.WHITE, Vector3.ZERO, glass, "UpgradeCounterGlass")
		for sx in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.05, 0.50, 0.05), Vector3(float(sx) * w * 0.27, 1.19, -0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterGlassPost")
		PropFactory.box(root, Vector3(w * 0.56, 0.05, 0.06), Vector3(0, 1.45, -0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterGlassBeam")
		PropFactory.box(root, Vector3(w * 0.50, 0.025, 0.03), Vector3(0, 1.415, -0.205), color.lightened(0.45), Vector3.ZERO, led_bright, "UpgradeCounterGlassLed")
		for sx in [-1.0, 1.0]:
			PropFactory.sphere(root, 0.05, Vector3(float(sx) * w * 0.27, 1.50, -0.20), COL_GOLD.lightened(0.15), Vector3.ONE, PropFactory.mat(COL_GOLD, 1.3), "UpgradeCounterGlassFinial")
	if desk_level >= 2:
		# Caisse Haute Performance : deuxième écran et grande arche dorée lumineuse.
		# L'arche monte à ~3,3 m (plus haut que la cloison de 1,67 m de la coque Accueil) pour rester
		# lisible à la caméra par défaut.
		_add_counter_screen(root, Vector3(-w * 0.40, 0.94, 0.06), color)
		var arch_x := w * 0.5 + 0.11
		for sx in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.13, 1.27, 0.13), Vector3(float(sx) * arch_x, 1.575, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchPost")
			PropFactory.box(root, Vector3(0.22, 0.09, 0.22), Vector3(float(sx) * arch_x, 0.985, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchBase")
			PropFactory.sphere(root, 0.085, Vector3(float(sx) * 1.24, 2.43, 0.0), Color(0.35, 0.80, 0.98), Vector3.ONE, PropFactory.mat(Color(0.35, 0.80, 0.98), 1.5), "UpgradeCounterArchLight")
		PropFactory.box(root, Vector3(w + 0.48, 0.18, 0.18), Vector3(0, 2.30, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchBeam")
		PropFactory.box(root, Vector3(w + 0.10, 0.055, 0.045), Vector3(0, 2.20, -0.095), Color(0.25, 0.74, 0.94), Vector3.ZERO, led_bright, "UpgradeCounterArchLed")
		PropFactory.box(root, Vector3(0.075, 0.24, 0.075), Vector3(0, 2.50, -0.03), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchStem")
		_add_sign_star(root, 0.0, 2.78, -0.03, 0.20, PropFactory.mat(Color(0.92, 0.68, 0.24), 0.8, 0.36, 0.50))
	return root

func _add_counter_screen(root: Node3D, pos: Vector3, color: Color) -> void:
	## Petit écran de caisse orienté vers la façade (-Z) : socle, mât, cadre sombre, dalle lumineuse.
	var dark := Color(0.08, 0.10, 0.13)
	PropFactory.box(root, Vector3(0.32, 0.05, 0.24), pos + Vector3(0, 0.025, 0), dark)
	PropFactory.box(root, Vector3(0.12, 0.14, 0.10), pos + Vector3(0, 0.12, -0.01), dark)
	PropFactory.box(root, Vector3(0.44, 0.30, 0.05), pos + Vector3(0, 0.30, 0.02), dark, Vector3(-8, 0, 0))
	PropFactory.box(root, Vector3(0.37, 0.23, 0.014), pos + Vector3(0, 0.30, -0.012), color.lightened(0.30), Vector3(-8, 0, 0), PropFactory.mat(color.lightened(0.30), 1.8))

func _create_office_desk() -> Node3D:
	## Bureau administratif : plateau bois, caissons laqués, tiroirs à poignées dorées.
	var root := Node3D.new()
	root.name = "OfficeDesk"
	var w := 1.88
	var d := 0.92
	var body := COL_NAVY.lightened(0.06)
	PropFactory.box(root, Vector3(w, 0.07, d), Vector3(0, 0.78, 0), Color(0.68, 0.46, 0.27))
	PropFactory.box(root, Vector3(w + 0.08, 0.04, d + 0.08), Vector3(0, 0.835, 0), Color(0.78, 0.56, 0.34))
	PropFactory.box(root, Vector3(0.46, 0.72, d - 0.14), Vector3(-w * 0.5 + 0.29, 0.38, 0), body)
	for i in 3:
		var ty := 0.21 + float(i) * 0.225
		PropFactory.box(root, Vector3(0.40, 0.19, 0.03), Vector3(-w * 0.5 + 0.29, ty, -(d - 0.14) * 0.5 - 0.015), body.lightened(0.10))
		PropFactory.box(root, Vector3(0.14, 0.025, 0.035), Vector3(-w * 0.5 + 0.29, ty, -(d - 0.14) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(0.46, 0.72, d - 0.14), Vector3(w * 0.5 - 0.29, 0.38, 0), body)
	PropFactory.box(root, Vector3(0.40, 0.64, 0.03), Vector3(w * 0.5 - 0.29, 0.38, -(d - 0.14) * 0.5 - 0.015), body.lightened(0.10))
	PropFactory.box(root, Vector3(0.025, 0.16, 0.035), Vector3(w * 0.5 - 0.42, 0.40, -(d - 0.14) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(w - 0.94, 0.56, 0.05), Vector3(0, 0.47, 0.26), body.darkened(0.05))
	PropFactory.box(root, Vector3(w - 0.94, 0.16, 0.04), Vector3(0, 0.60, 0.20), body.lightened(0.10))
	PropFactory.box(root, Vector3(0.16, 0.025, 0.04), Vector3(0, 0.60, 0.17), COL_GOLD)
	# Sous-main, chemises et lampe de bureau
	PropFactory.box(root, Vector3(0.48, 0.012, 0.34), Vector3(0.28, 0.862, 0.04), Color(0.16, 0.20, 0.27), Vector3(0, -6, 0))
	PropFactory.box(root, Vector3(0.30, 0.014, 0.40), Vector3(0.24, 0.872, 0.04), Color(0.94, 0.94, 0.90), Vector3(0, 10, 0))
	PropFactory.cyl(root, 0.06, 0.075, 0.03, Vector3(-0.62, 0.872, -0.18), COL_GOLD, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.02, 0.02, 0.30, Vector3(-0.62, 1.02, -0.18), COL_GOLD, Vector3.ZERO, null, 8)
	PropFactory.sphere(root, 0.09, Vector3(-0.56, 1.18, -0.14), Color(1.0, 0.9, 0.68), Vector3(1.0, 0.8, 1.0), PropFactory.mat(Color(1.0, 0.86, 0.55), 1.3))
	return root

func _create_showcase_pedestal(sc: Vector3) -> Node3D:
	## Présentoir de la Salle d'exposition : modèle généré avec Sculta (source dans sculpta/,
	## GLB dans assets/sculpta/), repli procédural (socle laqué, vitrine, appareil vedette).
	var root := Node3D.new()
	root.name = "ShowcasePedestal"
	var k := clampf(sc.x, 1.0, 1.25)
	var sculpted := SC.fitted("showcase_pedestal", 1.24 * k, 0.84 * k, 1.68 * k, 180.0)
	if sculpted != null:
		root.add_child(sculpted)
		return root
	var w := 1.02 * k
	PropFactory.box(root, Vector3(w + 0.22, 0.14, w * 0.82), Vector3(0, 0.07, 0), COL_NAVY)
	PropFactory.box(root, Vector3(w, 0.72, w * 0.70), Vector3(0, 0.50, 0), Color(0.86, 0.88, 0.92))
	PropFactory.box(root, Vector3(w * 0.72, 0.34, 0.03), Vector3(0, 0.52, -w * 0.36), COL_GOLD)
	PropFactory.box(root, Vector3(w + 0.20, 0.10, w * 0.80), Vector3(0, 0.91, 0), COL_NAVY.lightened(0.08))
	var glass := PropFactory.unique_mat(Color(0.72, 0.88, 0.98, 0.26), 0.0, 0.1)
	PropFactory.box(root, Vector3(w * 0.82, 0.62, w * 0.58), Vector3(0, 1.28, 0), Color.WHITE, Vector3.ZERO, glass)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.045, 0.64, 0.045), Vector3(sx * w * 0.41, 1.28, sz * w * 0.29), COL_GOLD)
	PropFactory.box(root, Vector3(w * 0.86, 0.045, w * 0.62), Vector3(0, 1.61, 0), COL_GOLD)
	PropFactory.box(root, Vector3(0.22, 0.04, 0.36), Vector3(0, 0.99, 0), Color(0.14, 0.17, 0.22))
	PropFactory.box(root, Vector3(0.18, 0.013, 0.31), Vector3(0, 1.016, 0), Color(0.36, 0.82, 0.95), Vector3.ZERO, PropFactory.mat(Color(0.36, 0.82, 0.95), 1.0))
	PropFactory.cyl(root, 0.07, 0.07, 0.03, Vector3(0, 1.64, 0), Color.WHITE, Vector3.ZERO, PropFactory.mat(Color(1.0, 0.86, 0.5), 1.6), 14)
	return root

func _make_kenney_workstation(parent: Node3D, color: Color, sc: Vector3, with_tower: bool = false) -> bool:
	## Poste informatique sobre : bureau, écran et clavier Kenney (aucun APK), tour discrète.
	var k := clampf(sc.x, 0.90, 1.15)
	var wdesk := KN.fitted("furniture", "desk", 1.36 * k, 0.68 * k, 0.86, 180.0)
	if wdesk == null:
		return false
	parent.add_child(wdesk)
	var screen := KN.fitted("furniture", "computerScreen", 0.68 * k, 0.14, 0.46, 180.0)
	if screen != null:
		screen.position = Vector3(0.0, 0.62, 0.08)
		parent.add_child(screen)
	var keyboard := KN.fitted("furniture", "computerKeyboard", 0.50 * k, 0.22, 0.06, 180.0)
	if keyboard != null:
		keyboard.position = Vector3(0.0, 0.625, -0.09)
		parent.add_child(keyboard)
	if with_tower:
		PropFactory.box(parent, Vector3(0.22, 0.44, 0.36), Vector3(0.84 * k, 0.22, 0.10), Color(0.18, 0.21, 0.25), Vector3.ZERO, null, "WorkstationTower")
		PropFactory.box(parent, Vector3(0.012, 0.24, 0.10), Vector3(0.84 * k - 0.116, 0.27, 0.10), color.lightened(0.18), Vector3.ZERO, PropFactory.mat(color.lightened(0.18), 0.9, 0.35), "WorkstationTowerLed")
	return true

func _make_procedural_sofa(parent: Node3D, color: Color) -> void:
	var wood := Color(0.32, 0.24, 0.17)
	var fabric := color.lightened(0.08)
	PropFactory.box(parent, Vector3(2.0, 0.28, 0.86), Vector3(0, 0.26, 0), wood, Vector3.ZERO, null, "SofaBase")
	PropFactory.box(parent, Vector3(1.84, 0.20, 0.78), Vector3(0, 0.49, -0.04), fabric, Vector3.ZERO, null, "SofaSeat")
	PropFactory.box(parent, Vector3(1.92, 0.55, 0.20), Vector3(0, 0.78, 0.36), fabric.darkened(0.08), Vector3.ZERO, null, "SofaBack")
	for sx in [-0.98, 0.98]:
		PropFactory.box(parent, Vector3(0.18, 0.56, 0.86), Vector3(float(sx), 0.56, 0.0), fabric.darkened(0.04), Vector3.ZERO, null, "SofaArm")
	for i in 2:
		PropFactory.box(parent, Vector3(0.82, 0.10, 0.62), Vector3(-0.43 + float(i) * 0.86, 0.62, -0.08), fabric.lightened(0.10), Vector3.ZERO, null, "SofaCushion")

func _make_microscope(parent: Node3D, color: Color, sc: Vector3) -> void:
	var metal := Color(0.24, 0.27, 0.31)
	var holder := Node3D.new()
	holder.name = "PremiumMicroscope"
	holder.scale = Vector3.ONE * clampf(sc.x, 1.0, 1.20)
	parent.add_child(holder)
	PropFactory.box(holder, Vector3(0.62, 0.10, 0.54), Vector3(0, 0.05, 0), metal, Vector3.ZERO, null, "MicroscopeBase")
	PropFactory.box(holder, Vector3(0.16, 0.72, 0.18), Vector3(0.16, 0.46, 0.10), color.darkened(0.25), Vector3.ZERO, null, "MicroscopeColumn")
	PropFactory.box(holder, Vector3(0.48, 0.08, 0.40), Vector3(-0.02, 0.38, -0.04), Color(0.50, 0.54, 0.58), Vector3.ZERO, null, "MicroscopeStage")
	PropFactory.box(holder, Vector3(0.26, 0.22, 0.26), Vector3(-0.04, 0.70, -0.06), color.lightened(0.10), Vector3.ZERO, null, "MicroscopeHead")
	PropFactory.cyl(holder, 0.055, 0.075, 0.30, Vector3(-0.04, 0.93, -0.06), metal, Vector3.ZERO, null, 12, "MicroscopeTube")
	PropFactory.cyl(holder, 0.065, 0.065, 0.05, Vector3(-0.04, 1.08, -0.06), Color(0.14, 0.16, 0.20), Vector3.ZERO, null, 12, "MicroscopeEyepiece")
	PropFactory.cyl(holder, 0.085, 0.085, 0.035, Vector3(-0.04, 0.60, -0.06), color.lightened(0.25), Vector3.ZERO, PropFactory.mat(color.lightened(0.25), 0.9, 0.35), 12, "MicroscopeLensLight")
	PropFactory.box(holder, Vector3(0.20, 0.04, 0.16), Vector3(0.10, 0.26, -0.02), Color(0.30, 0.34, 0.38), Vector3.ZERO, null, "MicroscopeKnob")

func _make_lab_machine(parent: Node3D, color: Color, diagnostic: bool, sc: Vector3) -> void:
	var holder := Node3D.new()
	holder.name = "LabDiagnosticMachine" if diagnostic else "LabMachine"
	holder.scale = Vector3.ONE * (0.82 if diagnostic else 0.90) * lerpf(1.0, clampf(sc.x, 0.95, 1.12), 0.35)
	parent.add_child(holder)
	var shell := Color(0.74, 0.78, 0.80)
	var dark := Color(0.20, 0.23, 0.27)
	PropFactory.box(holder, Vector3(1.02, 1.34, 0.86), Vector3(0, 0.67, 0), shell, Vector3.ZERO, null, "Cabinet")
	PropFactory.box(holder, Vector3(1.06, 0.10, 0.90), Vector3(0, 1.39, 0), dark, Vector3.ZERO, null, "Top")
	PropFactory.box(holder, Vector3(0.92, 0.16, 0.86), Vector3(0, 0.08, 0), dark.lightened(0.10), Vector3.ZERO, null, "Plinth")
	PropFactory.box(holder, Vector3(0.58, 0.36, 0.035), Vector3(-0.12, 0.96, -0.445), Color(0.10, 0.13, 0.16), Vector3.ZERO, null, "ScreenFrame")
	PropFactory.box(holder, Vector3(0.50, 0.28, 0.02), Vector3(-0.12, 0.96, -0.47), color.lightened(0.15), Vector3.ZERO, PropFactory.mat(color.lightened(0.15), 1.1, 0.3), "Screen")
	for i in 3:
		PropFactory.cyl(holder, 0.045, 0.045, 0.04, Vector3(0.32, 1.16 - float(i) * 0.16, -0.445), Color(0.24, 0.26, 0.30).lerp(color, 0.25 * float(i)), Vector3(90, 0, 0), null, 10, "Dial_%d" % i)
	for i in 4:
		PropFactory.box(holder, Vector3(0.10, 0.045, 0.03), Vector3(-0.32 + float(i) * 0.15, 0.46, -0.445), [Color(0.45, 0.68, 0.65), Color(0.78, 0.64, 0.42), Color(0.56, 0.62, 0.70), Color(0.75, 0.50, 0.45)][i], Vector3.ZERO, null, "Button_%d" % i)
	if diagnostic:
		PropFactory.cyl(holder, 0.055, 0.055, 0.50, Vector3(0.24, 1.69, 0.0), dark, Vector3.ZERO, null, 10, "SensorMast")
		PropFactory.sphere(holder, 0.09, Vector3(0.24, 1.96, 0.0), color.lightened(0.25), Vector3.ONE, PropFactory.mat(color.lightened(0.25), 1.2, 0.35), "SensorHead")
	else:
		PropFactory.box(holder, Vector3(0.38, 0.30, 0.30), Vector3(0.0, 1.59, 0.0), color.darkened(0.25), Vector3.ZERO, null, "TopModule")
		PropFactory.box(holder, Vector3(0.16, 0.035, 0.03), Vector3(-0.65, 0.95, -0.30), color.lightened(0.20), Vector3.ZERO, PropFactory.mat(color.lightened(0.20), 0.9, 0.35), "StatusLed")

func _create_room_item_base(item: Dictionary) -> Node3D:
	## Mobilier acheté : priorité Sculta puis Kenney (Furniture Kit), repli procédural.
	## Aucun modèle 3D APK n'est chargé ici.
	var type := str(item.type)
	var id := str(item.id)
	var color: Color = item.color
	var sc: Vector3 = item.scale
	var root := Node3D.new()
	root.name = "Item_" + id
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	match type:
		"bench":
			# Etabli premium genere avec Sculta (sculpta/premium_bench.sculta), laque recolorée.
			var premium := SC.fitted("premium_bench", 0.0, 0.0, 1.83, 180.0)
			if premium != null:
				SC.apply_palette(premium, {"bench_lacquer": color.darkened(0.35), "bench_mat": color.darkened(0.62)})
				root.add_child(premium)
				return root
		"shelf":
			if id == "storage_shelves":
				_make_storage_rack(root, Vector3.ZERO, 180.0, color, 7, 1.58 * clampf(sc.x, 1.0, 1.20), 0.55, 1.80)
				return root
			var bookcase := KN.fitted("furniture", "bookcaseClosedWide" if absi(id.hash()) % 2 == 0 else "bookcaseClosed", 1.58, 0.60, 1.86, 180.0)
			if bookcase != null:
				root.add_child(bookcase)
				return root
			root.add_child(PropFactory.create_room_prop("shelf", color, sc))
			return root
		"cabinet":
			if id == "break_coffee":
				var base := KN.fitted("furniture", "kitchenCabinet", 1.0, 0.82, 0.95, 180.0)
				if base != null:
					root.add_child(base)
					var base_h: float = (base.get_meta("model_size", Vector3(0, 0.82, 0)) as Vector3).y
					var coffee := KN.fitted("furniture", "kitchenCoffeeMachine", 0.52, 0.56, 0.62, 180.0)
					if coffee != null:
						coffee.position = Vector3(-0.08, base_h, 0.02)
						root.add_child(coffee)
						return root
					PropFactory.box(root, Vector3(0.42, 0.46, 0.34), Vector3(-0.08, base_h + 0.23, 0.0), Color(0.20, 0.22, 0.25), Vector3.ZERO, null, "CoffeeMachineBody")
					PropFactory.box(root, Vector3(0.30, 0.05, 0.18), Vector3(-0.08, base_h + 0.04, -0.13), Color(0.10, 0.11, 0.13), Vector3.ZERO, null, "CoffeeMachineDrip")
					return root
				PropFactory.box(root, Vector3(1.0, 0.90, 0.72), Vector3(0, 0.45, 0), Color(0.46, 0.40, 0.34), Vector3.ZERO, null, "BreakCoffeeCabinet")
				PropFactory.box(root, Vector3(0.46, 0.56, 0.42), Vector3(0, 1.18, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, "BreakCoffeeMachine")
				return root
			var cabinet_k := KN.fitted("furniture", "bookcaseClosedDoors" if id == "tool_cabinet" else "bookcaseClosed", 1.02, 0.60, 1.88, 180.0)
			if cabinet_k != null:
				root.add_child(cabinet_k)
				return root
			root.add_child(PropFactory.create_room_prop("cabinet", color, sc))
			return root
		"counter":
			root.add_child(_create_shop_counter(sc, color, game.cash_desk_level if game != null else 0))
			return root
		"table":
			if id == "showcase_pedestal":
				root.add_child(_create_showcase_pedestal(sc))
				return root
			if id == "office_desk":
				root.add_child(_create_office_desk())
				return root
			if id == "break_sofa":
				var sofa := KN.fitted("furniture", "loungeSofa", 2.05, 0.94, 0.98, 180.0)
				if sofa != null:
					root.add_child(sofa)
					return root
				_make_procedural_sofa(root, color)
				return root
			if id == "break_table":
				var table_k := KN.fitted("furniture", "tableCloth", 1.72, 1.06, 0.86, 180.0)
				if table_k != null:
					root.add_child(table_k)
					for side in [-1.0, 1.0]:
						var chair_side := SC.fitted("waiting_chair", 0.56, 0.56, 0.86, 90.0 if float(side) < 0.0 else -90.0)
						if chair_side != null:
							chair_side.position = Vector3(float(side) * 0.92, 0.0, 0.08)
							root.add_child(chair_side)
						else:
							_place_kenney_fit(root, "furniture", "chairDesk", 0.56, 0.56, 0.86, 90.0 if float(side) < 0.0 else -90.0, Vector3(float(side) * 0.92, 0.0, 0.08))
					return root
				root.add_child(PropFactory.create_room_prop("table", color, sc))
				return root
			var worktable := KN.fitted("furniture", "table" if id == "storage_worktable" else "desk", 1.74, 0.90, 1.00, 180.0)
			if worktable != null:
				root.add_child(worktable)
				return root
			root.add_child(PropFactory.create_room_prop("table", color, sc))
			return root
		"monitor":
			if id == "premium_microscope":
				_make_microscope(root, color, sc)
				return root
			if _make_kenney_workstation(root, color, sc, id == "office_computer"):
				return root
			root.add_child(PropFactory.create_room_prop("monitor", color, sc))
			return root
		"machine":
			_make_lab_machine(root, color, id == "lab_diagnostic", sc)
			return root
		"chair":
			var chair_sc := SC.fitted("waiting_chair", 0.62, 0.60, 0.90, 180.0)
			if chair_sc != null:
				root.add_child(chair_sc)
				return root
			var chair_k := KN.fitted("furniture", "chairDesk", 0.64, 0.60, 0.98, 180.0)
			if chair_k != null:
				root.add_child(chair_k)
				return root
			root.add_child(PropFactory.create_room_prop("chair", color, sc))
			return root
		"box":
			var b1 := KN.fitted("furniture", "cardboardBoxClosed", 0.95, 0.86, 0.86, 6.0)
			if b1 != null:
				b1.position = Vector3(-0.16, 0.0, 0.06)
				root.add_child(b1)
				var b2 := KN.fitted("furniture", "cardboardBoxOpen", 0.74, 0.68, 0.66, -18.0)
				if b2 != null:
					b2.position = Vector3(0.52, 0.0, -0.28)
					root.add_child(b2)
				var b3 := KN.fitted("furniture", "cardboardBoxClosed", 0.56, 0.54, 0.52, 32.0)
				if b3 != null:
					b3.position = Vector3(0.10, 0.0, 0.62)
					root.add_child(b3)
				return root
			root.add_child(PropFactory.create_room_prop("box", color, sc))
			return root
		"plant":
			root.add_child(_make_potted_plant(color, clampf(sc.x, 0.72, 1.10), absi(id.hash()) % 3))
			return root
	root.add_child(PropFactory.create_room_prop(type, color, sc))
	return root

func _make_storage_rack(parent: Node3D, center: Vector3, yaw_deg: float, accent: Color, idx: int, rack_w: float = 1.70, rack_d: float = 0.55, rack_h: float = 1.95) -> Node3D:
	## Rayonnage logistique sobre : poteaux acier, niveaux tôle, bacs et cartons.
	var holder := Node3D.new()
	holder.name = "StorageRack_%d" % idx
	holder.position = center
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)
	var frame_col := Color(0.28, 0.33, 0.38)
	var shelf_col := Color(0.62, 0.64, 0.65)
	var hw := rack_w * 0.5
	var hd := rack_d * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(holder, Vector3(0.075, rack_h, 0.075), Vector3(float(sx) * (hw - 0.04), rack_h * 0.5, float(sz) * (hd - 0.04)), frame_col, Vector3.ZERO, null, "RackPost")
	var levels := [0.14, rack_h * 0.44, rack_h * 0.72, rack_h - 0.06]
	for li in levels.size():
		var ly := float(levels[li])
		PropFactory.box(holder, Vector3(rack_w, 0.055, rack_d), Vector3(0, ly, 0), shelf_col if li > 0 else frame_col.lightened(0.15), Vector3.ZERO, null, "RackShelf")
		_flat_box(holder, Vector3(rack_w, 0.03, 0.035), Vector3(0, ly + 0.035, -hd - 0.005), accent, null, "RackBeam")
	var box_col := Color(0.65, 0.54, 0.39)
	var bin_col := Color(0.34, 0.45, 0.52)
	for li in 3:
		var by := float(levels[li + 1]) + 0.03
		var n := 2 + (li + idx) % 2
		for k in n:
			var bw := (rack_w - 0.24) / float(n) * 0.86
			var bx := -hw + 0.12 + (float(k) + 0.5) * ((rack_w - 0.24) / float(n))
			var bh := 0.26 + 0.06 * float((li + k + idx) % 3)
			if (k + li + idx) % 2 == 0:
				PropFactory.box(holder, Vector3(bw, bh, rack_d * 0.62), Vector3(bx, by + bh * 0.5, 0.0), box_col.darkened(0.04 * float(k)), Vector3.ZERO, null, "RackCarton")
			else:
				PropFactory.box(holder, Vector3(bw, bh * 0.72, rack_d * 0.58), Vector3(bx, by + bh * 0.36, 0.0), bin_col.lightened(0.05 * float(k)), Vector3.ZERO, null, "RackBin")
	return holder
