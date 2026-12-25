class_name BenchVisual
extends Node3D
## Établi 3D : outils procéduraux originaux, couleur selon le palier
## réel (Basique, Pro, Expert), appareil en cours et lampe de travail.

const COL_GOLD_BENCH := Color(1.0, 0.78, 0.34)
const PRO_TIER_ID := "tier_pro"
const EXPERT_TIER_ID := "tier_expert"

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

func _init(_p_label: String = "Établi") -> void:
	_build()
	# Animé seulement quand il travaille ou vient de finir : aucun coût par image au repos.
	set_process(false)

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
	PropFactory.box(self, Vector3(1.34, 0.50, 0.06), Vector3(0, 0.52, -0.35), Color(0.24, 0.28, 0.34), Vector3.ZERO, null, "FrontPanel")
	PropFactory.box(self, Vector3(1.06, 0.06, 0.065), Vector3(0, 0.34, -0.355), Color.WHITE, Vector3.ZERO, tier_mat)
	# Établi arrière (pegboard) + outils
	PropFactory.box(self, Vector3(1.5, 0.80, 0.07), Vector3(0, 1.46, 0.37), Color(0.24, 0.30, 0.37))
	PropFactory.box(self, Vector3(1.56, 0.07, 0.12), Vector3(0, 1.40, 0.31), Color(0.34, 0.40, 0.47))
	# Rack d'outils procédural original sur le panneau, sans gêner l'appareil ni la lampe.
	var tools := Node3D.new()
	tools.name = "BenchTools"
	tools.position = Vector3(-0.06, 1.32, 0.23)
	add_child(tools)
	PropFactory.box(tools, Vector3(1.18, 0.055, 0.06), Vector3(0, 0.34, 0.07), Color(0.34, 0.40, 0.47), Vector3.ZERO, null, "BenchToolRailHigh")
	PropFactory.box(tools, Vector3(1.18, 0.05, 0.10), Vector3(0, 0.02, 0.05), Color(0.30, 0.36, 0.43), Vector3.ZERO, null, "BenchToolRailLow")
	var handle_cols: Array[Color] = [Color(0.92, 0.72, 0.25), Color(0.82, 0.30, 0.26), Color(0.30, 0.72, 0.88), Color(0.37, 0.80, 0.55)]
	for i in 4:
		var x := -0.48 + float(i) * 0.11
		PropFactory.box(tools, Vector3(0.045, 0.20, 0.045), Vector3(x, 0.26, 0.07), handle_cols[i], Vector3.ZERO, null, "BenchScrewdriverHandle")
		PropFactory.box(tools, Vector3(0.018, 0.18, 0.018), Vector3(x, 0.07, 0.07), Color(0.62, 0.67, 0.73), Vector3.ZERO, null, "BenchScrewdriverShaft")
	# Pince plate et fer à souder.
	for i in 2:
		PropFactory.box(tools, Vector3(0.035, 0.30, 0.03), Vector3(-0.08 + float(i) * 0.07, 0.22, 0.07), Color(0.56, 0.62, 0.68), Vector3(0, 0, 12.0 if i == 0 else -12.0), null, "BenchPliersJaw")
	PropFactory.box(tools, Vector3(0.06, 0.06, 0.05), Vector3(-0.045, 0.07, 0.07), Color(0.82, 0.30, 0.26), Vector3.ZERO, null, "BenchPliersGrip")
	PropFactory.box(tools, Vector3(0.11, 0.045, 0.10), Vector3(0.22, 0.13, 0.06), Color(0.20, 0.24, 0.30), Vector3.ZERO, null, "BenchSolderStand")
	PropFactory.cyl(tools, 0.022, 0.028, 0.24, Vector3(0.22, 0.23, 0.06), Color(0.24, 0.50, 0.80), Vector3(0, 0, 18), null, 10, "BenchSolderingIron")
	# Multimètre avec écran et deux bornes.
	PropFactory.box(tools, Vector3(0.28, 0.20, 0.10), Vector3(0.36, 0.20, 0.06), Color(0.42, 0.46, 0.50), Vector3.ZERO, null, "BenchMultimeter")
	PropFactory.box(tools, Vector3(0.18, 0.085, 0.02), Vector3(0.36, 0.23, 0.005), Color(0.28, 0.9, 0.65), Vector3.ZERO, PropFactory.mat(Color(0.28, 0.9, 0.65), 0.9), "BenchMultimeterScreen")
	PropFactory.cyl(tools, 0.028, 0.028, 0.025, Vector3(0.30, 0.13, 0.005), Color(0.14, 0.16, 0.20), Vector3(90, 0, 0), null, 10, "BenchMultimeterPortA")
	PropFactory.cyl(tools, 0.028, 0.028, 0.025, Vector3(0.42, 0.13, 0.005), Color(0.80, 0.28, 0.24), Vector3(90, 0, 0), null, 10, "BenchMultimeterPortB")
	# Rangs de petits bacs à vis.
	for i in 2:
		PropFactory.box(tools, Vector3(0.22, 0.11, 0.16), Vector3(-0.26 + float(i) * 0.25, 0.10, 0.00), Color(0.30, 0.46, 0.58) if i == 0 else Color(0.56, 0.48, 0.38), Vector3.ZERO, null, "BenchPartsBin")
	# Bras de lampe
	PropFactory.box(self, Vector3(0.055, 0.05, 0.72), Vector3(0.48, 2.03, 0.06), metal)
	PropFactory.box(self, Vector3(0.055, 0.60, 0.055), Vector3(0.48, 1.76, 0.37), metal)
	PropFactory.box(self, Vector3(0.38, 0.10, 0.24), Vector3(0.48, 1.99, -0.27), Color(0.18, 0.2, 0.24))
	lamp_mat = PropFactory.unique_mat(Color(0.95, 0.88, 0.70), 0.15)
	PropFactory.box(self, Vector3(0.28, 0.035, 0.17), Vector3(0.48, 1.925, -0.27), Color.WHITE, Vector3.ZERO, lamp_mat)
	# Voyant d'état
	led_mat = PropFactory.unique_mat(Color(0.45, 0.5, 0.55), 0.0)
	led_mat.emission_enabled = true
	led_mat.emission_energy_multiplier = 0.0
	PropFactory.sphere(self, 0.048, Vector3(-0.58, 1.84, 0.285), Color.WHITE, Vector3.ONE, led_mat, "StatusLight")
	# Petit clavier / tournevis décoratifs
	PropFactory.box(self, Vector3(0.30, 0.025, 0.16), Vector3(-0.42, 1.008, 0.16), Color(0.16, 0.18, 0.22), Vector3(0, 12, 0))
	PropFactory.box(self, Vector3(0.035, 0.03, 0.26), Vector3(-0.62, 1.012, -0.1), Color(0.9, 0.75, 0.25), Vector3(0, -25, 0))
	# Appareil en cours
	device_slot = Node3D.new()
	device_slot.position = Vector3(0.05, 1.005, -0.03)
	add_child(device_slot)

