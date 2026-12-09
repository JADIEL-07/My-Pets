extends Room
## Baño: bañera para limpiar a la mascota, lavabo con espejo e inodoro.


func _init() -> void:
	room_name = "Baño"
	floor_color = Color(0.9, 0.95, 1.0)
	wall_color = Color(0.7, 0.85, 0.95)


func action_name() -> String:
	return "Bañarse"


func _build_props() -> void:
	# Bañera
	add_box("Bathtub", Vector3(2.6, 0.8, 1.3), Vector3(2.4, 0.4, back(0.65)), Color(1, 1, 1))
	add_box("Water", Vector3(2.3, 0.05, 1.0), Vector3(2.4, 0.7, back(0.65)), Color(0.5, 0.8, 1.0))
	# Lavabo y espejo
	add_box("Sink", Vector3(1.0, 0.9, 0.6), Vector3(-2.4, 0.45, back(0.3)), Color(0.95, 0.95, 0.95))
	add_box("Mirror", Vector3(0.9, 1.0, 0.05), Vector3(-2.4, 2.0, back(0.03)), Color(0.8, 0.9, 1.0))
	# Inodoro contra la pared izquierda
	add_cylinder("Toilet", 0.35, 0.5, Vector3(-3.25, 0.25, 0.3), Color(1, 1, 1))
	add_box("ToiletTank", Vector3(0.3, 0.7, 0.7), Vector3(-3.65, 0.6, 0.3), Color(1, 1, 1))
