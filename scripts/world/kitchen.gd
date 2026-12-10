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
	# Medidas reales (el gatito mide 0,35 m): nevera 1,85 m, encimera 0,9 m,
	# mesa de comedor 0,75 m; el gato come de su plato en el suelo.
	# Refrigerador
	add_box("Fridge", Vector3(0.8, 1.85, 0.75), Vector3(-3.2, 0.925, back(0.375)), Color(0.95, 0.95, 0.97))
	add_box("FridgeHandle", Vector3(0.04, 0.6, 0.04), Vector3(-2.88, 1.2, back(0.78)), Color(0.6, 0.6, 0.65))
	# Encimera
	add_box("Counter", Vector3(3.0, 0.86, 0.6), Vector3(1.8, 0.43, back(0.3)), Color(0.55, 0.4, 0.3))
	add_box("CounterTop", Vector3(3.05, 0.04, 0.64), Vector3(1.8, 0.88, back(0.32)), Color(0.9, 0.9, 0.9))
	# Mesa de comedor con dos sillas
	add_cylinder("Table", 0.55, 0.05, Vector3(-1.8, 0.75, 0.8), Color(0.7, 0.5, 0.35))
	add_cylinder("TableLeg", 0.06, 0.73, Vector3(-1.8, 0.365, 0.8), Color(0.5, 0.35, 0.25))
	add_cylinder("TablePlate", 0.13, 0.02, Vector3(-1.8, 0.785, 0.8), Color(1, 1, 1))
	for side in [-1, 1]:
		var x: float = -1.8 + side * 0.85
		add_box("ChairSeat", Vector3(0.42, 0.05, 0.42), Vector3(x, 0.45, 0.8), Color(0.62, 0.44, 0.3))
		add_box("ChairBack", Vector3(0.05, 0.45, 0.42), Vector3(x + side * 0.19, 0.7, 0.8), Color(0.62, 0.44, 0.3))
		add_box("ChairLegs", Vector3(0.36, 0.43, 0.36), Vector3(x, 0.215, 0.8), Color(0.5, 0.35, 0.25))
	# Plato del gato en el suelo, junto a la encimera
	add_cylinder("CatBowl", 0.13, 0.06, Vector3(0.6, 0.03, back(0.9)), Color(0.95, 0.45, 0.5))
	add_cylinder("CatFood", 0.1, 0.02, Vector3(0.6, 0.065, back(0.9)), Color(0.6, 0.4, 0.25))
