class_name Room
extends Node3D
## Base de todas las salas: construye piso, techo, paredes (con puertas hacia
## las salas vecinas), luz y colisiones para que el gato pueda recorrerlas.
## Cada sala hija sobrescribe _build_props() para agregar sus muebles.
## Los muebles son primitivas temporales hasta tener los modelos de Blender.

@export var room_name := "Sala"
@export var floor_color := Color(0.8, 0.7, 0.55)
@export var wall_color := Color(0.95, 0.9, 0.8)

const WIDTH := 6.0
const DEPTH := 5.0
const HEIGHT := 4.0
const WALL := 0.2
## Puerta entre salas: ancho, alto y posición (z) de su centro en la pared lateral.
const DOOR_WIDTH := 1.4
const DOOR_HEIGHT := 2.4
const DOOR_Z := 0.3
## Por debajo de esta altura un objeto no bloquea (alfombras, platos...).
const MIN_COLLIDE_HEIGHT := 0.08

## Medidas de esta sala (cada sala puede cambiarlas en _init).
var room_width := WIDTH
var room_height := HEIGHT
## La casa las activa antes de añadir la sala: puerta en la pared izquierda / derecha.
var door_left := false
var door_right := false

var room_light: OmniLight3D


func _ready() -> void:
	_build_shell()
	_build_props()


## ¿Está este punto global dentro de la sala (en planta)?
func contains(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x) <= room_width / 2.0 and absf(p.z) <= DEPTH / 2.0


func _build_shell() -> void:
	var w := room_width
	var h := room_height
	add_box("Floor", Vector3(w, 0.2, DEPTH), Vector3(0, -0.1, 0), floor_color)
	var ceiling := add_box("Ceiling", Vector3(w, 0.2, DEPTH), Vector3(0, h + 0.1, 0), wall_color.lightened(0.2))
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box("BackWall", Vector3(w, h, WALL), Vector3(0, h / 2, -DEPTH / 2 + WALL / 2), wall_color)
	add_box("FrontWall", Vector3(w, h, WALL), Vector3(0, h / 2, DEPTH / 2 - WALL / 2), wall_color)
	_side_wall("LeftWall", -w / 2 + WALL / 2, door_left)
	_side_wall("RightWall", w / 2 - WALL / 2, door_right)

	room_light = OmniLight3D.new()
	room_light.name = "RoomLight"
	room_light.position = Vector3(0, h - 0.5, 0)
	room_light.omni_range = maxf(w, DEPTH) * 1.4
	room_light.light_energy = 1.2
	add_child(room_light)


## Pared lateral; con puerta se arma con tres piezas (atrás, adelante y dintel).
func _side_wall(node_name: String, x: float, with_door: bool) -> void:
	var h := room_height
	var color := wall_color.darkened(0.08)
	if not with_door:
		add_box(node_name, Vector3(WALL, h, DEPTH), Vector3(x, h / 2, 0), color)
		return
	var door_back := DOOR_Z - DOOR_WIDTH / 2
	var door_front := DOOR_Z + DOOR_WIDTH / 2
	var back_len := door_back + DEPTH / 2
	var front_len := DEPTH / 2 - door_front
	add_box(node_name + "Back", Vector3(WALL, h, back_len), Vector3(x, h / 2, -DEPTH / 2 + back_len / 2), color)
	add_box(node_name + "Front", Vector3(WALL, h, front_len), Vector3(x, h / 2, DEPTH / 2 - front_len / 2), color)
	add_box(node_name + "Top", Vector3(WALL, h - DOOR_HEIGHT, DOOR_WIDTH),
			Vector3(x, DOOR_HEIGHT + (h - DOOR_HEIGHT) / 2, DOOR_Z), color)


## Sobrescribir en cada sala.
func _build_props() -> void:
	pass


## Acción de la tecla E en esta sala ("" si no hay). Sobrescribir.
func action_name() -> String:
	return ""


## Se llama cuando el gato entra / sale de la sala.
func on_enter() -> void:
	pass


func on_exit() -> void:
	pass


## La mascota se acostó en la cama de esta sala (true) o se levantó (false).
func pet_in_bed(_value: bool) -> void:
	pass


func add_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := _add_mesh(node_name, mesh, pos, color)
	if size.y >= MIN_COLLIDE_HEIGHT:
		var shape := BoxShape3D.new()
		shape.size = size
		_add_body(inst, shape)
	return inst


func add_cylinder(node_name: String, radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var inst := _add_mesh(node_name, mesh, pos, color)
	if height >= MIN_COLLIDE_HEIGHT:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		_add_body(inst, shape)
	return inst


func add_sphere(node_name: String, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	var inst := _add_mesh(node_name, mesh, pos, color)
	var shape := SphereShape3D.new()
	shape.radius = radius
	_add_body(inst, shape)
	return inst


## Colisión para un modelo importado (cama, mesita...): una forma por malla.
func add_model_collision(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.get_aabb().size.y < MIN_COLLIDE_HEIGHT:
			continue
		_add_body(mi, mi.mesh.create_convex_shape(true, true))


func _add_body(parent: Node3D, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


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
