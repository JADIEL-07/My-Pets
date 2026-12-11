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
## Hueco en la pared: 8 cm más ancho que el interior del marco (1,6 m), así el
## canto de la pared queda escondido dentro de las jambas (antes asomaba).
const DOOR_WIDTH := 1.68
## Alto del hueco. El modelo de la puerta mide 2,6 m de hoja y su arco llega a
## 3,06 m: se escala a esta altura para que el arco (2,71 m) quede por debajo
## del techo (2,8 m) y no lo atraviese.
const DOOR_HEIGHT := 2.3
const DOOR_MODEL_HEIGHT := 2.6
## Por debajo de esta altura un objeto no bloquea (alfombras, platos...).
const MIN_COLLIDE_HEIGHT := 0.08

## Medidas de esta sala (cada sala puede cambiarlas en _init).
var room_width := 8.0
var room_depth := 7.0
var room_height := 2.8  # igual que la fachada de la casa: el tejado apoya en ella
var has_ceiling := true
## Si la sala pone su propio tejado (la casa lo desactiva para poner uno común).
var own_roof := true
## Color de las caras de fuera de la casa (la casa lo pone igual que la
## fachada); transparente = la pared es igual por dentro y por fuera.
var exterior_color := Color.TRANSPARENT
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
	if has_ceiling:
		_decorate_walls()

	if has_ceiling:
		if own_roof:
			_build_roof()
		if doors.has("front"):
			_build_door(Vector3(doors["front"], 0, d / 2 - WALL / 2))

	room_light = OmniLight3D.new()
	room_light.name = "RoomLight"
	room_light.position = Vector3(0, h - 0.5, 0)
	room_light.omni_range = maxf(w, d) * 1.2
	room_light.light_energy = 1.3
	add_child(room_light)


## Puerta de la habitación (hecha a mano según el dibujo, blender/props/door.blend,
## a tamaño real: hueco de 1,6 x 2,6 m):
## el marco crema en el hueco de la pared delantera y la hoja abierta hacia
## dentro, girada sobre su bisagra, para que el gato pueda pasar.
const DOOR_MODEL := preload("res://assets/models/props/door.glb")
const DOOR_OPEN_DEG := 100.0
const DOOR_USE_DISTANCE := 1.4
var _door_leaf: Node3D
var _door_center := Vector3.ZERO
var _door_open := true


func _build_door(center: Vector3) -> void:
	var door: Node3D = DOOR_MODEL.instantiate()
	door.name = "Door"
	door.position = center  # el marco abraza la pared por los dos lados
	door.scale.y = DOOR_HEIGHT / DOOR_MODEL_HEIGHT
	# sin caras en el mismo plano que las paredes (parpadeaban): el marco es un
	# poco más ancho que el hueco, más hondo que la pared del cuarto y la del
	# patio juntas, y despegado 2 mm del suelo
	var frame := door.find_child("Marco", true, false) as Node3D
	if frame:  # solo el marco: si se escala la hoja, al abrirse se alarga
		frame.scale = Vector3(1.0, 1.0, 2.3)
	door.position.y = 0.002
	add_child(door)
	_door_leaf = door.find_child("Hoja", true, false) as Node3D
	if _door_leaf == null:
		return
	_door_leaf.rotation.y = deg_to_rad(DOOR_OPEN_DEG)  # empieza abierta hacia dentro
	# colisión de la hoja (gira con ella): con la puerta cerrada no se pasa
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.56, 2.58, 0.1)
	col.shape = shape
	col.position = Vector3(0.8, 1.29, 0)  # la bisagra es el origen de la hoja
	body.add_child(col)
	_door_leaf.add_child(body)
	_door_center = door.position


## ¿Está el gato junto a la puerta (por dentro o por fuera)?
func near_door(player: CatPlayer) -> bool:
	return _door_leaf != null and player.global_position.distance_to(to_global(_door_center)) < DOOR_USE_DISTANCE


func door_is_open() -> bool:
	return _door_open


## Abre o cierra la puerta girando la hoja sobre la bisagra.
func toggle_door() -> void:
	_door_open = not _door_open
	var target := deg_to_rad(DOOR_OPEN_DEG if _door_open else 0.0)
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
			.tween_property(_door_leaf, "rotation:y", target, 0.6)


## Tejado a dos aguas (triangular) sobre el techo: dos faldones de tejas que
## suben desde la pared delantera y la trasera hasta la cumbrera, con alero, y
## los hastiales (triángulos de pared) cerrando los lados. Solo se ve desde fuera.
const ROOF_RISE := 2.2  # altura de la cumbrera sobre el techo
const ROOF_OVERHANG := 0.45
const ROOF_THICK := 0.18
const ROOF_COLOR := Color(0.78, 0.33, 0.22)  # teja roja
const RIDGE_COLOR := Color(0.6, 0.24, 0.17)


