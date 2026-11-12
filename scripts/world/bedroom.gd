extends Room
## Dormitorio: por ahora un cuarto liso y blanco, vacío, listo para ir
## agregando los muebles (cada uno como modelo 3D propio en assets/models/props).
## La luz se puede apagar para que la mascota duerma (como en Talking Tom).

const WALL_COLOR := Color(0.97, 0.97, 0.97)
const SIDE_WALL_COLOR := Color(0.82, 0.82, 0.85)  # algo más oscuras para que se noten
const FLOOR_COLOR := Color(0.93, 0.93, 0.93)
const FRONT_EXTRA := 3.0  # suelo y paredes llegan hasta la cámara
const ROOM_HEIGHT := 6.0  # paredes altas: llegan por encima del borde de la pantalla
const ROOM_WIDTH := 4.4  # más estrecho que las otras salas para que se vean las paredes laterales

var lights_on := true


func _init() -> void:
	room_name = "Dormitorio"
	allows_spin = false  # aquí arrastrar mueve a la mascota en vez de girarla
	allows_move = true


func _build_shell() -> void:
	var depth := DEPTH + FRONT_EXTRA
	var mid_z := FRONT_EXTRA / 2.0
	add_box("Floor", Vector3(ROOM_WIDTH, 0.2, depth), Vector3(0, -0.1, mid_z), FLOOR_COLOR)
	add_box("Ceiling", Vector3(ROOM_WIDTH, 0.2, depth), Vector3(0, ROOM_HEIGHT + 0.1, mid_z), WALL_COLOR)
	add_box("BackWall", Vector3(ROOM_WIDTH, ROOM_HEIGHT, 0.2), Vector3(0, ROOM_HEIGHT / 2, -DEPTH / 2), WALL_COLOR)
	add_box("LeftWall", Vector3(0.2, ROOM_HEIGHT, depth), Vector3(-ROOM_WIDTH / 2, ROOM_HEIGHT / 2, mid_z), SIDE_WALL_COLOR)
	add_box("RightWall", Vector3(0.2, ROOM_HEIGHT, depth), Vector3(ROOM_WIDTH / 2, ROOM_HEIGHT / 2, mid_z), SIDE_WALL_COLOR)

	room_light = OmniLight3D.new()
	room_light.name = "RoomLight"
	room_light.position = Vector3(0, HEIGHT - 0.5, 0.5)
	room_light.omni_range = 12.0
	room_light.light_energy = 1.2
	add_child(room_light)


func _build_props() -> void:
	pass  # vacío: aquí se irán agregando los muebles


func toggle_lights() -> void:
	lights_on = not lights_on
	room_light.light_energy = 1.2 if lights_on else 0.08


func on_exit() -> void:
	# Al salir del cuarto se vuelve a encender la luz.
	if not lights_on:
		toggle_lights()


