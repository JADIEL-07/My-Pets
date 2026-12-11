class_name Pet
extends Node3D
## Mascota principal: reproduce las animaciones del modelo de Blender
## (Idle, Blink, Happy, Pet, Sleep, Lie), se puede girar 360° arrastrando el dedo.
## La cabeza y el cuerpo son rígidos; la cola se mueve poco y se rezaga al girarla.

## Se emite al acostarse en la cama (true) y al levantarse (false).
signal bed_changed(in_bed: bool)

const LOOPING := ["Idle", "Sleep", "Lie", "Walk"]
## Escala al estar acostada en la cama (la pose "Lie" está hecha para este tamaño)
const BED_SCALE := 0.55

# Giro 360
const SPIN_SENSITIVITY := 0.012  # radianes por píxel arrastrado
const SPIN_DAMPING := 3.0  # qué tan rápido frena la inercia
const MAX_SPIN_SPEED := 9.0  # rad/s, ~1.5 vueltas por segundo como máximo
const RETURN_DELAY := 4.0  # segundos sin tocarla antes de volver a mirar al frente
const RETURN_SPEED := 2.5

# Arrastrar por la sala
const CARRY_HEIGHT := 0.5  # qué tan alto se levanta mientras la llevas
const MAX_CARRY_HEIGHT := 0.9  # tope: nunca sube más que esto al llevarla (no llega al techo)
const CARRY_FOLLOW := 14.0  # qué tan rápido sigue al dedo
const SETTLE_TIME := 0.9  # segundos que tarda en bajar suavemente al soltarla

# Zona tocable (en coordenadas del modelo, sin escalar)
const HIT_SIZE := Vector3(0.75, 1.0, 0.6)
const HIT_CENTER := Vector3(0, 0.5, 0)

var sleeping := false
var spin_enabled := true
var carrying := false
var on_bed := false
var anim: AnimationPlayer
var tail_sway: TailSway

var _spin_velocity := 0.0
var _dragging := false
var _idle_time := 0.0
var _home_position: Vector3
var _home_scale := 1.0
var _carry_target: Vector3
var _move_tween: Tween
var _skeleton: Skeleton3D
var _jaw := -1
const MOUTH_OPEN_DEG := 20.0


func _ready() -> void:
	_home_position = position
	_home_scale = scale.x
	anim = find_child("AnimationPlayer", true, false)
	for anim_name in LOOPING:
		if anim.has_animation(anim_name):
			anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	set_mouth_open(0.0)  # la boca abierta solo aparece al cepillarse
	_setup_lids()
	_setup_hitbox()
	# La cola se rezaga un poco cuando la giras
	tail_sway = TailSway.new()
	find_child("Skeleton3D", true, false).add_child(tail_sway)


func _process(delta: float) -> void:
	if carrying:
		position = position.lerp(_carry_target, 1.0 - exp(-CARRY_FOLLOW * delta))
	if not spin_enabled:
		tail_sway.spin_velocity = 0.0
		return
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
			anim.play("Lie" if on_bed else "Sleep", 0.2)
	else:
		pet_reaction()


## Caricia: se restriega feliz con los ojos cerrados. Vuelve sola a Idle.
func pet_reaction() -> void:
	if sleeping:
		return
	anim.play("Pet", 0.3)
	await anim.animation_finished
	if not sleeping and anim.current_animation == "":
		anim.play("Idle", 0.3)


## Reacción alegre (al alimentar, bañar o jugar). Vuelve sola a Idle.
func happy() -> void:
	if sleeping:
		return
	anim.play("Happy", 0.15)
	await anim.animation_finished
	if not sleeping:
		anim.play("Idle", 0.2)


func set_sleeping(value: bool) -> void:
	if on_bed:
		return  # en la cama sigue acostada, con o sin luz
	sleeping = value
	anim.play("Sleep" if sleeping else "Idle", 0.4)


