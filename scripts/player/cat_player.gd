class_name CatPlayer
extends CharacterBody3D
## Gato controlado por el jugador.
##   WASD: moverse (según hacia dónde mira la cámara)   Shift: correr
##   Espacio: saltar   Ratón: mirar   V / rueda: primera o tercera persona
##   E: acción de la sala   Clic izquierdo: acariciar   Esc: soltar el ratón
## También puede "usar" un mueble (p. ej. el lavamanos): la cámara se acerca a
## sus ojos, se ven sus manos y el mueble decide qué hacer con el clic.

## Se pulsó la tecla de acción (E) fuera de un mueble.
signal interact_pressed

## Tamaño del gato: 1 = el modelo tal cual (1 m de alto). De bebé mide 0,35 m
## y crecerá hasta adulto; cámara, colisión y manos se ajustan a este valor.
const BABY_SIZE := 0.35
const ADULT_SIZE := 0.6

const WALK_SPEED := 1.2
const RUN_SPEED := 2.8
const ACCEL := 10.0  # qué tan rápido alcanza la velocidad (y frena)
const AIR_CONTROL := 0.3
const JUMP_VELOCITY := 3.6
const TURN_SPEED := 10.0  # qué tan rápido gira el cuerpo hacia donde camina

const MOUSE_SENSITIVITY := 0.0025  # radianes por píxel
const PITCH_MIN := -1.2  # ~ -70°
const PITCH_MAX := 0.9  # ~ 50°
const STATION_LOOK_RANGE := 1.0  # en el lavamanos se mira alrededor (~57° a cada lado y abajo)

# Medidas del modelo a tamaño 1 (se multiplican por 'size')
const MODEL_PIVOT := 0.9  # pivote de la cámara en tercera persona
const MODEL_CAM_DISTANCE := 2.6
const MODEL_EYE_HEIGHT := 0.72  # ojos (el modelo mira hacia +Z)
const MODEL_EYE_FORWARD := 0.22
const MODEL_RADIUS := 0.28  # cápsula de colisión
const MODEL_HEIGHT := 0.95
const MODEL_STRIDE_SPEED := 2.0  # m/s a los que la animación Walk va a velocidad 1.3
const CAMERA_BLEND_TIME := 0.6  # cambio suave entre tercera y primera persona
const NORMAL_FOV := 70.0
const STATION_CAM_DISTANCE := 1.0  # en la ducha: se ve el gato entero y el estante detrás
const STATION_FOV := 55.0  # poco zoom al usar el lavamanos: se ve el espejo y alrededor

# Animación de caminar: velocidad de reproducción según lo rápido que va
const WALK_ANIM_SPEED := 1.3
const MOVING_THRESHOLD := 0.1  # m/s: por debajo se considera quieto

## Tamaño actual del gato (ver BABY_SIZE / ADULT_SIZE).
var size := BABY_SIZE:
	set = set_size
var first_person := false
## Necesidades de la mascota (las pone la escena principal).
var stats: PetStats
var _spring_mask := 1


## Cuidar a la mascota: sube una necesidad si hay estadísticas.
func care(stat: String, amount: float, reward := 5) -> void:
	if stats:
		stats.care(stat, amount, reward)
var pet: Pet
## Mueble que se está usando (o null). Debe tener on_station_click() y on_station_exit().
var station: Node = null

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _eye_blend := 0.0  # 0 = tercera persona, 1 = ojos del gato
var _blend_tween: Tween
var _station_yaw := 0.0
var _station_pitch := 0.0
var _station_fp := true  # el mueble se usa en primera persona (lavamanos) o se ve al gato (ducha)

@onready var cam_yaw: Node3D = $CameraYaw
@onready var cam_pitch: Node3D = $CameraYaw/CameraPitch
@onready var spring: SpringArm3D = $CameraYaw/CameraPitch/SpringArm3D
@onready var camera: Camera3D = $CameraYaw/CameraPitch/SpringArm3D/Camera3D


func _enter_tree() -> void:
	_ensure_input_actions()


