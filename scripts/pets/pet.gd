class_name Pet
extends Node3D
## Mascota principal: reproduce las animaciones del modelo de Blender
## (Idle, Blink, Happy, Sleep), se puede girar 360° arrastrando el dedo.
## La cabeza y el cuerpo son rígidos; la cola se mueve poco y se rezaga al girarla.

const LOOPING := ["Idle", "Sleep"]

# Giro 360
const SPIN_SENSITIVITY := 0.012  # radianes por píxel arrastrado
const SPIN_DAMPING := 3.0  # qué tan rápido frena la inercia
const MAX_SPIN_SPEED := 9.0  # rad/s, ~1.5 vueltas por segundo como máximo
const RETURN_DELAY := 4.0  # segundos sin tocarla antes de volver a mirar al frente
const RETURN_SPEED := 2.5

# Zona tocable (en coordenadas del modelo, sin escalar)
const HIT_SIZE := Vector3(0.45, 0.8, 0.9)
const HIT_CENTER := Vector3(0, 0.38, 0)

var sleeping := false
var spin_enabled := true
var anim: AnimationPlayer
var tail_sway: TailSway

var _spin_velocity := 0.0
var _dragging := false
var _idle_time := 0.0


func _ready() -> void:
	anim = find_child("AnimationPlayer", true, false)
	for anim_name in LOOPING:
		if anim.has_animation(anim_name):
			anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	_setup_hitbox()
	# La cola se rezaga un poco cuando la giras
	tail_sway = TailSway.new()
	find_child("Skeleton3D", true, false).add_child(tail_sway)


func _process(delta: float) -> void:
	if _dragging:
		_idle_time = 0.0
	else:
		# Inercia: sigue girando y frena poco a poco
		rotation.y += _spin_velocity * delta
		_spin_velocity = move_toward(_spin_velocity, 0.0, absf(_spin_velocity) * SPIN_DAMPING * delta + 0.01)
		_idle_time += delta
		# Después de un rato vuelve a mirar a la cámara
		if _idle_time > RETURN_DELAY and absf(_spin_velocity) < 0.05:
			rotation.y = lerp_angle(rotation.y, 0.0, RETURN_SPEED * delta)
	tail_sway.spin_velocity = _spin_velocity


# ----------------------------------------------------------------------------
# Interacción
# ----------------------------------------------------------------------------
## ¿El rayo de la cámara en esta posición de pantalla toca a la mascota?
func is_hit(camera: Camera3D, screen_pos: Vector2) -> bool:
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 50.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider.get_parent() == self


## Activa o desactiva el giro 360°. Al desactivarlo, vuelve a mirar al frente.
func set_spin_enabled(value: bool) -> void:
	spin_enabled = value
	if not value:
		_dragging = false
		_spin_velocity = 0.0
		rotation.y = wrapf(rotation.y, -PI, PI)
		create_tween().tween_property(self, "rotation:y", 0.0, 0.3)


func begin_drag() -> void:
	_dragging = true
	_spin_velocity = 0.0


## relative_x: píxeles arrastrados en este evento; delta: tiempo del frame.
func drag(relative_x: float, delta: float) -> void:
	var step := relative_x * SPIN_SENSITIVITY
	rotation.y += step
	var target := clampf(step / maxf(delta, 1.0 / 60.0), -MAX_SPIN_SPEED, MAX_SPIN_SPEED)
	_spin_velocity = lerpf(_spin_velocity, target, 0.5)


func end_drag() -> void:
	_dragging = false


## Toque sin arrastrar: rebote elástico y reacción alegre.
func poke() -> void:
	if sleeping:
		anim.play("Blink", 0.1)  # medio despierta
		await anim.animation_finished
		if sleeping:
			anim.play("Sleep", 0.2)
	else:
		happy()


## Reacción alegre (al alimentar, bañar o jugar). Vuelve sola a Idle.
func happy() -> void:
	if sleeping:
		return
	anim.play("Happy", 0.15)
	await anim.animation_finished
	if not sleeping:
		anim.play("Idle", 0.2)


func set_sleeping(value: bool) -> void:
	sleeping = value
	anim.play("Sleep" if sleeping else "Idle", 0.4)


# ----------------------------------------------------------------------------
# Físicas y configuración
# ----------------------------------------------------------------------------
## Caja invisible para detectar toques y arrastres sobre la mascota.
func _setup_hitbox() -> void:
	var area := Area3D.new()
	area.name = "Hitbox"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = HIT_SIZE
	shape.shape = box
	shape.position = HIT_CENTER
	area.add_child(shape)
	add_child(area)
