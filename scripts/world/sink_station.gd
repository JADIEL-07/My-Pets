class_name SinkStation
extends Node3D
## Lavamanos con espejo, a tamaño real (encimera a 0,85 m). Delante tiene un
## taburete para el gatito: con E se sube, la encimera le queda por la cintura
## y en el espejo se ve de medio cuerpo para arriba; la cámara pasa a sus ojos
## y se ven sus manos; con clic se lava las manos (sale agua del grifo).
## E o Esc para salir: baja de un salto.
## Origen: en el suelo, contra la pared; el frente mira hacia +Z.

const MODEL_PATH := "res://assets/models/props/sink.glb"
const TOOTHBRUSH := preload("res://assets/models/props/toothbrush.glb")
const USE_DISTANCE := 1.0  # metros desde delante del taburete para poder usarlo
const WASH_TIME := 2.5
## Taburete: la encimera (0,85 m) queda a media altura del gatito (0,35 m).
const STOOL_HEIGHT := 0.8
## Taburete centrado frente al espejo (el grifo está a la derecha del lavabo).
const STOOL_X := 0.0
const STOOL_SIZE := Vector2(0.34, 0.3)
const STOOL_COLOR := Color(0.55, 0.78, 0.6)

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

# Cepillado de dientes (tecla C): el cepillo se mueve con el ratón delante de
# la cara del gato; al acercarlo a la boca la abre y al frotar se limpia.
const BRUSH_REST := Vector3(0.12, -0.07, 0)  # a la derecha y abajo de la boca
const BRUSH_SPEED := 0.0006  # metros por píxel de ratón
const BRUSH_DEPTH := 0.05  # delante de la cara, hacia el espejo
const SCRUB_RATE := 1.6  # cuánto limpia cada metro frotado
var _brushing := false
var _brush: Node3D
var _brush_offset := BRUSH_REST
var _clean := 0.0
var _done_msg := 0.0
var _foam: Array[Node3D] = []


func _ready() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		_build_model()
	else:
		_build_placeholder()
	_build_stool()
	mirror = Mirror.new()
	mirror.name = "Mirror"
	mirror.size = mirror_size
	mirror.position = mirror_center
	add_child(mirror)
	_water = _make_water()


## Punto donde se coloca el gato para usarlo (global): de pie en el taburete,
## pegado al borde de la encimera, frente al espejo.
func stand_point() -> Vector3:
	return to_global(Vector3(STOOL_X, STOOL_HEIGHT, cabinet_depth + 0.1))


## Donde baja al terminar: en el suelo, delante del taburete.
func exit_point() -> Vector3:
	return to_global(Vector3(STOOL_X, 0, cabinet_depth + STOOL_SIZE.y + 0.35))


func can_use(player: CatPlayer) -> bool:
	return player.global_position.distance_to(exit_point()) < USE_DISTANCE


func use(player: CatPlayer) -> void:
	_player = player
	mirror.active = true
	# mira de frente al centro del espejo, donde aparece su cara
	var look := mirror.global_position
	look.y = stand_point().y + player.eye_height() - 0.02
	player.begin_station(self, stand_point(), look)


## Clic: acariciarlo. Lo ves reaccionar en el espejo, como si estuviera delante.
func on_station_click() -> void:
	if not _brushing:
		_player.pet.pet_reaction()
		_player.care("happiness", 6.0, 2)


## Tecla C: coger / soltar el cepillo de dientes.
func on_station_key(key: Key) -> void:
	if key != KEY_C:
		return
	_brushing = not _brushing
	if _brushing:
		_brush_offset = BRUSH_REST
		_clean = 0.0
		_brush = _make_brush()
	else:
		_stop_brushing()


## Objetos para la barra de objetos (iconos provisionales).
func station_items() -> Array:
	return [
		{"icon": load("res://assets/ui/items/toothbrush.png"), "name": "Cepillo de dientes", "use": on_station_key.bind(KEY_C)},
		{"icon": "🚰", "name": "Grifo", "use": on_station_action},
	]


## Mientras sostiene el cepillo el ratón lo mueve (no la cámara).
func wants_mouse() -> bool:
	return _brushing


func on_station_mouse(relative: Vector2) -> void:
	var before := _brush_offset
	_brush_offset += Vector3(relative.x, -relative.y, 0) * BRUSH_SPEED
	_brush_offset.x = clampf(_brush_offset.x, -0.14, 0.18)
	_brush_offset.y = clampf(_brush_offset.y, -0.14, 0.08)
	# frotar delante de la boca (cerrada: solo el gesto) limpia los dientes
	if Vector2(_brush_offset.x, _brush_offset.y).length() < 0.035:
		_clean = minf(1.0, _clean + (_brush_offset - before).length() * SCRUB_RATE)
		if randf() < 0.35:
			_add_foam()
		if _clean >= 1.0:
			_finish_brushing()


