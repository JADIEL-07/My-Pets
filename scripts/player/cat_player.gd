class_name CatPlayer
extends CharacterBody3D
## Gato controlado por el jugador.
##   WASD: moverse (según hacia dónde mira la cámara)   Shift: correr
##   Espacio: saltar   Ratón: mirar   V / rueda: primera o tercera persona
##   E: acción de la sala   Clic izquierdo: acariciar   Esc: soltar el ratón

## Se pulsó la tecla de acción (E).
signal interact_pressed

const WALK_SPEED := 2.0
const RUN_SPEED := 4.0
const ACCEL := 10.0  # qué tan rápido alcanza la velocidad (y frena)
const AIR_CONTROL := 0.3
const JUMP_VELOCITY := 4.2
const TURN_SPEED := 10.0  # qué tan rápido gira el cuerpo hacia donde camina

const MOUSE_SENSITIVITY := 0.0025  # radianes por píxel
const PITCH_MIN := -1.2  # ~ -70°
const PITCH_MAX := 0.9  # ~ 50°

# Cámara en tercera persona: pivote sobre el gato y distancia hacia atrás
const THIRD_PIVOT := Vector3(0, 0.9, 0)
const THIRD_DISTANCE := 2.6
# Primera persona: ojos del gato (el modelo mira hacia +Z)
const EYE_HEIGHT := 0.72
const EYE_FORWARD := 0.22

# Animación de caminar: velocidad de reproducción según lo rápido que va
const WALK_ANIM_SPEED := 1.3  # a WALK_SPEED
const MOVING_THRESHOLD := 0.2  # m/s: por debajo se considera quieto

var first_person := false
var pet: Pet

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var cam_yaw: Node3D = $CameraYaw
@onready var cam_pitch: Node3D = $CameraYaw/CameraPitch
@onready var spring: SpringArm3D = $CameraYaw/CameraPitch/SpringArm3D
@onready var camera: Camera3D = $CameraYaw/CameraPitch/SpringArm3D/Camera3D


func _enter_tree() -> void:
	_ensure_input_actions()


func _ready() -> void:
	pet = $Pet
	pet.set_spin_enabled(false)
	cam_yaw.top_level = true  # la cámara no gira con el cuerpo
	cam_yaw.rotation.y = rotation.y + PI  # empieza detrás del gato
	cam_pitch.rotation.x = -0.25
	spring.add_excluded_object(get_rid())
	_apply_camera_mode()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	# Movimiento relativo a la cámara (solo el giro horizontal)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (Basis(Vector3.UP, cam_yaw.rotation.y) * Vector3(input.x, 0, input.y)).normalized()
	var speed := RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED
	var control := 1.0 if is_on_floor() else AIR_CONTROL
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, ACCEL * speed * control * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * speed * control * delta)

	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	else:
		velocity.y -= _gravity * delta
	move_and_slide()

	# El cuerpo mira hacia donde camina; en primera persona, hacia donde mira la cámara
	if first_person:
		rotation.y = cam_yaw.rotation.y + PI
	elif dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-TURN_SPEED * delta))

	_update_animation()


func _process(_delta: float) -> void:
	# La cámara sigue al gato (después de moverlo)
	if first_person:
		var forward := global_basis.z
		cam_yaw.global_position = global_position + Vector3(0, EYE_HEIGHT, 0) + forward * EYE_FORWARD
	else:
		cam_yaw.global_position = global_position + THIRD_PIVOT


## Camina mientras se mueve (más rápido al correr) y vuelve a Idle al parar.
## Las reacciones (caricia, alegría) se interrumpen si empieza a caminar.
func _update_animation() -> void:
	var anim := pet.anim
	var horizontal := Vector2(velocity.x, velocity.z).length()
	if horizontal > MOVING_THRESHOLD:
		if anim.current_animation != "Walk":
			anim.play("Walk", 0.2)
		anim.speed_scale = WALK_ANIM_SPEED * horizontal / WALK_SPEED
	elif anim.current_animation == "Walk":
		anim.speed_scale = 1.0
		anim.play("Idle", 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw.rotation.y -= event.relative.x * MOUSE_SENSITIVITY
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * MOUSE_SENSITIVITY,
				PITCH_MIN, PITCH_MAX)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # clic para volver a jugar
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				set_first_person(true)
			MOUSE_BUTTON_WHEEL_DOWN:
				set_first_person(false)
			MOUSE_BUTTON_LEFT:
				pet.pet_reaction()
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


func _apply_camera_mode() -> void:
	spring.spring_length = 0.0 if first_person else THIRD_DISTANCE
	pet.visible = not first_person  # en primera persona no se ve su propia cabeza
	camera.near = 0.05


## Teclas del juego (se crean por código para no depender del editor).
static func _ensure_input_actions() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT],
		"toggle_camera": [KEY_V], "interact": [KEY_E],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