# ----------------------------------------------------------------------------
# Levantar y llevar a la mascota
# ----------------------------------------------------------------------------
func pick_up() -> void:
	_stop_move()
	carrying = true
	_set_on_bed(false)
	sleeping = false
	_carry_target = position + Vector3(0, CARRY_HEIGHT, 0)
	anim.play("Idle", 0.2)


## 'point' es el punto del suelo bajo el dedo (coordenadas globales); su 'y'
## es la altura extra para pasar por encima de un mueble (0 en el suelo).
func carry_to(point: Vector3) -> void:
	_carry_target = Vector3(point.x, minf(CARRY_HEIGHT + point.y, MAX_CARRY_HEIGHT), point.z)


## Vuelve a su lugar de siempre (al cambiar de sala).
func reset_to_home() -> void:
	_stop_move()
	carrying = false
	_set_on_bed(false)
	sleeping = false
	position = _home_position
	rotation.y = 0.0
	anim.play("Idle", 0.2)


func _lie_down() -> void:
	_set_on_bed(true)
	sleeping = true
	anim.play("Lie", 0.5)


func _set_on_bed(value: bool) -> void:
	if on_bed == value:
		return
	on_bed = value
	# En la cama se ve como una mascotita; fuera de ella, a su tamaño normal
	var target := Vector3.ONE * (BED_SCALE if value else _home_scale)
	if not scale.is_equal_approx(target):
		create_tween().tween_property(self, "scale", target, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bed_changed.emit(value)


## Saltito en arco hasta 'target', girando hacia 'facing'.
## Baja suavemente hasta 'target' (sin saltito), girando hacia 'facing'.
## Si 'target_scale' es > 0 cambia de tamaño poco a poco durante la bajada.
func _jump_to(target: Vector3, facing: float, on_landed: Callable, target_scale := -1.0) -> void:
	_stop_move()
	var time := SETTLE_TIME
	_move_tween = create_tween()
	_move_tween.set_parallel()
	_move_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move_tween.tween_property(self, "position:x", target.x, time)
	_move_tween.tween_property(self, "position:z", target.z, time)
	_move_tween.tween_property(self, "rotation:y", facing, time)
	# la altura frena al final, como si se posara
	_move_tween.tween_property(self, "position:y", target.y, time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if target_scale > 0.0:
		_move_tween.tween_property(self, "scale", Vector3.ONE * target_scale, time)
	_move_tween.chain().tween_callback(on_landed)


func _stop_move() -> void:
	if _move_tween:
		_move_tween.kill()


# ----------------------------------------------------------------------------
# Físicas y configuración
# ----------------------------------------------------------------------------
## Los párpados llevan el color del pelaje como color de vértice (COLOR_0):
## se activa en su material, que el importador deja sin usarlo.
func _setup_lids() -> void:
	for lid in find_children("Lid*", "MeshInstance3D", true, false):
		var mi := lid as MeshInstance3D
		var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if mat:
			mat = mat.duplicate()
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = false
			mat.albedo_color = Color.WHITE
			mat.albedo_texture = null
			mi.set_surface_override_material(0, mat)


## Abre la boca del propio modelo: la malla está cortada por la sonrisa y la
## parte de abajo va en el hueso Jaw, que baja girando. Dentro hay una cavidad
## oscura y la lengua (blender/pets/cat.blend). 0 = cerrada, 1 = abierta.
func set_mouth_open(amount: float) -> void:
	if _skeleton == null:
		_skeleton = find_child("Skeleton3D", true, false) as Skeleton3D
		if _skeleton == null:
			return
		_jaw = _skeleton.find_bone("Jaw")
	if _jaw < 0:
		return
	var angle := deg_to_rad(MOUTH_OPEN_DEG) * clampf(amount, 0.0, 1.0)
	_skeleton.set_bone_pose_rotation(_jaw, _skeleton.get_bone_rest(_jaw).basis.get_rotation_quaternion()
			* Quaternion(Vector3.RIGHT, angle))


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