func station_hint() -> String:
	if _done_msg > 0.0:
		return "¡Dientes limpios! · E: salir"
	if _brushing:
		return "Ratón: mover el cepillo a la boca y frotar · Dientes %d%% · C: soltar" % int(_clean * 100)
	return "1: cepillo de dientes · 2: grifo · Clic: acariciar · E: salir"


func _mouth_point() -> Vector3:
	# la boca del modelo: el hueso del labio inferior (se mueve con la mandíbula)
	var sk := _player.pet.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk:
		var lip := sk.find_bone("Lip.Upper")
		if lip >= 0:
			return sk.global_transform * sk.get_bone_global_pose(lip).origin + Vector3(0, -0.006, 0)
	return _player.global_position + Vector3(0, _player.eye_height() * 0.75, 0)


func _finish_brushing() -> void:
	_stop_brushing()
	_done_msg = 2.5
	_player.pet.happy()
	_player.care("hygiene", 15.0, 10)


func _stop_brushing() -> void:
	_brushing = false
	if _brush:
		_brush.queue_free()
		_brush = null
	for f in _foam:
		if is_instance_valid(f):
			f.queue_free()
	_foam.clear()


## Cepillo: mango azul hacia la derecha y cabezal con cerdas blancas en la
## punta, que es la que se acerca a la boca. Se ve en el espejo.
func _make_brush() -> Node3D:
	var root := Node3D.new()
	root.name = "Toothbrush"
	add_child(root)
	# cepillo de Hunyuan (19 cm, de pie): tumbado con las cerdas en el origen,
	# que es el punto que se acerca a la boca, y el mango hacia la derecha
	var model: Node3D = TOOTHBRUSH.instantiate()
	model.rotation.z = -PI / 2
	model.position = Vector3(-0.17, 0, 0)
	root.add_child(model)
	return root


func _brush_part(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.4
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)


## Pompa de espuma junto a la boca; se deshace sola.
func _add_foam() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = randf_range(0.004, 0.009)
	mesh.height = mesh.radius * 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	mi.global_position = _mouth_point() + Vector3(randf_range(-0.02, 0.02), randf_range(-0.015, 0.005), 0) \
			+ global_basis.z * 0.012
	_foam.append(mi)
	var t := create_tween()
	t.tween_interval(randf_range(0.6, 1.4))
	t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(mi.queue_free)


## Tecla F: abrir el grifo.
func on_station_action() -> void:
	_wash_left = WASH_TIME


func on_station_exit() -> void:
	_stop_brushing()
	mirror.active = false
	_wash_left = 0.0
	_water.visible = false
	_player = null


func _process(delta: float) -> void:
	_done_msg = maxf(0.0, _done_msg - delta)
	if _player and _brush:
		# el cepillo flota delante de la cara (entre el gato y el espejo)
		var mouth := _mouth_point()
		var toward_mirror := -global_basis.z
		_brush.global_position = mouth + global_basis.x * _brush_offset.x + Vector3.UP * _brush_offset.y \
				+ toward_mirror * BRUSH_DEPTH
		_brush.global_rotation = global_rotation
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


## Modelo hecho en Blender (blender/props/sink.blend): 0,86 m de ancho, fondo
## 0,56 m, encimera a 0,85 m y espejo en la pared justo encima. La parte de
## atrás del modelo está en su origen. Medidas tomadas del modelo.
func _build_model() -> void:
	counter_height = 0.85
	cabinet_depth = 0.56
	mirror_center = Vector3(0, 1.095, 0.036)  # cara del cristal
	mirror_size = Vector2(0.54, 0.39)
	faucet_tip = Vector3(0.2, 0.93, 0.14)
	var model: Node3D = load(MODEL_PATH).instantiate()
	model.name = "Model"
	add_child(model)
	# colisión: solo el mueble (una caja), para poder subirse a la encimera
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.86, counter_height, cabinet_depth)
	col.shape = box
	col.position = Vector3(0, counter_height / 2, cabinet_depth / 2)
	body.add_child(col)
	add_child(body)


## Taburete del gatito delante del mueble (se puede subir también saltando).
func _build_stool() -> void:
	var z := cabinet_depth + STOOL_SIZE.y / 2 + 0.02
	_box(Vector3(STOOL_SIZE.x, 0.05, STOOL_SIZE.y), Vector3(STOOL_X, STOOL_HEIGHT - 0.025, z), STOOL_COLOR, true)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Vector3(STOOL_X + sx * (STOOL_SIZE.x / 2 - 0.03), (STOOL_HEIGHT - 0.05) / 2, z + sz * (STOOL_SIZE.y / 2 - 0.03))
			_box(Vector3(0.04, STOOL_HEIGHT - 0.05, 0.04), leg, STOOL_COLOR.darkened(0.2), true)
	_box(Vector3(STOOL_SIZE.x - 0.06, 0.03, 0.03), Vector3(STOOL_X, 0.25, z + STOOL_SIZE.y / 2 - 0.03), STOOL_COLOR.darkened(0.2), false)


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
