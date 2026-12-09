extends Room
## Cocina: refrigerador y encimera contra la pared del fondo y una mesa baja
## con el plato a un lado (la puerta al patio queda libre).


func _init() -> void:
	room_name = "Cocina"
	floor_color = Color(0.85, 0.85, 0.8)
	wall_color = Color(0.75, 0.9, 0.8)


func action_name() -> String:
	return "Comer"


func _build_props() -> void:
	# Refrigerador
	add_box("Fridge", Vector3(1.2, 2.6, 1.0), Vector3(-3.0, 1.3, back(0.5)), Color(0.95, 0.95, 0.97))
	add_box("FridgeHandle", Vector3(0.08, 0.8, 0.08), Vector3(-2.55, 1.6, back(1.05)), Color(0.6, 0.6, 0.65))
	# Encimera
	add_box("Counter", Vector3(3.0, 1.0, 0.9), Vector3(1.8, 0.5, back(0.45)), Color(0.55, 0.4, 0.3))
	add_box("CounterTop", Vector3(3.1, 0.1, 1.0), Vector3(1.8, 1.05, back(0.5)), Color(0.9, 0.9, 0.9))
	# Mesa baja con el plato
	add_cylinder("Table", 0.6, 0.08, Vector3(-2.2, 0.42, 0.6), Color(0.7, 0.5, 0.35))
	add_cylinder("TableLeg", 0.08, 0.42, Vector3(-2.2, 0.21, 0.6), Color(0.5, 0.35, 0.25))
	add_cylinder("Plate", 0.3, 0.04, Vector3(-2.2, 0.48, 0.6), Color(1, 1, 1))
