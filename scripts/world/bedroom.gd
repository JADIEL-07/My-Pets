extends Room
## Dormitorio: camita de gato, lámpara y ventana. La luz se puede apagar para que
## la mascota duerma (como en Talking Tom), y se la puede arrastrar hasta la
## camita para que se acueste hecha bolita.

const CAT_BED := preload("res://assets/models/props/cat_bed.glb")
# Camita en el suelo (coordenadas de la sala) y radio donde se puede soltar
const BED_CENTER := Vector3(1.1, 0.0, -1.1)
const BED_RADIUS := 1.2
# Dónde y cómo queda acostada: en el centro del cojín, mirando hacia la cámara
const BED_SPOT := BED_CENTER
const BED_FACING := -0.2

var lights_on := true


func _init() -> void:
	room_name = "Dormitorio"
	floor_color = Color(0.6, 0.45, 0.35)
	wall_color = Color(0.7, 0.65, 0.9)
	allows_spin = false  # aquí arrastrar mueve a la mascota en vez de girarla
	allows_move = true


func _build_props() -> void:
	# Camita de gato (modelo de Blender)
	var bed: Node3D = CAT_BED.instantiate()
	bed.name = "CatBed"
	bed.position = BED_CENTER
	add_child(bed)
	# Mesita y lámpara
	add_box("Nightstand", Vector3(0.7, 0.7, 0.7), Vector3(-0.1, 0.35, -2.0), Color(0.55, 0.4, 0.3))
	add_cylinder("Lamp", 0.25, 0.5, Vector3(-0.1, 0.95, -2.0), Color(1.0, 0.95, 0.6))
	# Ventana
	add_box("Window", Vector3(1.6, 1.2, 0.05), Vector3(-1.6, 2.4, -2.38), Color(0.6, 0.8, 1.0))


func drop_spot(point: Vector3) -> Dictionary:
	if Vector2(point.x - BED_CENTER.x, point.z - BED_CENTER.z).length() <= BED_RADIUS:
		return {"position": BED_SPOT, "rotation": BED_FACING}
	return {}


func toggle_lights() -> void:
	lights_on = not lights_on
	room_light.light_energy = 1.2 if lights_on else 0.08


func on_exit() -> void:
	# Al salir del cuarto se vuelve a encender la luz.
	if not lights_on:
		toggle_lights()
