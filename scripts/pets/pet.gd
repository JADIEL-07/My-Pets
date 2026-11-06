class_name Pet
extends Node3D
## Mascota principal: reproduce las animaciones del modelo de Blender
## (Idle, Blink, Happy, Sleep), se puede girar 360° arrastrando el dedo
## y tiene físicas secundarias (cola y orejas con resortes).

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
var anim: AnimationPlayer
var springs: SpringBoneSimulator3D

var _spin_velocity := 0.0
var _dragging := false
var _idle_time := 0.0
var _base_scale: Vector3
var _bounce: Tween


func _ready() -> void:
	_base_scale = scale
	_enable_fur_colors(self)
	anim = find_child("AnimationPlayer", true, false)
	for anim_name in LOOPING:
		if anim.has_animation(anim_name):
			anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	_setup_springs()
	_setup_hitbox()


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

	# Al girar, la cola y las orejas se van hacia afuera por la fuerza centrífuga
	if springs:
		var side := global_basis.x.normalized()
		springs.external_force = side * clampf(-_spin_velocity * 0.4, -3.0, 3.0)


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
	_squash()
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
## Squash & stretch: se aplasta y rebota como gelatina.
func _squash() -> void:
	if _bounce:
		_bounce.kill()
	var squash := _base_scale * Vector3(1.12, 0.85, 1.12)
	var stretch := _base_scale * Vector3(0.95, 1.08, 0.95)
	_bounce = create_tween().set_trans(Tween.TRANS_SINE)
	_bounce.tween_property(self, "scale", squash, 0.08)
	_bounce.tween_property(self, "scale", stretch, 0.12)
	_bounce.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_bounce.tween_property(self, "scale", _base_scale, 0.5)


## Cola y orejas con resortes: siguen la animación pero con rebote e inercia.
func _setup_springs() -> void:
	var skeleton: Skeleton3D = find_child("Skeleton3D", true, false)
	springs = SpringBoneSimulator3D.new()
	springs.name = "Springs"
	skeleton.add_child(springs)
	springs.setting_count = 3
	# Cola: cadena completa, flexible
	_spring(0, "Tail.1", "Tail.4", 1.2, 0.35, 0.02)
	# Orejas: un solo hueso cada una, más rígidas
	_spring(1, "Ear.L", "Ear.L", 3.5, 0.5, 0.0)
	_spring(2, "Ear.R", "Ear.R", 3.5, 0.5, 0.0)


func _spring(i: int, root_bone: String, end_bone: String, stiffness: float, drag_amount: float, gravity: float) -> void:
	springs.set_root_bone_name(i, root_bone)
	springs.set_end_bone_name(i, end_bone)
	springs.set_extend_end_bone(i, true)
	springs.set_end_bone_length(i, 0.08)
	springs.set_stiffness(i, stiffness)
	springs.set_drag(i, drag_amount)
	springs.set_gravity(i, gravity)
	springs.set_radius(i, 0.02)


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


## El pelaje viene pintado en colores de vértice (COLOR_0) desde Blender,
## pero el importador de Godot no los activa en el material.
func _enable_fur_colors(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var mat := node.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and mat.resource_name == "Fur":
				mat.vertex_color_use_as_albedo = true
	for child in node.get_children():
		_enable_fur_colors(child)
