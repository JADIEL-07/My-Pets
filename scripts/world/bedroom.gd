extends Room
## Dormitorio (modelo de Blender: blender/rooms/build_bedroom.py): paredes con
## huellas, ventana de noche, cuadro, lámparas de gato, cuatro camas y alfombra.
## La luz se puede apagar para que la mascota duerma (como en Talking Tom), y se
## la puede arrastrar hasta su cama (la morada con orejas) para que se acueste
## boca arriba, arropada hasta el cuello.

const BEDROOM := preload("res://assets/models/rooms/bedroom.glb")
# Cama de la mascota (coordenadas de la sala): zona donde se puede soltar
const BED_MIN := Vector2(0.85, -2.45)
const BED_MAX := Vector2(2.4, -0.55)
# Dónde queda acostada: el modelo de "Lie" ya la coloca sobre el colchón
const BED_SPOT := Vector3(1.62, 0.0, -1.5)
const BED_FACING := 0.0

var lights_on := true
var _day_blanket: Array[Node3D] = []  # manta estirada (cama vacía)
var _sleep_blanket: Array[Node3D] = []  # manta que la arropa al dormir


func _init() -> void:
	room_name = "Dormitorio"
	allows_spin = false  # aquí arrastrar mueve a la mascota en vez de girarla
	allows_move = true


## Las paredes y el suelo vienen en el modelo; solo se crea la luz.
func _build_shell() -> void:
	room_light = OmniLight3D.new()
	room_light.name = "RoomLight"
	room_light.position = Vector3(0, HEIGHT - 0.5, 0.5)
	room_light.omni_range = 10.0
	room_light.light_energy = 1.2
	add_child(room_light)


func _build_props() -> void:
	var model: Node3D = BEDROOM.instantiate()
	model.name = "BedroomModel"
	add_child(model)
	for node in model.find_children("*", "Node3D", true, false):
		var n := String(node.name)
		if n.begins_with("PetBed_Sleep"):
			_sleep_blanket.append(node)
		elif n.begins_with("PetBed_Blanket"):
			_day_blanket.append(node)
	pet_in_bed(false)


func drop_spot(point: Vector3) -> Dictionary:
	if point.x >= BED_MIN.x and point.x <= BED_MAX.x and point.z >= BED_MIN.y and point.z <= BED_MAX.y:
		return {"position": BED_SPOT, "rotation": BED_FACING}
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