func _make_tier_extra(min_tier: int, node_name: String) -> Node3D:
	## Nœud d'équipement affiché à partir d'un palier donné (masqué avant).
	var node := Node3D.new()
	node.name = node_name
	node.visible = false
	add_child(node)
	tier_extras.append([node, min_tier])
	return node

func _build_tier_extras() -> void:
	## Établi Basique : aucun équipement. Les groupes Pro et Expert suivent les identifiants
	## réels de `GameContent._bench_tiers()` (l'ancien caisson sous le plan, masqué par le
	## panneau avant, n'est pas repris).
	_build_pro_gear(_make_tier_extra(GameContent.bench_tier_index(PRO_TIER_ID), "ProGear"))
	_build_expert_gear(_make_tier_extra(GameContent.bench_tier_index(EXPERT_TIER_ID), "ExpertGear"))

func _build_pro_gear(pro: Node3D) -> void:
	## Pro : tiroir à poignée dorée, bac à vis, étagère latérale et deux bacs de pièces.
	var metal := Color(0.20, 0.23, 0.28)
	var dark := Color(0.14, 0.17, 0.22)
	# Tiroir : façade plaquée devant le panneau avant (z = -0,38), poignée encore devant.
	PropFactory.box(pro, Vector3(1.02, 0.16, 0.04), Vector3(0, 0.66, -0.40), Color(0.30, 0.36, 0.45), Vector3.ZERO, null, "ProDrawer")
	PropFactory.box(pro, Vector3(0.30, 0.035, 0.03), Vector3(0, 0.66, -0.43), COL_GOLD_BENCH, Vector3.ZERO, null, "ProDrawerHandle")
	PropFactory.box(pro, Vector3(0.30, 0.045, 0.20), Vector3(-0.54, 1.03, 0.20), dark, Vector3.ZERO, null, "ProScrewTray")
	PropFactory.box(pro, Vector3(0.26, 0.012, 0.16), Vector3(-0.54, 1.055, 0.20), COL_GOLD_BENCH, Vector3.ZERO, null, "ProScrewTrayInset")
	PropFactory.box(pro, Vector3(0.26, 0.04, 0.36), Vector3(-0.72, 1.16, 0.12), metal, Vector3.ZERO, null, "ProShelf")
	PropFactory.box(pro, Vector3(0.20, 0.14, 0.28), Vector3(-0.72, 1.25, 0.12), Color(0.28, 0.55, 0.85), Vector3.ZERO, null, "ProPartsBinBlue")
	PropFactory.box(pro, Vector3(0.20, 0.14, 0.28), Vector3(-0.72, 1.39, 0.12), Color(0.85, 0.60, 0.25), Vector3.ZERO, null, "ProPartsBinGold")

