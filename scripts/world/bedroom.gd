extends Room
## Dormitorio: cama, lámpara y ventana. La luz se puede apagar
## para que la mascota duerma (como en Talking Tom).

var lights_on := true


func _init() -> void:
	room_name = "Dormitorio"
	floor_color = Color(0.6, 0.45, 0.35)
	wall_color = Color(0.7, 0.65, 0.9)


func _build_props() -> void:
	# Cama
	add_box("BedFrame", Vector3(2.2, 0.5, 2.8), Vector3(1.6, 0.25, -1.0), Color(0.5, 0.35, 0.25))
	add_box("Mattress", Vector3(2.0, 0.3, 2.6), Vector3(1.6, 0.65, -1.0), Color(0.95, 0.95, 1.0))
	add_box("Pillow", Vector3(1.4, 0.2, 0.5), Vector3(1.6, 0.9, -2.0), Color(1, 1, 1))
	add_box("Blanket", Vector3(2.05, 0.1, 1.6), Vector3(1.6, 0.82, -0.4), Color(0.4, 0.5, 0.9))
	# Mesita y lámpara
	add_box("Nightstand", Vector3(0.7, 0.7, 0.7), Vector3(-0.1, 0.35, -2.0), Color(0.55, 0.4, 0.3))
	add_cylinder("Lamp", 0.25, 0.5, Vector3(-0.1, 0.95, -2.0), Color(1.0, 0.95, 0.6))
	# Ventana
	add_box("Window", Vector3(1.6, 1.2, 0.05), Vector3(-1.6, 2.4, -2.38), Color(0.6, 0.8, 1.0))


func toggle_lights() -> void:
	lights_on = not lights_on
	room_light.light_energy = 1.2 if lights_on else 0.08


func on_exit() -> void:
	# Al salir del cuarto se vuelve a encender la luz.
	if not lights_on:
		toggle_lights()
