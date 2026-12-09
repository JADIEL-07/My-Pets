extends Node3D
## Escena principal: la casa en 3D, con todas las salas en fila unidas por
## puertas. El gato se recorre la casa con WASD y ratón (ver CatPlayer).

const ROOM_SCENES := [
	preload("res://scenes/world/rooms/kitchen.tscn"),
	preload("res://scenes/world/rooms/bathroom.tscn"),
	preload("res://scenes/world/rooms/bedroom.tscn"),
	preload("res://scenes/world/rooms/playroom.tscn"),
]
const CONTROLS_TEXT := "WASD moverse · Shift correr · Espacio saltar · Ratón mirar · V cámara · Clic acariciar · Esc soltar ratón"

var rooms: Array[Room] = []
var current := -1

@onready var player: CatPlayer = $Player
@onready var title_label: Label = $UI/Title
@onready var action_label: Label = $UI/ActionHint
@onready var controls_label: Label = $UI/Controls


func _ready() -> void:
	# Las salas van una al lado de otra (eje X); la primera queda centrada en 0
	var x := 0.0
	for i in ROOM_SCENES.size():
		var room: Room = ROOM_SCENES[i].instantiate()
		room.door_left = i > 0
		room.door_right = i < ROOM_SCENES.size() - 1
		if i > 0:
			x += room.room_width / 2.0
		room.position.x = x
		x += room.room_width / 2.0
		$Rooms.add_child(room)
		rooms.append(room)
	controls_label.text = CONTROLS_TEXT
	player.interact_pressed.connect(_on_interact)


func _process(_delta: float) -> void:
	for i in rooms.size():
		if i != current and rooms[i].contains(player.global_position):
			_enter_room(i)
			break


func _enter_room(index: int) -> void:
	if current >= 0:
		rooms[current].on_exit()
	current = index
	rooms[current].on_enter()
	title_label.text = rooms[current].room_name
	_update_action_hint()


func _update_action_hint() -> void:
	var action := rooms[current].action_name() if current >= 0 else ""
	action_label.text = "E: " + action if action != "" else ""


func _on_interact() -> void:
	if current < 0:
		return
	var room := rooms[current]
	if room.has_method("toggle_lights"):
		room.toggle_lights()
	else:
		player.pet.happy()
	_update_action_hint()
	# TODO: conectar con las estadísticas de la mascota (hambre, higiene, energía, diversión).
