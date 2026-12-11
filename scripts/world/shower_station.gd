class_name ShowerStation
extends Node3D
## Ducha de esquina (blender/props/shower.blend) donde se baña el gato.
## Con E cerca: entra, la puerta corredera se cierra y la cámara lo mira de
## frente. 1: jabón (espuma en el cuerpo), 2: champú (espuma en la cabeza),
## F: abre/cierra la regadera (el agua le quita la espuma), clic: acariciar,
## E: salir (se abre la puerta).
## Origen: la esquina de las dos paredes; el interior queda hacia -X y +Z.

const MODEL_PATH := "res://assets/models/props/shower.glb"
const SOAP := preload("res://assets/models/props/soap.glb")
const SHAMPOO := preload("res://assets/models/props/shampoo.glb")
const RADIUS := 1.4
const TRAY := 0.1
const DOOR_RANGE := Vector2(0.355, 0.705)  # tramo del arco que cubre la puerta (0..1)
const FIXED_GAP := Vector2(0.37, 0.69)  # tramo del arco sin cristal fijo
const DOOR_OPEN_ANGLE := -0.35 * PI / 2  # la puerta se desliza sobre el cristal fijo
const HEAD := Vector3(-0.62, 1.87, 0.44)  # alcachofa
const USE_DISTANCE := 1.2
const RINSE_TIME := 3.0  # segundos de agua para quitar toda la espuma
## Capa de colisión de la mampara: el gato choca, la cámara la atraviesa.
const GLASS_LAYER := 2

var _door: Node3D
var _door_tween: Tween
var _water: CPUParticles3D
var _water_on := false
var _player: CatPlayer
var _foam: Node3D
var _clean_msg := 0.0


func _ready() -> void:
	var model: Node3D = load(MODEL_PATH).instantiate()
	model.name = "Model"
	add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door = model.find_child("ShowerDoor", true, false)
	_build_collision()
	_door.rotation.y = DOOR_OPEN_ANGLE
	_water = _make_water()


## Dirección en el suelo (Godot) del punto 't' del arco (0..1).
func _arc_dir(t: float) -> Vector3:
	var a := deg_to_rad(180.0 + 90.0 * t)
	return Vector3(cos(a), 0, -sin(a))


func _build_collision() -> void:
	var fixed := _body(self)
	var steps := 16
	for i in steps:
		var mid := (i + 0.5) / steps
		var chord := RADIUS * deg_to_rad(90.0 / steps) * 1.08
		var tray := BoxShape3D.new()
		tray.size = Vector3(RADIUS, TRAY, chord)
		_shape(fixed, tray, _arc_dir(mid) * RADIUS / 2 + Vector3(0, TRAY / 2, 0), mid)
		if mid > FIXED_GAP.x and mid < FIXED_GAP.y:
			continue
		var glass := BoxShape3D.new()
		glass.size = Vector3(0.05, 1.9, chord)
		_shape(fixed, glass, _arc_dir(mid) * RADIUS + Vector3(0, 1.05, 0), mid)
	# estante con los botes (la cámara no se mete dentro)
	var shelf := BoxShape3D.new()
	shelf.size = Vector3(0.2, 0.26, 0.6)
	var shelf_col := CollisionShape3D.new()
	shelf_col.shape = shelf
	shelf_col.position = Vector3(-0.1, 0.47, 0.66)
	# jabón y champú de Hunyuan sobre el estante (a 0,363 m)
	for it in [[SOAP, Vector3(-0.1, 0.363, 0.5), 0.0], [SHAMPOO, Vector3(-0.1, 0.363, 0.8), -PI / 2]]:
		var obj: Node3D = (it[0] as PackedScene).instantiate()
		obj.position = it[1]
		obj.rotation.y = it[2]
		add_child(obj)
	fixed.add_child(shelf_col)
	# la puerta lleva su propia colisión y se mueve con ella
	var door_body := _body(_door)
	var door_steps := 6
	for i in door_steps:
		var mid := lerpf(DOOR_RANGE.x, DOOR_RANGE.y, (i + 0.5) / door_steps)
		var glass := BoxShape3D.new()
		glass.size = Vector3(0.05, 1.9, RADIUS * deg_to_rad(90.0 * (DOOR_RANGE.y - DOOR_RANGE.x) / door_steps) * 1.1)
		_shape(door_body, glass, _arc_dir(mid) * (RADIUS - 0.047) + Vector3(0, 1.05, 0), mid)


