class_name Room
extends Node3D
## Base de todas las salas: construye piso, paredes y luz.
## Cada sala hija sobrescribe _build_props() para agregar sus muebles.
## Los muebles son primitivas temporales hasta tener los modelos de Blender.

@export var room_name := "Sala"
@export var floor_color := Color(0.8, 0.7, 0.55)
@export var wall_color := Color(0.95, 0.9, 0.8)
## Si la mascota se puede girar 360° en esta sala.
@export var allows_spin := true
## Si la mascota se puede levantar y arrastrar por la sala.
@export var allows_move := false
## Hasta dónde se puede llevar a la mascota (|x|, z mínima, z máxima), ya
## descontado su tamaño, para que no atraviese las paredes.
var move_limit := Vector3(WIDTH / 2 - 0.55, -DEPTH / 2 + 0.5, 2.2)

const WIDTH := 6.0
const DEPTH := 5.0
const HEIGHT := 4.0

var room_light: OmniLight3D


func _ready() -> void:
	_build_shell()
	_build_props()


func _build_shell() -> void:
	add_box("Floor", Vector3(WIDTH, 0.2, DEPTH), Vector3(0, -0.1, 0), floor_color)
	add_box("BackWall", Vector3(WIDTH, HEIGHT, 0.2), Vector3(0, HEIGHT / 2, -DEPTH / 2), wall_color)
	add_box("LeftWall", Vector3(0.2, HEIGHT, DEPTH), Vector3(-WIDTH / 2, HEIGHT / 2, 0), wall_color.darkened(0.08))
	add_box("RightWall", Vector3(0.2, HEIGHT, DEPTH), Vector3(WIDTH / 2, HEIGHT / 2, 0), wall_color.darkened(0.08))

	room_light = OmniLight3D.new()
	room_light.name = "RoomLight"
	room_light.position = Vector3(0, HEIGHT - 0.5, 0.5)
	room_light.omni_range = 10.0
	room_light.light_energy = 1.2
	add_child(room_light)


## Sobrescribir en cada sala.
func _build_props() -> void:
	pass


## Se llama cuando la sala se vuelve visible / deja de serlo.
func on_enter() -> void:
	pass


func on_exit() -> void:
	pass


## La mascota se acostó en la cama de esta sala (true) o se levantó (false).
func pet_in_bed(_value: bool) -> void:
	pass


## Al soltar la mascota en 'point', ¿cae en un lugar especial (cama, etc.)?
## Devuelve {"position": Vector3, "rotation": float} o vacío si es suelo normal.
func drop_spot(_point: Vector3) -> Dictionary:
	return {}


func add_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add_mesh(node_name, mesh, pos, color)


func add_cylinder(node_name: String, radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return _add_mesh(node_name, mesh, pos, color)


func add_sphere(node_name: String, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	return _add_mesh(node_name, mesh, pos, color)


func _add_mesh(node_name: String, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.surface_set_material(0, mat)
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.position = pos
	add_child(inst)
	return inst
