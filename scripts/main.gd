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
	controls_label.text = CONTROLS_TEXT
	player.interact_pressed.connect(_on_interact)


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
	var action := rooms[current].action_name_for(player) if current >= 0 else ""
	action_label.text = "E: " + action if action != "" else ""


func _on_interact() -> void:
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
