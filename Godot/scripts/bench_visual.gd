class_name BenchVisual
extends Node3D
## Établi 3D : outils de Prison Empire Tycoon avec repli procédural, couleur selon le niveau,
## appareil en cours et lampe de travail.

const APK := preload("res://scripts/apk_asset_library.gd")

const COL_GOLD_BENCH := Color(1.0, 0.78, 0.34)

var slot_label: String = "Établi"
var label_node: Label3D
var tier_mat: StandardMaterial3D
var tier_led_mat: StandardMaterial3D
var tier_extras: Array = []
var lamp_mat: StandardMaterial3D
var led_mat: StandardMaterial3D
var device_slot: Node3D
var _device_id: String = ""
var _working: bool = false
var _complete: bool = false
var _tier_idx: int = -1
var _anim_time: float = 0.0

func _init(p_label: String = "Établi") -> void:
	slot_label = p_label
	_build()

func _build() -> void:
	# Pieds et structure
	var metal := Color(0.20, 0.23, 0.28)
	for sx in [-0.64, 0.64]:
		for sz in [-0.28, 0.28]:
			PropFactory.box(self, Vector3(0.09, 0.86, 0.09), Vector3(sx, 0.43, sz), metal)
	PropFactory.box(self, Vector3(1.36, 0.07, 0.07), Vector3(0, 0.22, 0.27), metal)
	PropFactory.box(self, Vector3(1.36, 0.07, 0.07), Vector3(0, 0.22, -0.27), metal)
	# Plan de travail
	PropFactory.box(self, Vector3(1.58, 0.10, 0.82), Vector3(0, 0.92, 0), Color(0.38, 0.42, 0.48))
	tier_mat = PropFactory.unique_mat(Color(0.55, 0.5, 0.42), 0.05)
	tier_led_mat = PropFactory.unique_mat(Color(0.55, 0.8, 0.95), 1.6)
	PropFactory.box(self, Vector3(1.30, 0.035, 0.62), Vector3(0, 0.985, 0), Color.WHITE, Vector3.ZERO, tier_mat)
	# Liserés de palier : bord du plan de travail et bandeau lumineux du panneau arrière.
	PropFactory.box(self, Vector3(1.58, 0.045, 0.045), Vector3(0, 0.985, -0.405), Color.WHITE, Vector3.ZERO, tier_mat, "TierFrontTrim")
	for sx in [-1.0, 1.0]:
		PropFactory.box(self, Vector3(0.045, 0.045, 0.82), Vector3(sx * 0.79, 0.985, 0), Color.WHITE, Vector3.ZERO, tier_mat, "TierSideTrim")
	PropFactory.box(self, Vector3(1.34, 0.035, 0.035), Vector3(0, 1.875, 0.33), Color.WHITE, Vector3.ZERO, tier_led_mat, "TierBackLed")
	# Panneau avant
	PropFactory.box(self, Vector3(1.34, 0.50, 0.06), Vector3(0, 0.52, -0.35), Color(0.24, 0.28, 0.34))
	PropFactory.box(self, Vector3(1.06, 0.06, 0.065), Vector3(0, 0.34, -0.355), Color.WHITE, Vector3.ZERO, tier_mat)
	# Établi arrière (pegboard) + outils
	PropFactory.box(self, Vector3(1.5, 0.80, 0.07), Vector3(0, 1.46, 0.37), Color(0.24, 0.30, 0.37))
	PropFactory.box(self, Vector3(1.56, 0.07, 0.12), Vector3(0, 1.40, 0.31), Color(0.34, 0.40, 0.47))
	# Une étagère d'outils APK habille le panneau sans occuper l'appareil ni la lampe.
	var tools := APK.fitted_model("P07_workshop_lab_tools_lvl_05", 1.20, 0.14, 0.50, 180.0)
	if tools != null:
		tools.name = "BenchToolsApk"
		tools.position = Vector3(-0.06, 1.32, 0.23)
		add_child(tools)
	else:
		var fallback := Node3D.new()
		fallback.name = "BenchToolsFallback"
		add_child(fallback)
		PropFactory.box(fallback, Vector3(0.10, 0.30, 0.05), Vector3(-0.46, 1.66, 0.30), Color(0.92, 0.72, 0.25))
		PropFactory.box(fallback, Vector3(0.12, 0.24, 0.05), Vector3(-0.24, 1.68, 0.30), Color(0.82, 0.30, 0.26))
		PropFactory.box(fallback, Vector3(0.09, 0.28, 0.05), Vector3(-0.02, 1.66, 0.30), Color(0.30, 0.72, 0.88))
		PropFactory.box(fallback, Vector3(0.34, 0.15, 0.16), Vector3(0.38, 1.54, 0.28), Color(0.42, 0.46, 0.5))
		PropFactory.box(fallback, Vector3(0.24, 0.035, 0.02), Vector3(0.38, 1.56, 0.195), Color(0.28, 0.9, 0.65), Vector3.ZERO, PropFactory.mat(Color(0.28, 0.9, 0.65), 0.9))
	# Bras de lampe
	PropFactory.box(self, Vector3(0.055, 0.05, 0.72), Vector3(0.48, 2.03, 0.06), metal)
	PropFactory.box(self, Vector3(0.055, 0.60, 0.055), Vector3(0.48, 1.76, 0.37), metal)
	PropFactory.box(self, Vector3(0.38, 0.10, 0.24), Vector3(0.48, 1.99, -0.27), Color(0.18, 0.2, 0.24))
	lamp_mat = PropFactory.unique_mat(Color(0.95, 0.88, 0.70), 0.15)
	PropFactory.box(self, Vector3(0.28, 0.035, 0.17), Vector3(0.48, 1.925, -0.27), Color.WHITE, Vector3.ZERO, lamp_mat)
	# Voyant d'état
	led_mat = PropFactory.unique_mat(Color(0.45, 0.5, 0.55), 0.0)
	PropFactory.sphere(self, 0.035, Vector3(-0.58, 1.86, 0.29), Color.WHITE, Vector3.ONE, led_mat)
	# Petit clavier / tournevis décoratifs
	PropFactory.box(self, Vector3(0.30, 0.025, 0.16), Vector3(-0.42, 1.008, 0.16), Color(0.16, 0.18, 0.22), Vector3(0, 12, 0))
	PropFactory.box(self, Vector3(0.035, 0.03, 0.26), Vector3(-0.62, 1.012, -0.1), Color(0.9, 0.75, 0.25), Vector3(0, -25, 0))
	# Appareil en cours
	device_slot = Node3D.new()
	device_slot.position = Vector3(0.05, 1.005, -0.03)
	add_child(device_slot)
	# Plaque nominative flottant au-dessus du panneau arrière (ne masque pas le technicien)
	label_node = PropFactory.label(self, slot_label, Vector3(0, 2.08, 0.28), Color(0.92, 0.96, 1.0), 0.0036, 30, true, true, "BenchLabel")
	label_node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y

