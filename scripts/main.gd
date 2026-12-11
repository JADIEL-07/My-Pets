extends Node3D
## Escena principal: la casa en 3D. El patio está en el centro y cada
## habitación da a él por su puerta: dormitorio al fondo, cocina a la
## izquierda y baño a la derecha. El gato se controla con WASD y ratón.

const PATIO := preload("res://scenes/world/rooms/patio.tscn")
## Habitaciones alrededor del patio: escena, lado del patio en el que va
## (dirección hacia fuera) y giro para que su puerta (+Z) mire al patio.
const ROOMS_AROUND := [
	[preload("res://scenes/world/rooms/bedroom.tscn"), Vector3(0, 0, -1), 0.0],
	[preload("res://scenes/world/rooms/kitchen.tscn"), Vector3(-1, 0, 0), PI / 2],
	[preload("res://scenes/world/rooms/bathroom.tscn"), Vector3(1, 0, 0), -PI / 2],
]
const CONTROLS_TEXT := "WASD moverse · Shift correr · Espacio saltar · Ratón mirar · V cámara · Clic acariciar · Esc soltar ratón"

var rooms: Array[Room] = []
var stats: PetStats
var current := -1

@onready var player: CatPlayer = $Player
@onready var title_label: Label = $UI/Title
@onready var action_label: Label = $UI/ActionHint
@onready var controls_label: Label = $UI/Controls


func _ready() -> void:
	var patio: Room = PATIO.instantiate()
	$Rooms.add_child(patio)
	rooms.append(patio)
	for entry in ROOMS_AROUND:
		var room: Room = entry[0].instantiate()
		var side: Vector3 = entry[1]
		# pegada a la pared del patio: medio patio + media habitación
		var patio_half := patio.room_depth / 2.0 if side.z != 0 else patio.room_width / 2.0
		room.position = side * (patio_half + room.room_depth / 2.0)
		room.rotation.y = entry[2]
		room.own_roof = false  # la casa pone un tejado común (_build_house_roof)
		$Rooms.add_child(room)
		rooms.append(room)
	_build_house_roof(patio.room_width / 2.0, rooms[1].room_depth, rooms[1].room_width, rooms[1].room_height)
	_build_surroundings()
	controls_label.text = CONTROLS_TEXT
	controls_label.visible = false
	player.interact_pressed.connect(_on_interact)
	# necesidades de la mascota y la interfaz
	stats = PetStats.new()
	stats.name = "PetStats"
	add_child(stats)
	player.stats = stats
	var hud := Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.setup(stats)
	hud.action_pressed.connect(_on_interact)
	hud.feed_pressed.connect(func():
		stats.care("hunger", 25.0)
		player.pet.happy())
	hud.camera_pressed.connect(func(): player.set_first_person(not player.first_person))
	title_label.position.y = 96  # nombre de la sala debajo de las barras


## Una sola casa en U alrededor del patio: rellena las esquinas entre
## habitaciones con dos bloques cerrados y pone un tejado a dos aguas común:
## el ala del fondo (dormitorio y esquinas) de punta a punta, y las alas de
## los lados (cocina y baño) que se unen a ella.
const ROOF_RISE := 2.4
const ROOF_OVERHANG := 0.5
const ROOF_THICK := 0.2
const ROOF_COLOR := Color(0.78, 0.33, 0.22)
const HOUSE_WALL := Color(0.96, 0.92, 0.84)


func _build_house_roof(patio_half: float, wing_depth: float, wing_len: float, wall_h: float) -> void:
	var house := Node3D.new()
	house.name = "HouseRoof"
	add_child(house)
	var outer := patio_half + wing_depth  # borde exterior de la casa
	var mid := patio_half + wing_depth / 2  # eje de cada ala
	var base := wall_h + 0.2
	# esquinas del fondo: bloques cerrados que unen dormitorio con cocina y baño
	for sx in [-1.0, 1.0]:
		_solid(house, Vector3(wing_depth, wall_h + 0.2, wing_depth), Vector3(sx * mid, (wall_h + 0.2) / 2, -mid), HOUSE_WALL)
	# ala del fondo: de un extremo de la casa al otro (cumbrera a lo largo de X)
	_gable_roof(house, Vector3(0, base, -mid), outer * 2, wing_depth, true, [true, true])
	# alas de los lados: cumbrera a lo largo de Z, desde la cumbrera del fondo hasta el frente
	var side_end := wing_len / 2  # frente de las alas (z)
	var side_len := side_end + mid
	for sx in [-1.0, 1.0]:
		_gable_roof(house, Vector3(sx * mid, base, (side_end - mid) / 2), side_len, wing_depth, false, [false, true])


