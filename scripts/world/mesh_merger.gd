class_name MeshMerger
## Junta en una sola malla por material las piezas simples que no se mueven
## (paredes, techo, tejas, zócalos, cajas de muebles provisionales...). Cada
## caja suelta era una llamada de dibujo: así la casa pasa de cientos a pocas.
## Solo toca mallas primitivas (BoxMesh, CylinderMesh, SphereMesh...) visibles;
## los modelos importados, las puertas y lo que se anima se quedan como están.
## Las colisiones no cambian (son nodos aparte).

## Nombres de nodos cuyo contenido no se junta (se mueven o cambian).
const SKIP := ["Door", "Hoja", "Water", "Mirror", "Glass", "Foam", "SleepCover", "Toothbrush", "Shower", "Swing"]


static func merge(root: Node3D) -> int:
	var groups := {}  # clave de material -> [material, [ [mesh, transform], ... ]]
	var merged := 0
	for node in _collect(root):
		var mi := node as MeshInstance3D
		var mat := mi.material_override
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
		var key := _key(mat)
		if not groups.has(key):
			groups[key] = [mat, []]
		groups[key][1].append([mi.mesh, root.global_transform.affine_inverse() * mi.global_transform])
		mi.visible = false
		merged += 1
	for key in groups:
		var entry: Array = groups[key]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in entry[1]:
			st.append_from(part[0], 0, part[1])
		var out := MeshInstance3D.new()
		out.name = "Merged"
		out.mesh = st.commit()
		out.material_override = entry[0]
		root.add_child(out)
	return merged


static func _collect(node: Node) -> Array:
	var out := []
	for child in node.get_children():
		var skip := false
		for s in SKIP:
			if String(child.name).begins_with(s):
				skip = true
		if skip:
			continue
		if child is MeshInstance3D and child.visible and (child as MeshInstance3D).mesh is PrimitiveMesh:
			out.append(child)
		out.append_array(_collect(child))
	return out


## Materiales iguales (mismo color, textura y ajustes) comparten grupo aunque
## sean recursos distintos.
static func _key(mat: Material) -> String:
	if mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		return "%s|%s|%s|%s|%s|%s|%s" % [m.albedo_color, m.albedo_texture, m.uv1_triplanar, m.uv1_scale,
				m.transparency, m.cull_mode, m.emission_enabled]
	return str(mat.get_instance_id()) if mat else "none"
