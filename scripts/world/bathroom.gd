extends Room
## Baño: bañera para limpiar a la mascota, lavabo e inodoro.


func _init() -> void:
	room_name = "Baño"
	floor_color = Color(0.9, 0.95, 1.0)
	wall_color = Color(0.7, 0.85, 0.95)


func action_name() -> String:
	return "Bañarse"


func _build_props() -> void:
	# Bañera
	add_box("Bathtub", Vector3(2.6, 0.8, 1.3), Vector3(1.4, 0.4, -1.7), Color(1, 1, 1))
	add_box("Water", Vector3(2.3, 0.05, 1.0), Vector3(1.4, 0.7, -1.7), Color(0.5, 0.8, 1.0))
	# Lavabo y espejo
	add_box("Sink", Vector3(1.0, 0.9, 0.6), Vector3(-2.0, 0.45, -2.1), Color(0.95, 0.95, 0.95))
	add_box("Mirror", Vector3(0.9, 1.0, 0.05), Vector3(-2.0, 2.0, -2.27), Color(0.8, 0.9, 1.0))
	# Inodoro, delante a la izquierda (la puerta de la cocina queda libre)
	add_cylinder("Toilet", 0.35, 0.5, Vector3(-2.2, 0.25, 1.6), Color(1, 1, 1))
	add_box("ToiletTank", Vector3(0.3, 0.7, 0.7), Vector3(-2.65, 0.6, 1.6), Color(1, 1, 1))
