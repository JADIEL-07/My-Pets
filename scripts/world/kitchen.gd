extends Room
## Cocina: contra la pared del fondo la nevera, el gabinete (mezón + fregadero
## con muebles altos) y la cocina de fuegos; en el centro el comedor con seis
## sillas. Cada modelo se ajusta a su medida real (ancho, alto, fondo), venga de
## Blender a mano o de Hunyuan: el gatito (0,35 m) queda pequeño a su lado.
## La puerta al patio queda libre.

const FRIDGE := preload("res://assets/models/props/fridge.glb")
const CABINET := preload("res://assets/models/props/kitchen_cabinet.glb")
const COUNTER := preload("res://assets/models/props/kitchen_counter.glb")  # mezón a juego (hecho a mano)
const STOVE := preload("res://assets/models/props/stove.glb")
const TABLE := preload("res://assets/models/props/table.glb")
const CHAIR := preload("res://assets/models/props/chair.glb")


func _init() -> void:
	room_name = "Cocina"
	floor_color = Color(0.85, 0.85, 0.8)
	wall_color = Color(0.7, 0.9, 0.74)  # verde menta


func action_name() -> String:
	return "Comer"


var chairs: Array[ChairStation] = []


func action_name_for(player: CatPlayer) -> String:
	for c in chairs:
		if c.can_use(player):
			return "Sentarse"
	return action_name()


func interact(player: CatPlayer) -> bool:
	for c in chairs:
		if c.can_use(player):
			c.use(player)
			return true
	return false


func _build_props() -> void:
	# Medidas reales: ancho (x), alto (y), fondo (z). Los de pared van con la
	# parte de atrás contra la pared del fondo.
	_place(FRIDGE, "Fridge", Vector3(-3.3, 0, back(0.0)), Vector3(0.8, 1.85, 0.75), true)
	_place(COUNTER, "Counter", Vector3(-2.1, 0, back(0.0)), Vector3(1.01, 2.12, 0.67), true)
	_place(CABINET, "Cabinet", Vector3(-1.08, 0, back(0.0)), Vector3(1.04, 2.12, 0.67), true)
	_place(STOVE, "Stove", Vector3(-0.17, 0, back(0.0)), Vector3(0.78, 0.94, 0.72), true)
	# Sillas (Hunyuan, blender/props/chair_ai.blend): alrededor de donde irá la
	# mesa, en el centro de la cocina, mirando hacia ella
	_place(TABLE, "Table", Vector3(1.6, 0, 0.0), Vector3(1.2, 0.75, 0.8), false)
	for c in [[Vector3(1.6, 0, -0.75), 0.0], [Vector3(1.6, 0, 0.75), PI]]:
		_place(CHAIR, "Chair", c[0], Vector3(0.48, 0.9, 0.46), false)
		get_child(get_child_count() - 2).rotation.y = c[1]  # respaldo detrás del gato
		# punto para sentarse: el gato mira hacia la mesa
		var st := ChairStation.new()
		st.position = c[0]
		st.rotation.y = c[1]
		add_child(st)
		chairs.append(st)
	# Plato del gato en el suelo, delante de la cocina
	add_cylinder("CatBowl", 0.13, 0.06, Vector3(0.6, 0.03, back(1.1)), Color(0.95, 0.45, 0.5))
	add_cylinder("CatFood", 0.1, 0.02, Vector3(0.6, 0.065, back(1.1)), Color(0.6, 0.4, 0.25))


## Coloca un modelo escalado a 'size', apoyado en el suelo; si 'on_wall', con su
## parte de atrás en pos.z (si no, centrado en pos). Colisión exacta: el gatito
## puede pasar bajo la mesa y las sillas.
func _place(scene: PackedScene, node_name: String, pos: Vector3, size: Vector3, on_wall: bool) -> void:
	var model: Node3D = scene.instantiate()
	model.name = node_name
	add_child(model)
	var box := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var b := model.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	model.scale = size / box.size
	var s := model.scale
	var center := box.get_center() * s
	model.position = Vector3(pos.x - center.x, pos.y - box.position.y * s.y, pos.z - center.z)
	if on_wall:
		model.position.z = pos.z - box.position.z * s.z
	# Colisión simple (la malla de la IA tiene 40 000 caras: chocar con ella
	# hundía los FPS). Muebles: una caja. Comedor: solo el tablero, así el
	# gatito pasa por debajo de la mesa.
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	if on_wall:
		shape.size = size
		col.position = Vector3(pos.x, size.y / 2, pos.z + size.z / 2)
	elif node_name == "Chair":  # hasta el asiento (el gato se sienta encima)
		shape.size = Vector3(size.x, 0.44, size.z)
		col.position = Vector3(pos.x, 0.22, pos.z)
	else:
		shape.size = Vector3(size.x * 0.62, 0.08, size.z * 0.5)
		col.position = Vector3(pos.x, 0.74, pos.z)
	col.shape = shape
	body.add_child(col)
	add_child(body)
