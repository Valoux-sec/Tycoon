class_name BenchVisual
extends Node3D
## Établi 3D procédural : couleur selon le niveau, appareil en cours, lampe de travail.

var slot_label: String = "Établi"
var label_node: Label3D
var tier_mat: StandardMaterial3D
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
	PropFactory.box(self, Vector3(1.30, 0.035, 0.62), Vector3(0, 0.985, 0), Color.WHITE, Vector3.ZERO, tier_mat)
	# Panneau avant
	PropFactory.box(self, Vector3(1.34, 0.50, 0.06), Vector3(0, 0.52, -0.35), Color(0.24, 0.28, 0.34))
	PropFactory.box(self, Vector3(1.06, 0.06, 0.065), Vector3(0, 0.34, -0.355), Color.WHITE, Vector3.ZERO, tier_mat)
	# Établi arrière (pegboard) + outils
	PropFactory.box(self, Vector3(1.5, 0.80, 0.07), Vector3(0, 1.46, 0.37), Color(0.24, 0.30, 0.37))
	PropFactory.box(self, Vector3(1.56, 0.07, 0.12), Vector3(0, 1.40, 0.31), Color(0.34, 0.40, 0.47))
	PropFactory.box(self, Vector3(0.10, 0.30, 0.05), Vector3(-0.46, 1.66, 0.30), Color(0.92, 0.72, 0.25))
	PropFactory.box(self, Vector3(0.12, 0.24, 0.05), Vector3(-0.24, 1.68, 0.30), Color(0.82, 0.30, 0.26))
	PropFactory.box(self, Vector3(0.09, 0.28, 0.05), Vector3(-0.02, 1.66, 0.30), Color(0.30, 0.72, 0.88))
	PropFactory.box(self, Vector3(0.34, 0.15, 0.16), Vector3(0.38, 1.54, 0.28), Color(0.42, 0.46, 0.5))
	PropFactory.box(self, Vector3(0.24, 0.035, 0.02), Vector3(0.38, 1.56, 0.195), Color(0.28, 0.9, 0.65), Vector3.ZERO, PropFactory.mat(Color(0.28, 0.9, 0.65), 0.9))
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

func set_tier(idx: int, tier_name: String, color: Color) -> void:
	if idx == _tier_idx:
		if label_node != null:
			label_node.text = "%s\n%s" % [slot_label, tier_name]
		return
	_tier_idx = idx
	tier_mat.albedo_color = color
	tier_mat.emission = color
	tier_mat.emission_energy_multiplier = 0.25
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
