extends RefCounted
## Module éditable d'une salle déblocable. Chaque salle a son propre script dans
## res://scripts/rooms/ : architecture, décor sparse, positions d'éclairage d'appoint,
## pictogramme au sol et, pour les parcelles extérieures, teintes de dalle et build_lot().
## `world` est ShopWorld : il fournit les primitives partagées (_flat_box, _floor_paint,
## _add_wall_panel, _make_room_rug, etc.). Les modules sont sans état et instanciés à la
## demande par world_rooms.gd ; ce module de base sert de repli pour une salle inconnue.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	## Traitement architectural propre à la salle (murs, panneaux, mobilier fixe, sols peints).
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	world._add_wall_panel(root, 0.0, 1.0, 4.6, 0.75, wall.darkened(0.12), trim.darkened(0.2), "RoomAccentPanel")

func build_decor(world, root: Node3D, accent: Color) -> void:
	## Décor fixe léger : tapis, liserés et éléments Sculta/Kenney.
	world._make_room_rug(root, Vector3(0.0, 0, -1.45), 4.8, 2.2, accent.darkened(0.42), accent.lightened(0.30))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.26, 0.62, 0.36), 0.88, 0)

func accent_light_positions() -> Array:
	## Positions locales des lumières d'appoint (aucune par défaut).
	return []

func floor_picto_local() -> Vector2:
	## Position locale du pictogramme au sol d'une pièce débloquée.
	return Vector2(0.6, 1.45)

func lot_slab_colors() -> Dictionary:
	## Teintes de la dalle extérieure (zone de livraison par défaut).
	return {"base": Color(0.27, 0.29, 0.32), "deck": Color(0.40, 0.43, 0.46)}

func add_lot_lamp(world, root: Node3D, x: float, z: float, accent: Color, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = Vector3(x, 0.11, z)
	root.add_child(holder)
	var metal := Color(0.20, 0.23, 0.27)
	PropFactory.cyl(holder, 0.14, 0.17, 0.12, Vector3(0, 0.06, 0), metal, Vector3.ZERO, null, 10, "LampBase")
	PropFactory.cyl(holder, 0.035, 0.05, 2.75, Vector3(0, 1.435, 0), metal, Vector3.ZERO, null, 8, "LampPole")
	PropFactory.box(holder, Vector3(0.10, 0.08, 0.72), Vector3(0.0, 2.82, -0.28), metal, Vector3.ZERO, null, "LampArm")
	PropFactory.box(holder, Vector3(0.26, 0.08, 0.38), Vector3(0.0, 2.79, -0.62), Color(0.30, 0.33, 0.36), Vector3.ZERO, null, "LampHead")
	var glow := PropFactory.mat(Color(1.0, 0.88, 0.62), 1.1, 0.4)
	world._flat_box(holder, Vector3(0.20, 0.035, 0.30), Vector3(0.0, 2.742, -0.62), Color(1.0, 0.88, 0.62), glow, "LampGlow")
	world._flat_box(holder, Vector3(0.045, 2.30, 0.02), Vector3(0.0, 1.35, -0.045), accent, null, "LampAccentStripe")

func add_lot_planter(world, root: Node3D, x: float, z: float, w: float, d: float, leaf: Color, variant: int, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = Vector3(x, 0.11, z)
	root.add_child(holder)
	PropFactory.box(holder, Vector3(w, 0.30, d), Vector3(0, 0.15, 0), Color(0.56, 0.58, 0.58), Vector3.ZERO, null, "PlanterBox")
	PropFactory.box(holder, Vector3(w + 0.06, 0.06, d + 0.06), Vector3(0, 0.285, 0), Color(0.66, 0.68, 0.67), Vector3.ZERO, null, "PlanterRim")
	var bush_name := "plant_bushDetailed" if w >= d else "plant_bushLarge"
	var filled := world._place_kenney_fit(holder, "nature", bush_name, w * 0.95, d * 0.95, 0.72, float(variant) * 35.0, Vector3(0, 0.29, 0)) != null
	if not filled:
		var p: Node3D = world._make_potted_plant(leaf, 0.62, variant)
		p.position = Vector3(0, 0.27, 0)
		holder.add_child(p)
