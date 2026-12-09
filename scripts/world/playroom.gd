extends Room
## Sala de juegos (espacio de distracción): pelota, caja de juguetes y TV.


func _init() -> void:
	room_name = "Juegos"
	floor_color = Color(0.4, 0.7, 0.45)
	wall_color = Color(1.0, 0.85, 0.6)


func action_name() -> String:
	return "Jugar"


func _build_props() -> void:
	# TV para minijuegos
	add_box("TVStand", Vector3(2.0, 0.6, 0.7), Vector3(0, 0.3, -2.0), Color(0.35, 0.25, 0.2))
	add_box("TV", Vector3(1.8, 1.0, 0.1), Vector3(0, 1.3, -2.2), Color(0.1, 0.1, 0.12))
	# Caja de juguetes
	add_box("ToyBox", Vector3(1.0, 0.7, 0.8), Vector3(-2.1, 0.35, -1.6), Color(0.9, 0.3, 0.3))
	add_sphere("ToyBlock", 0.2, Vector3(-2.0, 0.85, -1.6), Color(0.3, 0.5, 1.0))
	# Pelota
	add_sphere("Ball", 0.3, Vector3(1.6, 0.3, 0.8), Color(1.0, 0.8, 0.1))
	# Alfombra
	add_cylinder("Rug", 1.4, 0.03, Vector3(0, 0.02, 0.4), Color(0.8, 0.4, 0.7))
