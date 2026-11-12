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

const BED := preload("res://assets/models/props/bed.glb")
const BED_POS := Vector3(1.1, 0.0, -1.5)  # centro de la cama en el suelo
const BED_SIZE := Vector2(1.46, 2.06)  # ancho (x) y largo (z)
const BED_LIFT := 0.1  # colchón a 0.6 m; la pose "Lie" se hizo para uno a 0.5 m

const NIGHTSTAND := preload("res://assets/models/props/nightstand.glb")
const NIGHTSTAND_POS := Vector3(0.0, 0.0, -2.2)  # junto al cabecero, a la izquierda
const LAMP_OFFSET := Vector3(0, 1.02, 0)  # centro de la pantalla de la lámpara

var lights_on := true
var _bed: Node3D
var _day_blanket: Array[Node3D] = []
var _sleep_blanket: Array[Node3D] = []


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
	# Cama (blender/props/build_bed.py), con el cabecero contra la pared del fondo
	_bed = BED.instantiate()
	_bed.name = "Bed"
	_bed.position = BED_POS
	add_child(_bed)
	for node in _bed.find_children("*", "Node3D", true, false):
		var n := String(node.name)
		if n.begins_with("Sleep"):
			_sleep_blanket.append(node)
		elif n.begins_with("Blanket") or n.begins_with("SheetFold") or n.begins_with("SidePaw"):
			_day_blanket.append(node)
	pet_in_bed(false)
	# Mesita de noche con lámpara, a la izquierda de la cama
	var stand: Node3D = NIGHTSTAND.instantiate()
	stand.name = "Nightstand"
	stand.position = NIGHTSTAND_POS
	add_child(stand)
	var lamp := OmniLight3D.new()
	lamp.name = "LampLight"
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 0.6
	lamp.omni_range = 2.5
	lamp.position = NIGHTSTAND_POS + LAMP_OFFSET
	add_child(lamp)


## Soltarla sobre la cama la acuesta (la pose "Lie" ya la coloca en el colchón).
func drop_spot(point: Vector3) -> Dictionary:
	var local := point - BED_POS
	if absf(local.x) <= BED_SIZE.x / 2.0 and absf(local.z) <= BED_SIZE.y / 2.0:
		return {"position": BED_POS + Vector3(0, BED_LIFT, 0), "rotation": 0.0}
	return {}


## Al acostarse aparece la manta que la arropa; al levantarse, la manta estirada.
func pet_in_bed(value: bool) -> void:
	for node in _sleep_blanket:
		node.visible = value
	for node in _day_blanket:
		node.visible = not value


func toggle_lights() -> void:
	lights_on = not lights_on
	room_light.light_energy = 1.2 if lights_on else 0.08


func on_exit() -> void:
	# Al salir del cuarto se vuelve a encender la luz.
	if not lights_on:
		toggle_lights()


