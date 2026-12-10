extends Room
## Patio principal: espacio de juego al aire libre en el centro de la casa.
## Las habitaciones dan a él: dormitorio al fondo, cocina a la izquierda y
## baño a la derecha; delante hay una valla de madera.

const FENCE_HEIGHT := 1.2
const GRASS := Color(0.56, 0.84, 0.24)  # el mismo verde que las losas de césped
const PATH := Color(0.78, 0.72, 0.6)
const WOOD := Color(0.62, 0.45, 0.3)
const TREE := preload("res://assets/models/props/tree.glb")
const GRASS_TEXTURE := preload("res://assets/textures/grass_patio.png")
const STONES := preload("res://assets/models/props/stones.glb")
const GRASS_TUFT := preload("res://assets/models/props/grass_tuft.glb")
const TREE_SCALE := 2.0  # árbol gigante: 9,6 m de alto
const GRASS_REPEAT := 2.5  # metros que ocupa una copia de la textura
const TILE_SIZE := 2.0


func _init() -> void:
	room_name = "Patio"
	room_width = 14.0
	room_depth = 14.0
	has_ceiling = false
	floor_color = GRASS
	wall_color = Color(0.96, 0.92, 0.84)  # fachada de la casa
	doors = {"back": 0.0, "left": 0.0, "right": 0.0}
	open_sides = ["front"]


func action_name() -> String:
	return "Jugar"


func _build_shell() -> void:
	super._build_shell()
	room_light.light_energy = 0.0  # al aire libre ilumina el sol
	_build_fence()


func _build_props() -> void:
	# Caminitos de piedra desde el centro hasta cada puerta
	add_box("PathBack", Vector3(1.6, 0.02, 6.2), Vector3(0, 0.01, -3.8), PATH)
	add_box("PathLeft", Vector3(6.2, 0.02, 1.6), Vector3(-3.8, 0.01, 0), PATH)
	add_box("PathRight", Vector3(6.2, 0.02, 1.6), Vector3(3.8, 0.01, 0), PATH)
	add_cylinder("Plaza", 1.8, 0.02, Vector3(0, 0.012, 0), PATH)
	_build_grass_floor()
	_scatter_nature()
	# Un árbol gigante en el centro del patio (modelo de 4,8 m x TREE_SCALE): choca solo el tronco
	for corner in [Vector3.ZERO]:
		var tree: Node3D = TREE.instantiate()
		tree.name = "Tree"
		tree.position = corner
		tree.scale = Vector3.ONE * TREE_SCALE
		for node in tree.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m:
					m = m.duplicate()
					m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					mi.set_surface_override_material(s, m)
		tree.rotation.y = corner.x * 0.7 + corner.z  # cada árbol girado distinto
		add_child(tree)
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.35
		trunk.height = 2.6
		col.shape = trunk
		col.position.y = 1.3
		body.add_child(col)
		tree.add_child(body)
	# Juguetes
	# Juguetes a la medida del gatito
	add_box("ToyBox", Vector3(0.6, 0.4, 0.45), Vector3(-3.5, 0.2, 3.8), Color(0.9, 0.3, 0.3))
	add_sphere("ToyBlock", 0.07, Vector3(-3.4, 0.47, 3.8), Color(0.3, 0.5, 1.0))
	add_sphere("Ball", 0.12, Vector3(2.6, 0.12, 2.4), Color(1.0, 0.8, 0.1))
	# Banco de madera
	add_box("Bench", Vector3(2.0, 0.45, 0.6), Vector3(3.4, 0.225, 4.6), WOOD)


## Piedras y matas de pasto (blender/props/stones.blend y grass_tuft.blend)
## repartidas por el césped, sin caer en los caminos, bajo el árbol ni junto a
## las paredes. Siempre en el mismo sitio (semilla fija). Solo decoran.
func _scatter_nature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 2000:
		tries += 1
		var p := Vector3(rng.randf_range(-6.3, 6.3), 0, rng.randf_range(-6.3, 6.3))
		var on_path := absf(p.x) < 1.0 or absf(p.z) < 1.0
		if on_path or Vector2(p.x, p.z).length() < 3.0:
			continue
		var is_stone := placed % 4 == 0  # una piedra por cada tres matas
		var item: Node3D = (STONES if is_stone else GRASS_TUFT).instantiate()
		item.position = p
		item.rotation.y = rng.randf() * TAU
		item.scale = Vector3.ONE * rng.randf_range(0.7, 1.4)
		add_child(item)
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
	var z := room_depth / 2 - 0.1
	var half := room_width / 2
	var x := -half
	while x <= half + 0.01:
		add_box("FencePost", Vector3(0.12, FENCE_HEIGHT, 0.12), Vector3(x, FENCE_HEIGHT / 2, z), WOOD)
		x += 1.0
	for y in [0.4, 0.95]:
		add_box("FenceRail", Vector3(room_width, 0.1, 0.06), Vector3(0, y, z), WOOD.darkened(0.1))