func _ready() -> void:
	pet = $Pet
	pet.set_spin_enabled(false)
	# El gato va en su propia capa: el espejo lo ve; en primera persona la cámara no
	for node in pet.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = 0
		(node as VisualInstance3D).set_layer_mask_value(Mirror.LAYER_CAT, true)
	cam_yaw.top_level = true  # la cámara no gira con el cuerpo
	cam_yaw.rotation.y = rotation.y + PI  # empieza detrás del gato
	cam_pitch.rotation.x = -0.25
	spring.add_excluded_object(get_rid())
	# las mamparas: el gato choca con ellas y la cámara tampoco las atraviesa
	collision_mask |= ShowerStation.GLASS_LAYER
	spring.collision_mask |= ShowerStation.GLASS_LAYER
	camera.near = 0.02
	set_size(size)
	_apply_camera_mode(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Cambia el tamaño del gato (al crecer): modelo, colisión y manos.
func set_size(value: float) -> void:
	size = value
	if not is_node_ready():
		return
	pet.scale = Vector3.ONE * size
	var col := $Collision as CollisionShape3D
	var capsule := (col.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	capsule.radius = MODEL_RADIUS * size
	capsule.height = MODEL_HEIGHT * size
	col.shape = capsule
	col.position.y = capsule.height / 2.0


func eye_height() -> float:
	return MODEL_EYE_HEIGHT * size


func eye_forward() -> float:
	return MODEL_EYE_FORWARD * size


## Cámara en tercera persona: un poco más alta y lejos que el gato, para ver la casa.
func third_pivot() -> float:
	return MODEL_PIVOT * size + 0.25


func third_distance() -> float:
	return MODEL_CAM_DISTANCE * size + 0.6


func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	if station == null:
		# Movimiento relativo a la cámara (solo el giro horizontal)
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = (Basis(Vector3.UP, cam_yaw.rotation.y) * Vector3(input.x, 0, input.y)).normalized()
	var speed := RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED
	var control := 1.0 if is_on_floor() else AIR_CONTROL
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, ACCEL * speed * control * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * speed * control * delta)

	if is_on_floor():
		if station == null and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	else:
		velocity.y -= _gravity * delta
	if station == null:
		_step_up(dir, delta)
		move_and_slide()

	# El cuerpo mira hacia donde camina; en primera persona, hacia donde mira la cámara
	if station != null:
		pass  # lo coloca begin_station()
	elif first_person:
		rotation.y = cam_yaw.rotation.y + PI
	elif dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-TURN_SPEED * delta))

	_update_animation()


## Sube escalones bajos (plato de ducha, bordillos): si al avanzar choca con
## algo de menos de STEP_HEIGHT de alto, se coloca encima.
const STEP_HEIGHT := 0.16


func _step_up(dir: Vector3, delta: float) -> void:
	if not is_on_floor() or dir.length() < 0.1:
		return
	var motion := dir * maxf(Vector2(velocity.x, velocity.z).length(), WALK_SPEED) * delta
	if not test_move(global_transform, motion):
		return  # no hay obstáculo delante
	var up := global_transform.translated(Vector3(0, STEP_HEIGHT, 0))
	if test_move(global_transform, Vector3(0, STEP_HEIGHT, 0)) or test_move(up, motion):
		return  # techo encima o el obstáculo es más alto que un escalón
	# sube y avanza; la gravedad y el ajuste al suelo lo apoyan encima
	global_position += Vector3(0, STEP_HEIGHT, 0) + motion


func _process(_delta: float) -> void:
	# La cámara sigue al gato (después de moverlo), mezclando tercera y primera persona
	var eye := global_position + Vector3(0, eye_height(), 0) + global_basis.z * eye_forward()
	var pivot := global_position + Vector3(0, third_pivot(), 0)
	if station != null and not _station_fp:
		pivot = global_position + Vector3(0, MODEL_HEIGHT * size * 0.5, 0)  # en la ducha: centro del cuerpo del gato
		if station.has_method("station_pivot_height"):
			pivot = global_position + Vector3(0, station.station_pivot_height(self), 0)
	cam_yaw.global_position = pivot.lerp(eye, _eye_blend)
	# usando un mueble en tercera persona (ducha) la cámara se acerca al gato
	var dist := STATION_CAM_DISTANCE if (station != null and not _station_fp) else third_distance()
	if station != null and station.has_method("station_distance"):
		dist = station.station_distance()
	# con encuadre fijo (cama) la cámara no choca con el colchón ni la manta
	var free_cam: bool = station != null and station.has_method("station_distance")
	if free_cam and spring.collision_mask != 0:
		_spring_mask = spring.collision_mask
		spring.collision_mask = 0
	elif not free_cam and spring.collision_mask == 0:
		spring.collision_mask = _spring_mask
	spring.spring_length = lerpf(spring.spring_length, dist * (1.0 - _eye_blend), 0.15)
	# en primera persona la cámara no dibuja al gato (no se ve su propia cabeza)
	camera.set_cull_mask_value(Mirror.LAYER_CAT, _eye_blend < 0.6)


