extends Room
## Patio principal: espacio de juego al aire libre en el centro de la casa.
## Las habitaciones dan a él: dormitorio al fondo, cocina a la izquierda y
## baño a la derecha; delante hay una valla de madera.

const FENCE_HEIGHT := 1.0
## Hasta dónde llega el muro lateral: medio ancho de la cocina y el baño (8 m).
const SIDE_WALL_END := 4.0
const STONE_PATH := preload("res://assets/models/props/stone_path.glb")
const PATH_TILE := 1.6  # lado de cada losa del camino
const PATH_RELIEF := 0.05  # alto total del relieve de las piedras
const FENCE := preload("res://assets/models/props/fence.glb")
const GRASS := Color(0.56, 0.84, 0.24)  # el mismo verde que las losas de césped
const PATH := Color(0.78, 0.72, 0.6)
const WOOD := Color(0.62, 0.45, 0.3)
const TREE := preload("res://assets/models/props/tree.glb")
const GRASS_TEXTURE := preload("res://assets/textures/grass_patio.png")
const SWING := preload("res://assets/models/props/swing.glb")
const STONES := preload("res://assets/models/props/stones.glb")
const GRASS_TUFT := preload("res://assets/models/props/grass_tuft.glb")
const TREE_SCALE := 0.75  # árbol de maceta: 3,6 m de alto
const PLANTER := preload("res://assets/models/props/planter.glb")
const PLANTER_POS := Vector3(4.3, 0, -4.3)
const GRASS_REPEAT := 2.5  # metros que ocupa una copia de la textura
const TILE_SIZE := 2.0


func _init() -> void:
	room_name = "Patio"
	room_width = 14.0
	room_depth = 14.0
	room_height = 2.8  # muro de jardín: por debajo de los aleros del tejado
	has_ceiling = false
	floor_color = GRASS
	wall_color = Color(0.98, 0.8, 0.6)  # fachada de la casa: melocotón
	doors = {"back": 0.0, "left": 0.0, "right": 0.0}
	open_sides = ["front", "left", "right"]  # laterales: _build_side_walls + valla


func action_name() -> String:
	return "Jugar"


func _build_shell() -> void:
	super._build_shell()
	room_light.light_energy = 0.0  # al aire libre ilumina el sol
	_build_side_walls()
	_build_fence()


func _build_props() -> void:
	# Caminitos de piedra desde el centro hasta cada puerta
	_build_stone_paths()
	# El columpio es el único centro de atención del patio (blender/props/swing.blend)
	_build_swing()
	_build_tree()


## Columpio de dos asientos en el centro, sobre la plazoleta, mirando a la valla.
## Choca solo con las patas (el gato puede pasar por debajo de la viga).
func _build_swing() -> void:
	var swing: Node3D = SWING.instantiate()
	swing.name = "Swing"
	add_child(swing)
	var body := StaticBody3D.new()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var col := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.22
			cyl.height = 2.4
			col.shape = cyl
			col.position = Vector3(sx * 1.6, 1.2, sz * 0.6)
			body.add_child(col)
	swing.add_child(body)


## Árbol grande en el centro del patio (modelo de 4,8 m x TREE_SCALE).
## Colisión que sigue su forma (medida en blender/props/tree_ai.blend, en
## unidades del modelo): raíces anchas abajo, se estrecha y luego el tronco.
func _build_tree() -> void:
	var tree: Node3D = TREE.instantiate()
	tree.name = "Tree"
	tree.scale = Vector3.ONE * TREE_SCALE
	# en una maceta redonda de rocas (blender/props/planter.blend), al fondo a la
	# derecha del columpio, fuera de los caminos
	var planter: Node3D = PLANTER.instantiate()
	planter.name = "Planter"
	planter.position = PLANTER_POS
	add_child(planter)
	var pbody := StaticBody3D.new()
	var pcol := CollisionShape3D.new()
	var pcyl := CylinderShape3D.new()
	pcyl.radius = 1.25
	pcyl.height = 0.6
	pcol.shape = pcyl
	pcol.position.y = 0.3
	pbody.add_child(pcol)
	planter.add_child(pbody)
	tree.position = PLANTER_POS + Vector3(0, 0.5, 0)  # sobre la tierra de la maceta
	for node in tree.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m:
				m = m.duplicate()
				m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				mi.set_surface_override_material(s, m)
	add_child(tree)
	var body := StaticBody3D.new()
	var axis := Vector3(0.05, 0, 0.17)  # eje del tronco dentro del modelo
	# [radio, alto, centro y]: raíces, arranque y tronco hasta la copa
	for part in [[1.0, 0.3, 0.15], [0.66, 0.3, 0.45], [0.48, 1.4, 1.3]]:
		var cyl := CylinderShape3D.new()
		cyl.radius = part[0]
		cyl.height = part[1]
		var col := CollisionShape3D.new()
		col.shape = cyl
		col.position = axis + Vector3(0, part[2], 0)
		body.add_child(col)
	tree.add_child(body)