func _build_roof() -> void:
	var w := room_width + ROOF_OVERHANG * 2
	var half_d := room_depth / 2 + ROOF_OVERHANG
	var base := room_height + 0.2
	var slope := atan2(ROOF_RISE, room_depth / 2)
	var slab_len := half_d / cos(slope)
	for s in [-1.0, 1.0]:  # faldón trasero y delantero
		var slab := add_box("RoofSlab", Vector3(w, ROOF_THICK, slab_len),
				Vector3(0, base + (ROOF_RISE - ROOF_OVERHANG * tan(slope)) / 2, s * half_d / 2.0), ROOF_COLOR)
		slab.rotation.x = s * slope
		# hileras de tejas: listones algo más oscuros a lo largo del faldón
		var rows := int(slab_len / 0.5)
		for i in rows:
			var t := (i + 0.5) / rows
			var row := add_box("RoofTiles", Vector3(w, 0.05, 0.08),
					slab.position + Vector3(0, ROOF_THICK / 2 + 0.02, (t - 0.5) * slab_len).rotated(Vector3.RIGHT, s * slope),
					ROOF_COLOR.darkened(0.15))
			row.rotation.x = s * slope
	add_box("RoofRidge", Vector3(w + 0.1, 0.22, 0.3), Vector3(0, base + ROOF_RISE + 0.05, 0), RIDGE_COLOR)
	for side in [-1.0, 1.0]:  # hastiales
		var gable := MeshInstance3D.new()
		gable.name = "Gable"
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x: float = side * (room_width / 2 - WALL / 2)
		var a := Vector3(x, base, -room_depth / 2)
		var b := Vector3(x, base, room_depth / 2)
		var c := Vector3(x, base + ROOF_RISE, 0)
		st.set_normal(Vector3(side, 0, 0))
		for v in ([a, c, b] if side > 0 else [a, b, c]):
			st.add_vertex(v)
		gable.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wall_color.darkened(0.05)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		gable.material_override = mat
		add_child(gable)


## Decoración de las paredes de dentro: papel pintado con huellitas y
## corazones (assets/textures/wallpaper_paws.png) teñido del color del cuarto,
## zócalo blanco abajo y una franja de color más fuerte arriba.
const WALLPAPER := preload("res://assets/textures/wallpaper_paws.png")
const WALLPAPER_REPEAT := 1.3  # metros que ocupa una copia del dibujo
const SKIRT_H := 0.14
const STRIPE_H := 0.1
const STRIPE_Y := 0.35  # distancia de la franja al techo


func _decorate_walls() -> void:
	for node in get_children():
		var n := String(node.name)
		if n.ends_with("Outside") or not (n.contains("Wall")):
			continue
		var mi := node as MeshInstance3D
		var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
		mat.albedo_texture = WALLPAPER
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE / WALLPAPER_REPEAT
	var w := room_width
	var d := room_depth
	var inner := WALL + 0.015
	var stripe := wall_color.darkened(0.25)
	var skirt := Color(1, 1, 1)
	# fondo y laterales enteros; delante, a los dos lados de la puerta
	var runs := [
		[Vector3(0, 0, -d / 2 + inner), w - WALL * 2, false],
		[Vector3(-w / 2 + inner, 0, 0), d - WALL * 2, true],
		[Vector3(w / 2 - inner, 0, 0), d - WALL * 2, true],
	]
	if doors.has("front"):
		var c: float = doors["front"]
		var left_len := (c - DOOR_WIDTH / 2) - (-w / 2 + WALL)
		var right_len := (w / 2 - WALL) - (c + DOOR_WIDTH / 2)
		runs.append([Vector3(-w / 2 + WALL + left_len / 2, 0, d / 2 - inner), left_len, false])
		runs.append([Vector3(w / 2 - WALL - right_len / 2, 0, d / 2 - inner), right_len, false])
	else:
		runs.append([Vector3(0, 0, d / 2 - inner), w - WALL * 2, false])
	for r in runs:
		var pos: Vector3 = r[0]
		var length: float = r[1]
		var size := Vector3(0.03, 1, length) if r[2] else Vector3(length, 1, 0.03)
		var sk := _add_mesh("Skirting", _box_mesh(size * Vector3(1, SKIRT_H, 1)), pos + Vector3(0, SKIRT_H / 2, 0), skirt)
		sk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var st := _add_mesh("Stripe", _box_mesh(size * Vector3(1, STRIPE_H, 1)), pos + Vector3(0, room_height - STRIPE_Y, 0), stripe)
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
		# cara de fuera con el color de la fachada (capa fina pegada por fuera)
		if exterior_color.a > 0.0 and side != "front":
			var out := center.normalized() * (WALL / 2 + 0.01)
			var skin := Vector3(0.02, h, length + WALL * 2) if along_z else Vector3(length + WALL * 2, h, 0.02)
			var mi := _add_mesh(node_name + "Outside", _box_mesh(skin), center + out + Vector3(0, h / 2, 0), exterior_color)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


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