func _make_tier_extra(min_tier: int, node_name: String) -> Node3D:
	## Nœud d'équipement affiché à partir d'un palier donné (masqué avant).
	var node := Node3D.new()
	node.name = node_name
	node.visible = false
	add_child(node)
	tier_extras.append([node, min_tier])
	return node

func _build_tier_extras() -> void:
	## Chaque palier d'établi ajoute un équipement visible : tiroir, LED et bacs (Standard, Pro),
	## loupe et caisson (Premium), extraction de fumée (Expert), oscilloscope (Diagnostic).
	var metal := Color(0.20, 0.23, 0.28)
	var dark := Color(0.14, 0.17, 0.22)
	# Palier 1 — Établi Standard : tiroir à poignée dorée et bac à vis.
	var t1 := _make_tier_extra(1, "Tier1Gear")
	PropFactory.box(t1, Vector3(1.02, 0.16, 0.05), Vector3(0, 0.66, -0.335), Color(0.22, 0.27, 0.34))
	PropFactory.box(t1, Vector3(0.30, 0.035, 0.03), Vector3(0, 0.66, -0.37), COL_GOLD_BENCH)
	PropFactory.box(t1, Vector3(0.30, 0.045, 0.20), Vector3(-0.54, 1.03, 0.20), dark)
	PropFactory.box(t1, Vector3(0.26, 0.012, 0.16), Vector3(-0.54, 1.055, 0.20), COL_GOLD_BENCH)
	# Palier 2 — Établi Pro : étagère latérale et deux bacs de pièces.
	var t2 := _make_tier_extra(2, "Tier2Gear")
	PropFactory.box(t2, Vector3(0.26, 0.04, 0.36), Vector3(-0.72, 1.16, 0.12), metal)
	PropFactory.box(t2, Vector3(0.20, 0.14, 0.28), Vector3(-0.72, 1.26, 0.12), Color(0.28, 0.55, 0.85))
	PropFactory.box(t2, Vector3(0.20, 0.14, 0.28), Vector3(-0.72, 1.44, 0.12), Color(0.85, 0.60, 0.25))
	# Palier 3 — Établi Premium : loupe binoculaire sur bras et caisson à tiroirs.
	var t3 := _make_tier_extra(3, "Tier3Gear")
	PropFactory.cyl(t3, 0.022, 0.028, 0.78, Vector3(0.62, 1.46, 0.30), metal, Vector3.ZERO, null, 8)
	PropFactory.box(t3, Vector3(0.40, 0.035, 0.035), Vector3(0.44, 1.85, 0.18), metal)
	PropFactory.cyl(t3, 0.12, 0.12, 0.03, Vector3(0.26, 1.80, 0.06), dark, Vector3(90, 0, 0), null, 16)
	PropFactory.cyl(t3, 0.09, 0.09, 0.036, Vector3(0.26, 1.80, 0.06), Color(0.6, 0.88, 1.0, 0.55), Vector3(90, 0, 0), PropFactory.unique_mat(Color(0.62, 0.9, 1.0, 0.5), 0.4), 16)
	PropFactory.box(t3, Vector3(0.34, 0.58, 0.40), Vector3(0.52, 0.49, 0.0), Color(0.20, 0.26, 0.34))
	for i in 3:
		PropFactory.box(t3, Vector3(0.24, 0.03, 0.02), Vector3(0.52, 0.30 + float(i) * 0.16, -0.22), COL_GOLD_BENCH)
	# Palier 4 — Établi Expert : bras d'extraction de fumée et hotte au-dessus du plan.
	var t4 := _make_tier_extra(4, "Tier4Gear")
	PropFactory.cyl(t4, 0.026, 0.03, 0.86, Vector3(-0.60, 1.62, 0.34), metal, Vector3.ZERO, null, 8)
	PropFactory.box(t4, Vector3(0.50, 0.04, 0.04), Vector3(-0.42, 2.02, 0.18), metal)
	PropFactory.cyl(t4, 0.14, 0.05, 0.16, Vector3(-0.22, 1.92, 0.02), dark, Vector3.ZERO, null, 14)
	PropFactory.cyl(t4, 0.10, 0.10, 0.02, Vector3(-0.22, 1.835, 0.02), Color.WHITE, Vector3.ZERO, tier_led_mat, 14)
	# Palier 5 — Station de Diagnostic : oscilloscope, sonde et antenne lumineuse.
	var t5 := _make_tier_extra(5, "Tier5Gear")
	PropFactory.box(t5, Vector3(0.38, 0.28, 0.22), Vector3(0.52, 1.15, 0.16), Color(0.12, 0.15, 0.20))
	PropFactory.box(t5, Vector3(0.28, 0.18, 0.02), Vector3(0.52, 1.17, 0.045), Color(0.35, 0.86, 0.78), Vector3.ZERO, tier_led_mat)
	PropFactory.box(t5, Vector3(0.38, 0.04, 0.24), Vector3(0.52, 1.30, 0.16), COL_GOLD_BENCH)
	PropFactory.cyl(t5, 0.018, 0.022, 0.34, Vector3(-0.34, 1.86, 0.32), metal, Vector3.ZERO, null, 8)
	PropFactory.sphere(t5, 0.05, Vector3(-0.34, 2.05, 0.32), Color(0.5, 0.95, 1.0), Vector3.ONE, PropFactory.mat(Color(0.5, 0.95, 1.0), 2.2))

