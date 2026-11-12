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
## Muebles que la mascota no puede atravesar al llevarla: Rect2 en el suelo
## (x, z, ancho, fondo). Se le suma el tamaño de la mascota.
var blockers: Array[Rect2] = []
## Muebles por encima de los que pasa elevándose (p. ej. la cama): {"rect": Rect2, "height": float}
var climbables: Array[Dictionary] = []
const PET_HALF := Vector2(0.22, 0.12)  # medio ancho y medio fondo de la mascota


## Ajusta el punto al que se lleva a la mascota: la saca de los muebles que
## bloquean y devuelve en 'y' cuánto debe subir para pasar por encima de otros.
func resolve_carry(point: Vector3) -> Vector3:
	var p := Vector2(point.x, point.z)
	for r in blockers:
		var g := r.grow_individual(PET_HALF.x, PET_HALF.y, PET_HALF.x, PET_HALF.y)
		if g.has_point(p):
			# empujar hacia el borde más cercano
			var d := [p.x - g.position.x, g.end.x - p.x, p.y - g.position.y, g.end.y - p.y]
			var i := d.find(d.min())
			match i:
				0: p.x = g.position.x
				1: p.x = g.end.x
				2: p.y = g.position.y
				3: p.y = g.end.y
	var lift := 0.0
	for c in climbables:
		var g: Rect2 = c.rect.grow(0.15)  # sube un poco antes de llegar al borde
		if g.has_point(p):
			lift = maxf(lift, c.height)
	return Vector3(p.x, lift, p.y)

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
