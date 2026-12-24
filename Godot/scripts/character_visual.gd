class_name CharacterVisual
extends Node3D
## Personnages du jeu (clients, piétons, techniciens, caissiers, gérant).
## Base originale modulaire : CharacterKit assemble corps, tête, visage, cheveux, tenues
## et accessoires à partir de primitives Godot (aucun GLB APK). Chaque module est nommé
## dans l'arbre et listé dans `kit_modules`. CharacterVisual anime les pivots (marche,
## travail, position assise, attente), cligne des yeux et affiche le donut de progression.

const DONUT_SHADER := preload("res://shaders/donut.gdshader")
static var _donut_quad: QuadMesh
const DONUT_HEIGHT := 2.5
const LEG_LENGTH := 0.52
const BASE_STRIDE_AMP := 0.62

var style: String = "customer"
var female: bool = false
var rig: Node3D
var head_root: Node3D
var arm_pivots: Array = []
var leg_pivots: Array = []
var donut: MeshInstance3D
var donut_mat: ShaderMaterial
var kit_modules: Array = []
var _eye_roots: Array = []
var _walk_time: float = 0.0
var _was_moving: bool = false
var _idle_time: float = 0.0
var _blink_time: float = 0.0
var _donut_visible: bool = false
var _seed: int = 0
var _light_tint: Color = Color.WHITE
var _walk_omega: float = 10.5
var _stride_amp: float = BASE_STRIDE_AMP

func _init(p_style: String = "customer", seed_value: int = 0, p_female: bool = false) -> void:
	style = p_style
	female = p_female
	_build(seed_value)

func _build(seed_value: int) -> void:
	_seed = absi(seed_value)
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	kit_modules = CharacterKit.build(self, style, _seed, female)
	_build_donut()

func _build_donut() -> void:
	donut = MeshInstance3D.new()
	if _donut_quad == null:
		_donut_quad = QuadMesh.new()
		_donut_quad.size = Vector2(0.78, 0.78)
	donut.mesh = _donut_quad
	# Le matériau reste propre à l'acteur (progression, couleur de remplissage),
	# mais le shader et le quad sont partagés : aucune ressource rechargée par acteur.
	donut_mat = ShaderMaterial.new()
	donut_mat.shader = DONUT_SHADER
	donut_mat.render_priority = 20
	donut.material_override = donut_mat
	donut.position = Vector3(0, DONUT_HEIGHT, 0)
	donut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	donut.visible = false
	add_child(donut)

func set_light_tint(tint: Color) -> void:
	## Teinte d'ambiance (jour/crépuscule/nuit) mémorisée ; les modules sont éclairés par
	## la scène (StandardMaterial3D), la couleur d'ambiance vient de l'environnement.
	_light_tint = tint

func get_light_tint() -> Color:
	return _light_tint

func set_donut(progress: float, color: Color, show: bool) -> void:
	if not show and not _donut_visible:
		return
	_donut_visible = show
	if donut == null:
		return
	donut.visible = show
	if show and donut_mat != null:
		donut_mat.set_shader_parameter("progress", clampf(progress, 0.0, 1.0))
		donut_mat.set_shader_parameter("fill_color", color)