## Camina mientras se mueve (más rápido al correr) y vuelve a Idle al parar.
## Las reacciones (caricia, alegría) se interrumpen si empieza a caminar.
func _update_animation() -> void:
	var anim := pet.anim
	var horizontal := Vector2(velocity.x, velocity.z).length()
	if horizontal > MOVING_THRESHOLD and station == null:
		if anim.current_animation != "Walk":
			anim.play("Walk", 0.2)
		# patas cortas: cuanto más pequeño, más rápido mueve las patas
		anim.speed_scale = clampf(WALK_ANIM_SPEED * horizontal / (MODEL_STRIDE_SPEED * size), 0.5, 3.5)
	elif anim.current_animation == "Walk":
		anim.speed_scale = 1.0
		anim.play("Idle", 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and station != null and station.has_method("wants_mouse") and station.wants_mouse():
		station.on_station_mouse(event.relative)  # p. ej. mover el cepillo de dientes
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw.rotation.y -= event.relative.x * MOUSE_SENSITIVITY
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * MOUSE_SENSITIVITY,
				PITCH_MIN, PITCH_MAX)
		if station != null and _station_fp:  # en el lavamanos solo se mira un poco; en la ducha, 360°
			cam_yaw.rotation.y = _station_yaw + clampf(angle_difference(_station_yaw, cam_yaw.rotation.y),
					-STATION_LOOK_RANGE, STATION_LOOK_RANGE)
			cam_pitch.rotation.x = clampf(cam_pitch.rotation.x,
					_station_pitch - STATION_LOOK_RANGE, _station_pitch + STATION_LOOK_RANGE)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # clic para volver a jugar
			return
		if station != null:
			if event.button_index == MOUSE_BUTTON_LEFT:
				station.on_station_click()
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				set_first_person(true)
			MOUSE_BUTTON_WHEEL_DOWN:
				set_first_person(false)
			MOUSE_BUTTON_LEFT:
				pet.pet_reaction()
				care("happiness", 6.0, 2)
	elif station != null and event.is_action_pressed("station_action"):
		if station.has_method("on_station_action"):
			station.on_station_action()
	elif station != null and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_C] and station.has_method("on_station_key"):  # los números los usa la barra de objetos
		station.on_station_key(event.physical_keycode)
	elif station != null and (event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel")):
		end_station()
	elif event.is_action_pressed("toggle_camera"):
		set_first_person(not first_person)
	elif event.is_action_pressed("interact"):
		interact_pressed.emit()
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func set_first_person(value: bool) -> void:
	if first_person == value:
		return
	first_person = value
	if value:
		# al entrar mira hacia donde mira el gato
		cam_yaw.rotation.y = rotation.y + PI
	_apply_camera_mode()


func _apply_camera_mode(instant := false) -> void:
	var target := 1.0 if (first_person or (station != null and _station_fp)) else 0.0
	if _blend_tween:
		_blend_tween.kill()
	if instant:
		_eye_blend = target
		return
	_blend_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_blend_tween.tween_property(self, "_eye_blend", target, CAMERA_BLEND_TIME)


## Usa un mueble: el gato salta hasta 'stand' (puede estar en alto, p. ej. la
## encimera) mirando a 'look_at_point', la cámara se acerca a sus ojos y
## aparecen sus manos. 'user' recibe los clics y puede tener exit_point().
func begin_station(user: Node, stand: Vector3, look_at_point: Vector3, first_person_view := true) -> void:
	station = user
	_station_fp = first_person_view
	velocity = Vector3.ZERO
	var flat := look_at_point - stand
	var body_yaw := atan2(flat.x, flat.z)  # el modelo mira hacia +Z
	var eye := stand + Vector3(0, eye_height(), 0) + Vector3(sin(body_yaw), 0, cos(body_yaw)) * eye_forward()
	var to_target := look_at_point - eye
	if first_person_view:
		_station_yaw = body_yaw + PI
		_station_pitch = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	else:
		# la cámara se pone delante del gato y lo mira a la cara
		_station_yaw = body_yaw
		_station_pitch = -0.2
		# el mueble puede pedir su propio encuadre (p. ej. la cama: desde arriba)
		if user.has_method("station_camera"):
			var view: Vector2 = user.station_camera()  # x: giro respecto al cuerpo, y: inclinación
			_station_yaw = body_yaw + view.x
			_station_pitch = view.y
	_hop_to(stand)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, body_yaw), CAMERA_BLEND_TIME)
	t.tween_property(cam_yaw, "rotation:y",
			cam_yaw.rotation.y + angle_difference(cam_yaw.rotation.y, _station_yaw), CAMERA_BLEND_TIME)
	t.tween_property(cam_pitch, "rotation:x", _station_pitch, CAMERA_BLEND_TIME)
	pet.anim.play("Idle", 0.2)
	if first_person_view:
		create_tween().tween_property(camera, "fov", STATION_FOV, CAMERA_BLEND_TIME)
	_apply_camera_mode()


## Deja el mueble y vuelve a la cámara de antes.
func end_station() -> void:
	if station == null:
		return
	var user := station
	station = null
	create_tween().tween_property(camera, "fov", NORMAL_FOV, CAMERA_BLEND_TIME)
	cam_pitch.rotation.x = -0.25 if not first_person else cam_pitch.rotation.x
	_apply_camera_mode()
	if user.has_method("exit_point"):
		_hop_to(user.exit_point())  # baja del mueble
	user.on_station_exit()


## Saltito en arco hasta 'target' (sube a un mueble o baja de él).
func _hop_to(target: Vector3) -> void:
	var start := global_position
	var arc := maxf(0.15, absf(target.y - start.y) * 0.5 + 0.12)
	create_tween().tween_method(func(t: float) -> void:
		global_position = start.lerp(target, t) + Vector3(0, sin(t * PI) * arc, 0),
		0.0, 1.0, CAMERA_BLEND_TIME * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Teclas del juego (se crean por código para no depender del editor).
static func _ensure_input_actions() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT],
		"toggle_camera": [KEY_V], "interact": [KEY_E], "station_action": [KEY_F],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