## Caminos de piedra en relieve (modelo de Hunyuan, assets/models/props/
## stone_path.glb): losas de 1,6 x 1,6 m con las piedras sobresaliendo unos
## 4 cm, desde el centro hasta cada puerta. Solo se ven; se pisa el suelo.
func _build_stone_paths() -> void:
	# caminos de dos losas de ancho (3,2 m) desde el centro hasta cada puerta
	var h := PATH_TILE / 2
	var spots: Array[Vector3] = []
	for a in [-h, h]:
		for b in [-h, h]:
			spots.append(Vector3(a, 0, b))
	for k in range(1, 4):
		var d := h + PATH_TILE * k
		for o in [-h, h]:
			spots.append_array([Vector3(o, 0, -d), Vector3(-d, 0, o), Vector3(d, 0, o)])
	for i in spots.size():
		var tile: Node3D = STONE_PATH.instantiate()
		add_child(tile)
		var box := AABB()
		var first := true
		for node in tile.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var b := tile.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		for node in tile.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			for k in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(k) as StandardMaterial3D
				if m:
					m = m.duplicate()
					m.metallic = 0.0  # Hunyuan lo exporta metálico: salía azulado
					m.roughness = 0.85
					mi.set_surface_override_material(k, m)
		var s := Vector3(PATH_TILE * 1.04 / box.size.x, PATH_RELIEF / box.size.y, PATH_TILE * 1.04 / box.size.z)
		tile.scale = s
		tile.rotation.y = PI * (i % 2)  # alternar para que no se repita igual
		tile.position = spots[i] + Vector3(0, -box.position.y * s.y - 0.012, 0)


## Piedras y matas de pasto (blender/props/stones.blend y grass_tuft.blend)
## repartidas por el césped, sin caer en los caminos, bajo el árbol ni junto a
## las paredes. Siempre en el mismo sitio (semilla fija). Solo decoran.
func _scatter_nature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var placed := 0
	var tries := 0
	while placed < 18 and tries < 2000:
		tries += 1
		var p := Vector3(rng.randf_range(-6.3, 6.3), 0, rng.randf_range(-6.3, 6.3))
		var on_path := absf(p.x) < 1.0 or absf(p.z) < 1.0
		if on_path or Vector2(p.x, p.z).length() < 3.0:
			continue
		var item: Node3D = STONES.instantiate()  # solo piedras (sin matas: se veía desordenado)
		item.position = p
		item.rotation.y = rng.randf() * TAU
		item.scale = Vector3.ONE * rng.randf_range(0.7, 1.4)
		add_child(item)
		# colisión: una cápsula baja del tamaño del grupito de piedras
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.24
		cyl.height = 0.18
		col.shape = cyl
		col.position.y = 0.09
		body.add_child(col)
		item.add_child(body)
		placed += 1


## Césped del patio en una sola pieza: el suelo de la sala lleva la textura del
## dibujo (assets/textures/grass_patio.png, sacada de la losa de Hunyuan en
## blender/props/grass_tile_ai.blend), repetida cada GRASS_REPEAT metros.
func _build_grass_floor() -> void:
	var floor_mesh := get_node("Floor") as MeshInstance3D
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = GRASS_TEXTURE
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / GRASS_REPEAT
	mat.roughness = 0.9
	floor_mesh.material_override = mat


## Valla de madera en el lado delantero (abierto): postes y dos travesaños.
func _build_fence() -> void:
	# Tramos de la valla de Hunyuan (blender/props/fence_ai.blend, 1 m de alto).
	# Frente entero y, en los laterales, desde el final de la cocina y el baño
	# hasta el frente (antes ahí seguía el muro).
	var z := room_depth / 2 - 0.1
	var half := room_width / 2 - 0.1
	_fence_run(Vector3(-room_width / 2, 0, z), Vector3(room_width / 2, 0, z), 5)
	for sx in [-1.0, 1.0]:
		_fence_run(Vector3(sx * half, 0, SIDE_WALL_END), Vector3(sx * half, 0, room_depth / 2), 2)


## Valla recta de 'from' a 'to' en 'segments' tramos, con una caja de colisión.
func _fence_run(from: Vector3, to: Vector3, segments: int) -> void:
	var dir := to - from
	var length := dir.length()
	var yaw := atan2(-dir.z, dir.x)  # el modelo va a lo largo de su X
	var seg_w := length / segments
	for i in segments:
		var part: Node3D = FENCE.instantiate()
		add_child(part)
		var box := AABB()
		var first := true
		for node in part.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var b := part.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		part.scale = Vector3(seg_w / box.size.x, FENCE_HEIGHT / box.size.y, 1.0)
		part.rotation.y = yaw
		var c := from + dir * ((i + 0.5) / segments)
		var off := Vector3(box.get_center().x * part.scale.x, 0, box.get_center().z).rotated(Vector3.UP, yaw)
		part.position = Vector3(c.x - off.x, -box.position.y * part.scale.y, c.z - off.z)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, FENCE_HEIGHT, 0.2)
	col.shape = shape
	col.position = (from + to) / 2 + Vector3(0, FENCE_HEIGHT / 2, 0)
	col.rotation.y = yaw
	body.add_child(col)
	add_child(body)


## Muros laterales del patio: solo a lo largo de la cocina y del baño (desde
## el fondo hasta SIDE_WALL_END), con el hueco de su puerta; el resto es valla.
func _build_side_walls() -> void:
	var h := room_height
	var x := room_width / 2 - WALL / 2
	var back_z := -room_depth / 2
	var door_a := -DOOR_WIDTH / 2
	var door_b := DOOR_WIDTH / 2
	for sx in [-1.0, 1.0]:
		var a_len := door_a - back_z
		add_box("SideWallA", Vector3(WALL, h, a_len), Vector3(sx * x, h / 2, back_z + a_len / 2), wall_color.darkened(0.08))
		var b_len := SIDE_WALL_END - door_b
		add_box("SideWallB", Vector3(WALL, h, b_len), Vector3(sx * x, h / 2, door_b + b_len / 2), wall_color.darkened(0.08))
		add_box("SideWallTop", Vector3(WALL, h - DOOR_HEIGHT, DOOR_WIDTH),
				Vector3(sx * x, DOOR_HEIGHT + (h - DOOR_HEIGHT) / 2, 0), wall_color.darkened(0.08))
