class_name ChairStation
extends Node3D
## Silla de la cocina donde se sienta el gato. Con E cerca: salta al asiento, se
## sienta mirando a la mesa y la cámara lo mira de frente. La barra de objetos
## muestra el pescado: se arrastra con el ratón hasta el gato y se lo come
## (sube el hambre). E para bajarse.
## Origen: en el suelo, en el centro de la silla; el gato mira hacia +Z.

const SEAT_HEIGHT := 0.6  # sobre un cojín: la mesa (0,75 m) le queda por la cintura
const USE_DISTANCE := 1.0
const FISH := preload("res://assets/models/props/fish.glb")
const FISH_ICON := preload("res://assets/ui/items/fish.png")
const EAT_RADIUS := 90.0  # píxeles: soltar el pescado así de cerca de la cara

var _player: CatPlayer
var _drag: TextureRect
var _eating := 0.0
var _fish_3d: Node3D
var _cushion: MeshInstance3D


func stand_point() -> Vector3:
	return to_global(Vector3(0, SEAT_HEIGHT, 0))


func exit_point() -> Vector3:
	return to_global(Vector3(0, 0, -0.6))


func can_use(player: CatPlayer) -> bool:
	return player.global_position.distance_to(global_position) < USE_DISTANCE


func use(player: CatPlayer) -> void:
	_player = player
	player.begin_station(self, stand_point(), stand_point() + global_basis.z, false)
	_sit_pose(true)
	if _cushion == null:  # cojín sobre el asiento
		_cushion = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.2
		c.bottom_radius = 0.21
		c.height = 0.14
		_cushion.mesh = c
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.55, 0.7)
		_cushion.material_override = m
		_cushion.position.y = SEAT_HEIGHT - 0.07
		add_child(_cushion)
	_cushion.visible = true


## Cámara al otro lado de la mesa, de frente al gato, casi a su altura:
## se ve de la cintura para arriba asomando sobre la mesa.
func station_camera() -> Vector2:
	return Vector2(0.0, -0.3)


func station_distance() -> float:
	return 0.95


## La cámara gira alrededor del pecho del gato sentado.
func station_pivot_height(player: CatPlayer) -> float:
	return player.eye_height() * 0.85


func station_items() -> Array:
	return [{"icon": FISH_ICON, "name": "Pescado (arrástralo hasta el gato)", "use": _start_drag}]


func on_station_click() -> void:
	_player.pet.pet_reaction()
	_player.care("happiness", 6.0, 2)


func on_station_exit() -> void:
	_sit_pose(false)
	if _cushion:
		_cushion.visible = false
	_cancel_drag()
	if _fish_3d:
		_fish_3d.queue_free()
		_fish_3d = null
	_player = null


## Sentado: cuerpo un poco más bajo y echado hacia atrás (patas delante).
func _sit_pose(on: bool) -> void:
	if _player == null:
		return
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_player.pet, "rotation:x", -0.28 if on else 0.0, 0.35)
	t.tween_property(_player.pet, "position:y", -0.04 if on else 0.0, 0.35)


# --- arrastrar el pescado -------------------------------------------------------
func _start_drag() -> void:
	if _drag or _eating > 0.0:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # para poder arrastrarlo
	_drag = TextureRect.new()
	_drag.texture = FISH_ICON
	_drag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drag.size = Vector2(110, 110)
	_drag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.add_child(_drag)
	add_child(layer)
	_drag.position = get_viewport().get_mouse_position() - _drag.size / 2


func _input(event: InputEvent) -> void:
	if _drag == null:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		_drag.position = event.position - _drag.size / 2
	elif (event is InputEventMouseButton and not event.pressed) or (event is InputEventScreenTouch and not event.pressed):
		_drop(event.position)
		get_viewport().set_input_as_handled()


func _drop(pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	var mouth := _mouth_point()
	var near := cam != null and not cam.is_position_behind(mouth) and cam.unproject_position(mouth).distance_to(pos) < EAT_RADIUS
	_cancel_drag()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if near:
		_eat()


func _cancel_drag() -> void:
	if _drag:
		_drag.get_parent().queue_free()
		_drag = null


func _mouth_point() -> Vector3:
	var sk := _player.pet.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk:
		var i := sk.find_bone("Lip.Upper")
		if i >= 0:
			return sk.global_transform * sk.get_bone_global_pose(i).origin
	return _player.global_position + Vector3(0, _player.eye_height() * 0.8, 0)


## El pescado aparece en la boca y se va encogiendo a mordiscos.
func _eat() -> void:
	_eating = 1.6
	_fish_3d = FISH.instantiate()
	add_child(_fish_3d)
	_fish_3d.global_position = _mouth_point() + _player.global_basis.z * 0.05
	_fish_3d.global_rotation = Vector3(0, _player.global_rotation.y + PI / 2, 0)
	var t := create_tween()
	for i in 4:  # cuatro mordiscos
		t.tween_property(_fish_3d, "scale", Vector3.ONE * (1.0 - (i + 1) * 0.24), 0.3)
		t.tween_interval(0.08)
	t.tween_callback(func():
		if _fish_3d:
			_fish_3d.queue_free()
			_fish_3d = null
		_eating = 0.0
		_player.care("hunger", 30.0, 8)
		_player.pet.happy())
