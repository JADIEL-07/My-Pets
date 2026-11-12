extends Room
## Dormitorio (modelo de Blender: blender/rooms/build_bedroom.py): paredes con
## huellas, ventana de noche, cuadro, lámparas de gato, cuatro camas y alfombra.
## La luz se puede apagar para que la mascota duerma (como en Talking Tom), y se
## la puede arrastrar a cualquiera de las camas para que se acueste boca arriba,
## arropada hasta el cuello.

const BEDROOM := preload("res://assets/models/rooms/bedroom.glb")
# Camas (coordenadas de la sala): prefijo de los nodos del modelo, centro x,
# ancho y altura del colchón respecto a la cama de la mascota.
const BEDS := [
	{"name": "Blue", "x": -2.3, "width": 1.1, "lift": 0.03},
	{"name": "Pink", "x": -1.08, "width": 1.1, "lift": 0.03},
	{"name": "Orange", "x": 0.14, "width": 1.1, "lift": 0.03},
	{"name": "PetBed", "x": 1.62, "width": 1.55, "lift": 0.0},
]
const BED_Z_MIN := -2.45
const BED_Z_MAX := -0.55
const BED_Z := -1.5  # la pose "Lie" ya la coloca sobre el colchón a esta profundidad

var lights_on := true
var _blankets := {}  # nombre de cama -> {"day": [...], "sleep": [...]}
var _occupied := ""


func _init() -> void:
	room_name = "Dormitorio"
	allows_spin = false  # aquí arrastrar mueve a la mascota en vez de girarla
	allows_move = true


## Las paredes y el suelo vienen en el modelo; solo se crea la luz.
func _build_shell() -> void:
	room_light = OmniLight3D.new()
	room_light.name = "RoomLight"
	room_light.position = Vector3(0, HEIGHT - 0.5, 0.5)
	room_light.omni_range = 12.0
	room_light.light_energy = 1.2
	add_child(room_light)


func _build_props() -> void:
	var model: Node3D = BEDROOM.instantiate()
	model.name = "BedroomModel"
	add_child(model)
	for bed in BEDS:
		_blankets[bed.name] = {"day": [], "sleep": []}
	for node in model.find_children("*", "Node3D", true, false):
		var n := String(node.name)
		for bed in BEDS:
			if n.begins_with(bed.name + "_Sleep"):
				_blankets[bed.name].sleep.append(node)
			elif n.begins_with(bed.name + "_Blanket"):
				_blankets[bed.name].day.append(node)
	_show_blankets()


func drop_spot(point: Vector3) -> Dictionary:
	if point.z < BED_Z_MIN or point.z > BED_Z_MAX:
		return {}
	for bed in BEDS:
		if absf(point.x - bed.x) <= bed.width / 2.0:
			_occupied = bed.name
			return {"position": Vector3(bed.x, bed.lift, BED_Z), "rotation": 0.0}
	return {}


## Al acostarse aparece la manta que la arropa en esa cama; al levantarse vuelve
## la manta estirada.
func pet_in_bed(value: bool) -> void:
	if not value:
		_occupied = ""
	_show_blankets()


func _show_blankets() -> void:
	for bed_name in _blankets:
		var asleep: bool = bed_name == _occupied
		for node in _blankets[bed_name].sleep:
			node.visible = asleep
		for node in _blankets[bed_name].day:
			node.visible = not asleep


func toggle_lights() -> void:
	lights_on = not lights_on
	room_light.light_energy = 1.2 if lights_on else 0.08


func on_exit() -> void:
	# Al salir del cuarto se vuelve a encender la luz.
	if not lights_on:
		toggle_lights()
