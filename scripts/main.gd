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
		$Rooms.add_child(room)
		rooms.append(room)
	_build_surroundings()
	controls_label.text = CONTROLS_TEXT
	player.interact_pressed.connect(_on_interact)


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
	controls_label.visible = true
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
	_update_action_hint()
	# TODO: conectar con las estadísticas de la mascota (hambre, higiene, energía, diversión).