func animate(delta: float, moving: bool, working: bool, seated: bool, speed: float = -1.0) -> void:
	_idle_time += delta
	if moving and not _was_moving:
		_walk_time = 0.0
	_was_moving = moving
	if moving:
		# Cadence calée sur la vitesse réelle : une enjambée complète (deux pas) fait
		# 4 × longueur de jambe × sin(amplitude). Sans vitesse fournie, cadence par défaut.
		if speed > 0.05:
			_stride_amp = clampf(0.48 + 0.075 * speed, 0.50, 0.82)
			_walk_omega = TAU * speed / maxf(0.2, 4.0 * LEG_LENGTH * sin(_stride_amp))
		else:
			_stride_amp = BASE_STRIDE_AMP
			_walk_omega = 10.5
		_walk_time += delta * _walk_omega
	var k := clampf(delta * 10.0, 0.0, 1.0)
	var ky := clampf(delta * 12.0, 0.0, 1.0)
	if moving:
		var s := sin(_walk_time)
		var kw := clampf(delta * 16.0, 0.0, 1.0)
		# Les membres rejoignent le cycle de marche par interpolation : pas de saut depuis
		# la position assise, le travail ou l'attente.
		arm_pivots[0].rotation.x = lerp_angle(arm_pivots[0].rotation.x, s * 0.72, kw)
		arm_pivots[1].rotation.x = lerp_angle(arm_pivots[1].rotation.x, -s * 0.72, kw)
		leg_pivots[0].rotation.x = lerp_angle(leg_pivots[0].rotation.x, -s * 0.70, kw)
		leg_pivots[1].rotation.x = lerp_angle(leg_pivots[1].rotation.x, s * 0.70, kw)
		rig.position.y = lerpf(rig.position.y, absf(s) * 0.05, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, s * 0.03, k)
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, 0.03, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, -s * 0.035, k)
	elif seated:
		rig.position.y = lerpf(rig.position.y, -0.15, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, k)
		# Le modèle regarde vers -Z local : une rotation X positive amène jambes et bras vers l'avant.
		for i in leg_pivots.size():
			leg_pivots[i].rotation.x = lerp_angle(leg_pivots[i].rotation.x, 1.18, clampf(delta * 12.0, 0.0, 1.0))
		for i in arm_pivots.size():
			var a := 0.52 + (0.12 if i == 0 else -0.12)
			arm_pivots[i].rotation.x = lerp_angle(arm_pivots[i].rotation.x, a, k)
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, 0.04, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, 0.03 if int(_seed) % 2 == 0 else -0.03, k * 0.5)
	elif working:
		rig.position.y = lerpf(rig.position.y, sin(_idle_time * 7.0) * 0.018, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, k)
		# Geste de travail : les deux bras oscillent en opposition de phase.
		var t := _idle_time * 8.5 + float(_seed % 5) * 0.35
		var target_arm := 1.12 + sin(t) * 0.22
		var target_arm_b := 1.22 + sin(t + 2.5) * 0.22
		arm_pivots[0].rotation.x = lerp_angle(arm_pivots[0].rotation.x, target_arm, k)
		arm_pivots[1].rotation.x = lerp_angle(arm_pivots[1].rotation.x, target_arm_b, k)
		for p in leg_pivots:
			p.rotation.x = lerp_angle(p.rotation.x, 0.0, k)
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, 0.18 + sin(_idle_time * 5.0) * 0.03, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, 0.0, k)
	else:
		var breath := sin(_idle_time * 2.1 + float(_seed % 11) * 0.37) * 0.012
		rig.position.y = lerpf(rig.position.y, breath, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, k)
		for p in arm_pivots:
			p.rotation.x = lerp_angle(p.rotation.x, 0.06, clampf(delta * 8.0, 0.0, 1.0))
		for p in leg_pivots:
			p.rotation.x = lerp_angle(p.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, sin(_idle_time * 1.6 + float(_seed % 7)) * 0.03, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, sin(_idle_time * 1.1 + float(_seed % 5)) * 0.03, k)
	if donut != null and _donut_visible:
		donut.position.y = DONUT_HEIGHT + (0.16 if seated else 0.0)

func _process(delta: float) -> void:
	_blink_time += delta
	var cycle := fmod(_blink_time + float(_seed % 7) * 0.41, 3.6)
	var eye_scale := 0.14 if cycle < 0.11 else 1.0
	for eye in _eye_roots:
		if is_instance_valid(eye):
			eye.scale.y = eye_scale
	if donut == null or not donut.visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		donut.global_transform = Transform3D(cam.global_transform.basis, donut.global_position)