## Tejado a dos aguas de 'length' a lo largo de su cumbrera y 'depth' de ancho.
## 'gables' dice en qué extremos (inicio, fin) se cierra con un hastial.
func _gable_roof(parent: Node3D, center: Vector3, length: float, depth: float, along_x: bool, gables: Array) -> void:
	var roof := Node3D.new()
	roof.position = center
	if not along_x:
		roof.rotation.y = PI / 2
	parent.add_child(roof)
	var half_d := depth / 2 + ROOF_OVERHANG
	var slope := atan2(ROOF_RISE, depth / 2)
	var slab_len := half_d / cos(slope)
	var w := length + ROOF_OVERHANG * 2
	for s in [-1.0, 1.0]:
		var c := Vector3(0, (ROOF_RISE - ROOF_OVERHANG * tan(slope)) / 2, s * half_d / 2.0)
		var slab := _solid(roof, Vector3(w, ROOF_THICK, slab_len), c, ROOF_COLOR)
		slab.rotation.x = s * slope
		var rows := int(slab_len / 0.45)
		for i in rows:
			var t := (i + 0.5) / rows
			var row := _solid(roof, Vector3(w, 0.06, 0.09),
					c + Vector3(0, ROOF_THICK / 2 + 0.02, (t - 0.5) * slab_len).rotated(Vector3.RIGHT, s * slope),
					ROOF_COLOR.darkened(0.15), false)
			row.rotation.x = s * slope
	_solid(roof, Vector3(w + 0.1, 0.24, 0.34), Vector3(0, ROOF_RISE + 0.05, 0), ROOF_COLOR.darkened(0.3), false)
	for k in 2:
		if not gables[k]:
			continue
		var x := (-1.0 if k == 0 else 1.0) * length / 2
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector3(x, 0, -depth / 2), Vector3(x, ROOF_RISE, 0), Vector3(x, 0, depth / 2)]:
			st.add_vertex(v)
		st.generate_normals()
		var gable := MeshInstance3D.new()
		gable.mesh = st.commit()
		var mat := _flat(HOUSE_WALL)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		gable.material_override = mat
		roof.add_child(gable)


func _solid(parent: Node3D, size: Vector3, pos: Vector3, color: Color, collide := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _flat(color)
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi


## Alrededores de la casa: un prado grande (el suelo ya no acaba en el vacío),
## un anillo de árboles y colinas suaves a lo lejos. Solo decoran.
const SURROUND_TREE := preload("res://assets/models/props/tree.glb")
const MEADOW := Color(0.5, 0.78, 0.32)


func _build_surroundings() -> void:
	var world := Node3D.new()
	world.name = "Surroundings"
	add_child(world)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	ground.mesh = plane
	ground.position.y = -0.03  # justo bajo los suelos de las salas
	ground.material_override = _flat(MEADOW)
	world.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# árboles en anillo alrededor de la casa (la casa ocupa unos 30 x 22 m)
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(28.0, 40.0)
		var tree: Node3D = SURROUND_TREE.instantiate()
		tree.position = Vector3(cos(a) * r, 0, sin(a) * r - 3.0)
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * rng.randf_range(1.0, 1.6)
		world.add_child(tree)
	# colinas: medias esferas aplastadas, de verdes distintos
	for i in 9:
		var a := TAU * i / 9.0 + 0.3
		var hill := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		hill.mesh = sphere
		var rad := rng.randf_range(22.0, 34.0)
		hill.scale = Vector3(rad, rng.randf_range(6.0, 11.0), rad * 0.8)
		hill.position = Vector3(cos(a) * 85, -1.0, sin(a) * 85)
		hill.material_override = _flat(MEADOW.darkened(rng.randf_range(0.0, 0.25)))
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(hill)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	return mat


func _process(_delta: float) -> void:
	for i in rooms.size():
		if i != current and rooms[i].contains(player.global_position):
			_enter_room(i)
			break
	_update_action_hint()


func _enter_room(index: int) -> void:
	if current >= 0:
		rooms[current].on_exit()
	current = index
	rooms[current].on_enter()
	title_label.text = rooms[current].room_name


func _update_action_hint() -> void:
	if player.station != null:
		if player.station.has_method("station_hint"):
			action_label.text = player.station.station_hint()
		else:
			action_label.text = "Clic: acariciar · F: abrir el grifo · E: salir"
		controls_label.visible = false
		return
	var door := _door_near()
	if door:
		action_label.text = "E: " + ("Cerrar puerta" if door.door_is_open() else "Abrir puerta")
		return
	var action := rooms[current].action_name_for(player) if current >= 0 else ""
	action_label.text = "E: " + action if action != "" else ""


## Habitación cuya puerta tiene el gato al lado (o null).
func _door_near() -> Room:
	for room in rooms:
		if room.near_door(player):
			return room
	return null


func _on_interact() -> void:
	var door := _door_near()
	if door:
		door.toggle_door()
		return
	if current < 0:
		return
	var room := rooms[current]
	if room.interact(player):
		return
	if room.has_method("toggle_lights"):
		room.toggle_lights()
	else:
		player.pet.happy()
		match room.room_name:
			"Cocina": stats.care("hunger", 25.0)
			"Patio": stats.care("happiness", 15.0)
	_update_action_hint()
	# TODO: conectar con las estadísticas de la mascota (hambre, higiene, energía, diversión).
