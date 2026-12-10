extends Room
## Cocina: contra la pared del fondo la nevera, el gabinete (mezón + fregadero
## con muebles altos) y la cocina de fuegos; en el centro el comedor con seis
## sillas. Modelos hechos en Blender (blender/props/*.blend), a tamaño real:
## el gatito (0,35 m) queda pequeño a su lado. La puerta al patio queda libre.

const FRIDGE := preload("res://assets/models/props/fridge.glb")
const CABINET := preload("res://assets/models/props/kitchen_cabinet.glb")
const STOVE := preload("res://assets/models/props/stove.glb")
const DINING := preload("res://assets/models/props/dining_set.glb")


func _init() -> void:
	room_name = "Cocina"
	floor_color = Color(0.85, 0.85, 0.8)
	wall_color = Color(0.75, 0.9, 0.8)


func action_name() -> String:
	return "Comer"


func _build_props() -> void:
	# Los modelos de pared tienen la parte de atrás en z = 0 y el frente hacia +Z.
	_place(FRIDGE, "Fridge", Vector3(-3.3, 0, back(0.0)))  # 0,75 m de ancho
	_place(CABINET, "Cabinet", Vector3(-1.6, 0, back(0.0)))  # 2,04 m: mezón a la izquierda
	_place(STOVE, "Stove", Vector3(-0.17, 0, back(0.0)))  # 0,78 m, junto al fregadero
	_place(DINING, "Dining", Vector3(1.6, 0, 0.0))  # mesa 1,6 x 0,9 m con 6 sillas
	# Plato del gato en el suelo, delante de la cocina
	add_cylinder("CatBowl", 0.13, 0.06, Vector3(0.6, 0.03, back(1.1)), Color(0.95, 0.45, 0.5))
	add_cylinder("CatFood", 0.1, 0.02, Vector3(0.6, 0.065, back(1.1)), Color(0.6, 0.4, 0.25))


## Coloca un modelo con colisión exacta (el gatito puede pasar bajo la mesa).
func _place(scene: PackedScene, node_name: String, pos: Vector3) -> void:
	var model: Node3D = scene.instantiate()
	model.name = node_name
	model.position = pos
	add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = mi.mesh.create_trimesh_shape()
		body.add_child(col)
		mi.add_child(body)