func _build_expert_gear(expert: Node3D) -> void:
	## Expert : loupe binoculaire, extraction de fumée et oscilloscope avec sonde lumineuse.
	var metal := Color(0.20, 0.23, 0.28)
	var dark := Color(0.14, 0.17, 0.22)
	# Loupe binoculaire sur bras articulé (côté droit, coin avant du plan de travail).
	PropFactory.cyl(expert, 0.022, 0.028, 0.50, Vector3(-0.73, 1.25, -0.30), metal, Vector3.ZERO, null, 8, "ExpertMagnifierPost")
	PropFactory.box(expert, Vector3(0.36, 0.035, 0.035), Vector3(-0.55, 1.44, -0.30), metal, Vector3.ZERO, null, "ExpertMagnifierArm")
	PropFactory.cyl(expert, 0.12, 0.12, 0.03, Vector3(-0.52, 1.36, -0.30), dark, Vector3(90, 0, 0), null, 16, "ExpertMagnifierRing")
	PropFactory.cyl(expert, 0.09, 0.09, 0.036, Vector3(-0.52, 1.36, -0.30), Color.WHITE, Vector3(90, 0, 0), PropFactory.unique_mat(Color(0.62, 0.9, 1.0, 0.5), 0.4), 16, "ExpertMagnifierLens")
	# Bras d'extraction de fumée et hotte au-dessus du plan (côté gauche).
	PropFactory.cyl(expert, 0.026, 0.03, 0.96, Vector3(-0.60, 1.50, 0.34), metal, Vector3.ZERO, null, 8, "ExpertFumeExtractorPost")
	PropFactory.box(expert, Vector3(0.50, 0.04, 0.04), Vector3(-0.41, 1.98, 0.18), metal, Vector3(0, 40, 0), null, "ExpertFumeExtractorArm")
	PropFactory.cyl(expert, 0.05, 0.14, 0.16, Vector3(-0.22, 1.88, 0.02), dark, Vector3.ZERO, null, 14, "ExpertFumeExtractorHood")
	PropFactory.cyl(expert, 0.10, 0.10, 0.02, Vector3(-0.22, 1.795, 0.02), Color.WHITE, Vector3.ZERO, tier_led_mat, 14, "ExpertFumeExtractorLight")
	# Oscilloscope, sonde et antenne lumineuse (côté droit, devant la loupe).
	PropFactory.box(expert, Vector3(0.38, 0.28, 0.22), Vector3(0.54, 1.15, 0.16), Color(0.12, 0.15, 0.20), Vector3.ZERO, null, "ExpertOscilloscope")
	var screen := PropFactory.box(expert, Vector3(0.29, 0.18, 0.02), Vector3(0.54, 1.16, 0.045), Color(0.02, 0.12, 0.17), Vector3.ZERO, null, "ExpertOscilloscopeScreen")
	_add_scope_trace(screen)
	PropFactory.box(expert, Vector3(0.38, 0.04, 0.24), Vector3(0.54, 1.30, 0.16), COL_GOLD_BENCH, Vector3.ZERO, null, "ExpertOscilloscopeTop")
	PropFactory.cyl(expert, 0.018, 0.022, 0.28, Vector3(0.68, 1.46, 0.20), metal, Vector3.ZERO, null, 8, "ExpertOscilloscopeProbe")
	PropFactory.sphere(expert, 0.05, Vector3(0.68, 1.63, 0.20), Color.WHITE, Vector3.ONE, PropFactory.mat(Color(0.5, 0.95, 1.0), 2.2), "ExpertOscilloscopeProbeLight")

func _add_scope_trace(screen: MeshInstance3D) -> void:
	# Un ruban continu sur la face de l'écran produit une courbe lisible en gros plan.
	var trace := ImmediateMesh.new()
	trace.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 33:
		var t := float(i) / 32.0
		var y := 0.048 * sin(t * TAU * 2.0)
		trace.surface_add_vertex(Vector3(0.25 * (t - 0.5), y - 0.009, 0))
		trace.surface_add_vertex(Vector3(0.25 * (t - 0.5), y + 0.009, 0))
	trace.surface_end()
	var glow := PropFactory.unique_mat(Color(0.16, 0.98, 0.78), 1.25, 0.7, true)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var curve := PropFactory.add_mesh(screen, trace, Vector3(0, 0, -0.012), Color.WHITE, Vector3.ZERO, glow, "Trace")
	curve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_tier(idx: int, _tier_name: String, color: Color) -> void:
	if idx == _tier_idx:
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
	set_process(working or complete)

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