func _body(parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = GLASS_LAYER
	parent.add_child(body)
	return body


func _shape(body: StaticBody3D, shape: Shape3D, pos: Vector3, t: float) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	var d := _arc_dir(t)
	col.rotation.y = -atan2(d.z, d.x)
	body.add_child(col)


## Donde se coloca el gato para bañarse: bajo la regadera.
func stand_point() -> Vector3:
	return to_global(Vector3(HEAD.x + 0.05, TRAY, HEAD.z + 0.08))


## Donde sale al terminar: fuera, delante de la puerta.
func exit_point() -> Vector3:
	return to_global(_arc_dir((DOOR_RANGE.x + DOOR_RANGE.y) / 2) * (RADIUS + 0.45))


func can_use(player: CatPlayer) -> bool:
	return player.global_position.distance_to(exit_point()) < USE_DISTANCE \
			or player.global_position.distance_to(stand_point()) < RADIUS * 0.8


func use(player: CatPlayer) -> void:
	_player = player
	# mira hacia la puerta (hacia fuera), así la cámara lo ve de frente
	# (así la cámara, dentro de la ducha, lo ve de frente con la regadera encima)
	player.begin_station(self, stand_point(), exit_point() + Vector3(0, 0.25, 0), false)
	_slide_door(0.0)
	_foam = Node3D.new()
	_foam.name = "Foam"
	player.pet.add_child(_foam)


func station_hint() -> String:
	if _clean_msg > 0.0:
		return "¡Limpio! · E: salir"
	return "1: jabón · 2: champú · 3: regadera · Clic: acariciar · E: salir"


## Objetos para la barra de objetos (iconos provisionales).
func station_items() -> Array:
	return [
		{"icon": load("res://assets/ui/items/soap.png"), "name": "Jabón", "use": on_station_key.bind(KEY_1)},
		{"icon": load("res://assets/ui/items/shampoo.png"), "name": "Champú", "use": on_station_key.bind(KEY_2)},
		{"icon": "🚿", "name": "Regadera", "use": on_station_action},
	]


func on_station_click() -> void:
	_player.pet.pet_reaction()
	_player.care("happiness", 6.0, 2)


## F: abre o cierra la regadera.
func on_station_action() -> void:
	_water_on = not _water_on
	_water.emitting = _water_on


func on_station_key(key: Key) -> void:
	match key:
		KEY_1:
			_add_foam(Vector3(0, 0.3, 0.02), Vector3(0.17, 0.17, 0.15), 22)  # cuerpo
		KEY_2:
			_add_foam(Vector3(0, 0.72, 0.0), Vector3(0.25, 0.18, 0.2), 18)  # cabeza


func on_station_exit() -> void:
	_water_on = false
	_water.emitting = false
	_slide_door(DOOR_OPEN_ANGLE)
	if _foam:
		_foam.queue_free()
		_foam = null
	_player = null


func _process(delta: float) -> void:
	_clean_msg = maxf(0.0, _clean_msg - delta)
	if not _water_on or _foam == null or _foam.get_child_count() == 0:
		return
	# el agua va encogiendo la espuma hasta quitarla
	var shrink := delta / RINSE_TIME
	for bubble in _foam.get_children():
		var s: float = (bubble as Node3D).scale.x - shrink * 1.5
		if s <= 0.05:
			bubble.queue_free()
		else:
			(bubble as Node3D).scale = Vector3.ONE * s
	if _foam.get_child_count() <= 1:
		_clean_msg = 2.5
		_player.pet.happy()
		_player.care("hygiene", 60.0, 15)


## Pompas de espuma sobre un elipsoide del gato (coordenadas del modelo).
func _add_foam(center: Vector3, radii: Vector3, count: int) -> void:
	if _foam == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.35
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized()
		var bubble := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.06, 0.1)
		sphere.height = sphere.radius * 2
		sphere.radial_segments = 12
		sphere.rings = 6
		sphere.surface_set_material(0, mat)
		bubble.mesh = sphere
		bubble.position = center + dir * radii
		bubble.layers = 0
		bubble.set_layer_mask_value(Mirror.LAYER_CAT, true)
		bubble.scale = Vector3.ONE * 0.1
		_foam.add_child(bubble)
		create_tween().tween_property(bubble, "scale", Vector3.ONE, 0.25).set_delay(i * 0.02)


func _slide_door(angle: float) -> void:
	if _door_tween:
		_door_tween.kill()
	_door_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_door_tween.tween_property(_door, "rotation:y", angle, 0.7)


func _make_water() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Water"
	p.position = HEAD - Vector3(0, 0.04, 0)
	p.emitting = false
	p.amount = 400
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.11
	p.direction = Vector3.DOWN
	p.spread = 6.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -9.8, 0)
	var drop := CapsuleMesh.new()
	drop.radius = 0.006
	drop.height = 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.88, 1.0, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.surface_set_material(0, mat)
	p.mesh = drop
	add_child(p)
	return p
