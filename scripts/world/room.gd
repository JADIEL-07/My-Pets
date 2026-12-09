class_name Room
extends Node3D
## Base de todas las salas: construye piso, techo, paredes (con puertas donde
## haga falta), luz y colisiones para que el gato pueda recorrerlas.
## Cada sala hija sobrescribe _build_props() para agregar sus muebles.
## En coordenadas de la sala la puerta principal está en la pared delantera
## (+Z); la casa gira cada sala para que esa puerta dé al patio.

@export var room_name := "Sala"
@export var floor_color := Color(0.8, 0.7, 0.55)
@export var wall_color := Color(0.95, 0.9, 0.8)

const WALL := 0.2
const DOOR_WIDTH := 1.6
const DOOR_HEIGHT := 2.6
## Por debajo de esta altura un objeto no bloquea (alfombras, platos...).
const MIN_COLLIDE_HEIGHT := 0.08

## Medidas de esta sala (cada sala puede cambiarlas en _init).
var room_width := 8.0
var room_depth := 7.0
var room_height := 4.0
var has_ceiling := true
## Paredes con puerta: "front", "back", "left", "right" -> desplazamiento del
## centro de la puerta a lo largo de la pared (0 = centrada).
var doors := {"front": 0.0}
## Paredes que no se construyen (las pone otra pieza, p. ej. la valla del patio).
var open_sides: Array[String] = []

var room_light: OmniLight3D


func _ready() -> void:
	_build_shell()
	_build_props()


## ¿Está este punto global dentro de la sala (en planta)?
func contains(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x) <= room_width / 2.0 and absf(p.z) <= room_depth / 2.0


func _build_shell() -> void:
	var w := room_width
	var d := room_depth
	var h := room_height
	add_box("Floor", Vector3(w, 0.2, d), Vector3(0, -0.1, 0), floor_color)
	if has_ceiling:
		var ceiling := add_box("Ceiling", Vector3(w, 0.2, d), Vector3(0, h + 0.1, 0), wall_color.lightened(0.2))
		ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var side_color := wall_color.darkened(0.08)
	# pared delantera/trasera: a lo largo de X; laterales: a lo largo de Z
	_wall("back", Vector3(0, 0, -d / 2 + WALL / 2), w, false, wall_color)
	_wall("front", Vector3(0, 0, d / 2 - WALL / 2), w, false, wall_color)
	_wall("left", Vector3(-w / 2 + WALL / 2, 0, 0), d, true, side_color)
	_wall("right", Vector3(w / 2 - WALL / 2, 0, 0), d, true, side_color)

	room_light = OmniLight3D.new()
	room_light.name = "RoomLight"
	room_light.position = Vector3(0, h - 0.5, 0)
	room_light.omni_range = maxf(w, d) * 1.2
	room_light.light_energy = 1.3
	add_child(room_light)


## Pared de largo 'length' centrada en 'center' (a lo largo de Z si 'along_z').
## Con puerta se arma con tres piezas: a cada lado del hueco y el dintel.
func _wall(side: String, center: Vector3, length: float, along_z: bool, color: Color) -> void:
	if side in open_sides:
		return
	var h := room_height
	var node_name := side.capitalize() + "Wall"
	var size_of := func(l: float, height: float) -> Vector3:
		return Vector3(WALL, height, l) if along_z else Vector3(l, height, WALL)
	var at := func(offset: float, y: float) -> Vector3:
		return center + (Vector3(0, y, offset) if along_z else Vector3(offset, y, 0))
	if not doors.has(side):
		add_box(node_name, size_of.call(length, h), at.call(0.0, h / 2), color)
		return
	var c: float = doors[side]
	var a := -length / 2
	var b := c - DOOR_WIDTH / 2
	var e := c + DOOR_WIDTH / 2
	var f := length / 2
	add_box(node_name + "A", size_of.call(b - a, h), at.call((a + b) / 2, h / 2), color)
	add_box(node_name + "B", size_of.call(f - e, h), at.call((e + f) / 2, h / 2), color)
	add_box(node_name + "Top", size_of.call(DOOR_WIDTH, h - DOOR_HEIGHT),
			at.call(c, DOOR_HEIGHT + (h - DOOR_HEIGHT) / 2), color)


## Sobrescribir en cada sala.
func _build_props() -> void:
	pass


## Acción de la tecla E en esta sala ("" si no hay). Sobrescribir.
func action_name() -> String:
	return ""


## Texto de la tecla E según dónde está el gato (p. ej. junto a un mueble).
func action_name_for(_player: CatPlayer) -> String:
	return action_name()


## La tecla E junto a un mueble que se puede usar: devuelve true si lo usó.
func interact(_player: CatPlayer) -> bool:
	return false


## Se llama cuando el gato entra / sale de la sala.
func on_enter() -> void:
	pass


func on_exit() -> void:
	pass


## La mascota se acostó en la cama de esta sala (true) o se levantó (false).
func pet_in_bed(_value: bool) -> void:
	pass


## Posición de un mueble pegado a la pared del fondo: 'from_back' metros
## desde la cara interior de esa pared.
func back(from_back: float) -> float:
	return -room_depth / 2 + WALL + from_back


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
