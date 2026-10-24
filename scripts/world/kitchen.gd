extends Room
## Cocina: refrigerador, mesa y plato donde la mascota come.


func _init() -> void:
	room_name = "Cocina"
	floor_color = Color(0.85, 0.85, 0.8)
	wall_color = Color(0.75, 0.9, 0.8)


func _build_props() -> void:
	# Refrigerador
	add_box("Fridge", Vector3(1.2, 2.6, 1.0), Vector3(-2.2, 1.3, -1.9), Color(0.95, 0.95, 0.97))
	add_box("FridgeHandle", Vector3(0.08, 0.8, 0.08), Vector3(-1.75, 1.6, -1.35), Color(0.6, 0.6, 0.65))
	# Encimera
	add_box("Counter", Vector3(2.4, 1.0, 0.9), Vector3(1.6, 0.5, -2.0), Color(0.55, 0.4, 0.3))
	add_box("CounterTop", Vector3(2.5, 0.1, 1.0), Vector3(1.6, 1.05, -2.0), Color(0.9, 0.9, 0.9))
	# Mesa y plato de comida
	add_cylinder("Table", 0.9, 0.1, Vector3(0, 0.9, 0.6), Color(0.7, 0.5, 0.35))
	add_cylinder("TableLeg", 0.1, 0.9, Vector3(0, 0.45, 0.6), Color(0.5, 0.35, 0.25))
	add_cylinder("Plate", 0.4, 0.05, Vector3(0, 0.98, 0.9), Color(1, 1, 1))
