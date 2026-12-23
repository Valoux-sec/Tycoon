class_name GlbFit
extends RefCounted
## Utilitaires partagés des bibliothèques de GLB (APK, Kenney, Sculta) :
## mesure de l'emprise des maillages et mise à l'échelle au sol.

## Emprise des maillages dans le repère du parent de root (racine GLB incluse).
static func aabb_in_parent(root: Node3D) -> AABB:
	var out := AABB()
	var has_box := false
	var stack: Array = [[root, root.transform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node3D = item[0] as Node3D
		var xf: Transform3D = item[1] as Transform3D
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var box: AABB = xf * (node as MeshInstance3D).get_aabb()
			if has_box:
				out = out.merge(box)
			else:
				out = box
				has_box = true
		for child in node.get_children():
			if child is Node3D:
				stack.append([child, xf * (child as Node3D).transform])
	return out

## Agrandit ou réduit uniformément inst pour tenir dans (max_w, max_d, max_h) — 0 = non borné —
## puis le centre au sol (bas à y = 0). Renvoie false si l'emprise est vide.
static func fit_grounded(inst: Node3D, max_w: float, max_d: float, max_h: float) -> bool:
	var bb := aabb_in_parent(inst)
	if bb.size.y < 0.0001 or bb.size.x < 0.0001 or bb.size.z < 0.0001:
		return false
	var sc := max_h / bb.size.y
	if max_w > 0.0:
		sc = minf(sc, max_w / bb.size.x)
	if max_d > 0.0:
		sc = minf(sc, max_d / bb.size.z)
	inst.scale = inst.scale * sc
	bb = aabb_in_parent(inst)
	var center := bb.get_center()
	inst.position -= Vector3(center.x, bb.position.y, center.z)
	return true
