extends Room
## Dormitorio: cama, mesita de noche con lámpara, cuadro y alfombra
## (cada mueble es un modelo 3D propio en assets/models/props).
## Con la tecla E se apaga la luz para que la mascota duerma.

const BED := preload("res://assets/models/props/bed.glb")
const BED_POS := Vector3(1.1, 0.0, -1.5)  # centro de la cama en el suelo

const RUG := preload("res://assets/models/props/rug.glb")
const RUG_POS := Vector3(0.0, 0.0, 0.7)

const PICTURE := preload("res://assets/models/props/picture.glb")
const PICTURE_POS := Vector3(0.7, 2.1, -2.28)  # delante de la pared del fondo

const NIGHTSTAND := preload("res://assets/models/props/nightstand.glb")
const NIGHTSTAND_POS := Vector3(0.0, 0.0, -2.0)  # junto al cabecero, a la izquierda
const LAMP_OFFSET := Vector3(0, 1.02, 0)  # centro de la pantalla de la lámpara

var lights_on := true
var _lamp: OmniLight3D
var _lamp_glow: Array[MeshInstance3D] = []
var _day_blanket: Array[Node3D] = []
var _sleep_blanket: Array[Node3D] = []


func _init() -> void:
	room_name = "Dormitorio"
	room_width = 4.4  # más estrecho que las otras salas
	floor_color = Color(0.93, 0.93, 0.93)
	wall_color = Color(0.97, 0.97, 0.97)


func action_name() -> String:
	return "Apagar luz" if lights_on else "Encender luz"


func _build_props() -> void:
	# Cama (blender/props/build_bed.py), con el cabecero contra la pared del fondo
	var bed: Node3D = BED.instantiate()
	bed.name = "Bed"
	bed.position = BED_POS
	add_child(bed)
	add_model_collision(bed)
	for node in bed.find_children("*", "Node3D", true, false):
		var n := String(node.name)
		if n.begins_with("Sleep"):
			_sleep_blanket.append(node)
		elif n.begins_with("Blanket") or n.begins_with("SheetFold") or n.begins_with("SidePaw") \
				or n.begins_with("Pillow"):
			_day_blanket.append(node)
	pet_in_bed(false)
	var rug: Node3D = RUG.instantiate()
	rug.name = "Rug"
	rug.position = RUG_POS
	add_child(rug)
	var picture: Node3D = PICTURE.instantiate()
	picture.name = "Picture"
	picture.position = PICTURE_POS
	add_child(picture)
	var stand: Node3D = NIGHTSTAND.instantiate()
	stand.name = "Nightstand"
	stand.position = NIGHTSTAND_POS
	add_child(stand)
	add_model_collision(stand)
	_lamp = OmniLight3D.new()
	_lamp.name = "LampLight"
	_lamp.light_color = Color(1.0, 0.8, 0.5)
	_lamp.light_energy = 0.6
	_lamp.omni_range = 2.5
	_lamp.position = NIGHTSTAND_POS + LAMP_OFFSET
	add_child(_lamp)
	# Partes que brillan (pantalla, aros, huella): se apagan con la lámpara
	for node in stand.find_children("*", "MeshInstance3D", true, false):
		var n := String(node.name)
		if n.begins_with("Shade") or n.begins_with("Rim"):
			_lamp_glow.append(node)


## Al acostarse aparece la manta que la arropa; al levantarse, la manta estirada.
func pet_in_bed(value: bool) -> void:
	for node in _sleep_blanket:
		node.visible = value
	for node in _day_blanket:
		node.visible = not value


## Enciende/apaga la luz del cuarto y la lámpara de la mesita.
func toggle_lights() -> void:
	lights_on = not lights_on
	room_light.light_energy = 1.2 if lights_on else 0.0
	_lamp.light_energy = 0.6 if lights_on else 0.0
	for mesh in _lamp_glow:
		var mat := mesh.get_active_material(0) as StandardMaterial3D
		if mat:
			mat.emission_enabled = lights_on
