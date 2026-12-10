class_name SinkStation
extends Node3D
## Lavamanos con espejo, a tamaño real (encimera a 0,85 m). Con E cerca de él
## el gatito salta a la encimera, la cámara pasa a sus ojos, el espejo muestra
## su reflejo y se ven sus manos; con clic se lava las manos (sale agua del
## grifo). E o Esc para salir: baja de un salto.
## Origen: en el suelo, contra la pared; el frente mira hacia +Z.

const MODEL_PATH := "res://assets/models/props/sink.glb"
const USE_DISTANCE := 0.9  # metros desde delante del mueble para poder usarlo
const WASH_TIME := 2.5

## Medidas del mueble (las del modelo, ver _build_model).
var counter_height := 0.85
var cabinet_depth := 0.79
var mirror_center := Vector3(0, 1.25, 0.1)
var mirror_size := Vector2(0.9, 0.66)
var faucet_tip := Vector3(0, 1.0, 0.5)

var mirror: Mirror
var _water: MeshInstance3D
var _player: CatPlayer
var _wash_left := 0.0


func _ready() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		_build_model()
	else:
		_build_placeholder()
	mirror = Mirror.new()
	mirror.name = "Mirror"
	mirror.size = mirror_size
	mirror.position = mirror_center
	add_child(mirror)
	_water = _make_water()


## Punto donde se coloca el gato para usarlo (global): sobre la encimera, a
## la izquierda del grifo (si no, el grifo tapa su reflejo).
func stand_point() -> Vector3:
	return to_global(Vector3(-0.3, counter_height, cabinet_depth - 0.15))


## Donde baja al terminar: en el suelo, delante del mueble.
func exit_point() -> Vector3:
	return to_global(Vector3(0, 0, cabinet_depth + 0.3))


func can_use(player: CatPlayer) -> bool:
	return player.global_position.distance_to(exit_point()) < USE_DISTANCE


func use(player: CatPlayer) -> void:
	_player = player
	mirror.active = true
	# mira de frente al espejo, a la altura de sus ojos
	var look := stand_point() + global_basis.z * -1.0 + Vector3(0, player.eye_height(), 0)
	player.begin_station(self, stand_point(), look)


func on_station_click() -> void:
	_wash_left = WASH_TIME
	_player.paws.wash(WASH_TIME)


func on_station_exit() -> void:
	mirror.active = false
	_wash_left = 0.0
	_water.visible = false
	_player = null


func _process(delta: float) -> void:
	_water.visible = _wash_left > 0.0
	if _wash_left > 0.0:
		_wash_left -= delta
		_water.scale.x = 1.0 + sin(Time.get_ticks_msec() * 0.03) * 0.15  # el chorro tiembla


func _make_water() -> MeshInstance3D:
	var top := faucet_tip.y
	var bottom := counter_height - 0.05
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.02
	mesh.height = top - bottom
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.85, 1.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.5, 0.7)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = mesh
	mi.position = Vector3(faucet_tip.x, (top + bottom) / 2, faucet_tip.z)
	mi.visible = false
	add_child(mi)
	return mi


## Modelo de Hunyuan a tamaño real (blender/props/sink.blend: 1,14 m de ancho,
## 1,66 m de alto con el espejo). Medidas tomadas del modelo: fondo a 0,432 m
## de su centro, frente de la encimera a 0,358 m, encimera a 0,85 m de alto,
## cristal del espejo a 0,34 m del centro hacia atrás (de 0,92 a 1,58 m).
func _build_model() -> void:
	var back_offset := 0.432
	counter_height = 0.85
	cabinet_depth = back_offset + 0.358
	mirror_center = Vector3(0, 1.25, back_offset - 0.337)
	mirror_size = Vector2(0.9, 0.66)
	faucet_tip = Vector3(0, 1.0, back_offset + 0.1)
	var model: Node3D = load(MODEL_PATH).instantiate()
	model.name = "Model"
	model.position.z = back_offset  # la parte de atrás contra la pared
	add_child(model)
	# colisión: solo el mueble (una caja), para poder subirse a la encimera
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, counter_height, cabinet_depth)
	col.shape = box
	col.position = Vector3(0, counter_height / 2, cabinet_depth / 2)
	body.add_child(col)
	add_child(body)


## Mientras no está el modelo: mueble de madera, lavabo, grifo y marco del espejo.
func _build_placeholder() -> void:
	var wood := Color(0.86, 0.5, 0.2)
	_box(Vector3(0.9, counter_height - 0.06, cabinet_depth), Vector3(0, (counter_height - 0.06) / 2, cabinet_depth / 2), wood, true)
	_box(Vector3(0.96, 0.08, cabinet_depth + 0.04), Vector3(0, counter_height - 0.02, cabinet_depth / 2), Color(0.95, 0.93, 0.98), true)
	_box(Vector3(0.5, 0.03, 0.28), Vector3(0, counter_height + 0.005, cabinet_depth / 2 + 0.03), Color(0.82, 0.8, 0.9), false)
	_box(Vector3(0.05, 0.14, 0.05), Vector3(0, counter_height + 0.09, 0.1), Color(0.6, 0.62, 0.66), false)
	_box(Vector3(0.05, 0.04, 0.1), faucet_tip + Vector3(0, 0.02, -0.03), Color(0.6, 0.62, 0.66), false)
	_box(Vector3(mirror_size.x + 0.12, mirror_size.y + 0.12, 0.04), mirror_center - Vector3(0, 0, 0.025), wood, false)
	_box(Vector3(0.1, 0.12, 0.1), Vector3(0.33, counter_height + 0.06, 0.15), Color(0.25, 0.55, 0.95), false)


func _box(size: Vector3, pos: Vector3, color: Color, solid: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
