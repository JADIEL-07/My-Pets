extends Room
## Cocina: refrigerador, encimera y, al frente, la mesa con el plato.
## La mascota queda detrás de la mesa, como sentada a comer, y aquí no gira.


func _init() -> void:
	room_name = "Cocina"
	floor_color = Color(0.85, 0.85, 0.8)
	wall_color = Color(0.75, 0.9, 0.8)
	allows_spin = false


func _build_props() -> void:
	# Refrigerador
	add_box("Fridge", Vector3(1.2, 2.6, 1.0), Vector3(-2.2, 1.3, -1.9), Color(0.95, 0.95, 0.97))
	add_box("FridgeHandle", Vector3(0.08, 0.8, 0.08), Vector3(-1.75, 1.6, -1.35), Color(0.6, 0.6, 0.65))
	# Encimera
	add_box("Counter", Vector3(2.4, 1.0, 0.9), Vector3(1.6, 0.5, -2.0), Color(0.55, 0.4, 0.3))
	add_box("CounterTop", Vector3(2.5, 0.1, 1.0), Vector3(1.6, 1.05, -2.0), Color(0.9, 0.9, 0.9))
	# Mesa al frente (entre la cámara y la mascota), baja para que se vea
	# la mascota detrás: el tablero queda por debajo de su barbilla.
	add_cylinder("Table", 0.6, 0.08, Vector3(0, 0.42, 2.25), Color(0.7, 0.5, 0.35))
	add_cylinder("TableLeg", 0.08, 0.42, Vector3(0, 0.21, 2.25), Color(0.5, 0.35, 0.25))
	add_cylinder("Plate", 0.3, 0.04, Vector3(0, 0.48, 2.05), Color(1, 1, 1))