func set_tier(idx: int, tier_name: String, color: Color) -> void:
	if idx == _tier_idx:
		if label_node != null:
			label_node.text = "%s\n%s" % [slot_label, tier_name]
		return
	_tier_idx = idx
	tier_mat.albedo_color = color
	tier_mat.emission = color
	tier_mat.emission_energy_multiplier = 0.45
	if tier_led_mat != null:
		tier_led_mat.albedo_color = color.lightened(0.25)
		tier_led_mat.emission = color.lightened(0.25)
		tier_led_mat.emission_energy_multiplier = 1.8
	# Les équipements de palier ne sont construits qu'au premier palier >= 1 (économie au démarrage).
	if idx > 0 and tier_extras.is_empty():
		_build_tier_extras()
	for entry in tier_extras:
		var pair: Array = entry
		var node: Node3D = pair[0]
		if is_instance_valid(node):
			node.visible = idx >= int(pair[1])
	if label_node != null:
		label_node.text = "%s\n%s" % [slot_label, tier_name]
		label_node.modulate = color.lightened(0.45)

func set_device(device_id: String, category: String, color: Color) -> void:
	if device_id == _device_id:
		return
	_device_id = device_id
	for child in device_slot.get_children():
		child.queue_free()
	if device_id == "":
		return
	var model := PropFactory.create_device(category, color)
	model.rotation_degrees = Vector3(0, 18, 0)
	device_slot.add_child(model)

func set_state(working: bool, complete: bool) -> void:
	if working == _working and complete == _complete:
		return
	_working = working
	_complete = complete
	if lamp_mat != null:
		lamp_mat.emission_energy_multiplier = 2.6 if working else 0.15
	if led_mat != null:
		if working:
			led_mat.albedo_color = Color(0.3, 0.9, 0.65)
			led_mat.emission = Color(0.3, 0.9, 0.65)
			led_mat.emission_energy_multiplier = 2.2
		elif complete:
			led_mat.albedo_color = Color(1.0, 0.76, 0.3)
			led_mat.emission = Color(1.0, 0.76, 0.3)
			led_mat.emission_energy_multiplier = 2.2
		else:
			led_mat.albedo_color = Color(0.4, 0.45, 0.5)
			led_mat.emission_energy_multiplier = 0.0

func _process(delta: float) -> void:
	if lamp_mat == null or led_mat == null:
		return
	_anim_time += delta
	if _working:
		# Lampe de travail : légère respiration ; voyant vert : clignotement doux.
		lamp_mat.emission_energy_multiplier = 2.55 + sin(_anim_time * 5.2) * 0.22
		led_mat.emission_energy_multiplier = 1.85 + sin(_anim_time * 7.0) * 0.55
	elif _complete:
		# Réparation terminée : le voyant doré pulse pour attirer l'œil.
		led_mat.emission_energy_multiplier = 1.75 + sin(_anim_time * 4.2) * 0.65
