class_name TailSway
extends SkeletonModifier3D
## Dobla la cola un poco hacia atrás mientras la mascota gira, como si se
## quedara rezagada por la inercia, y la regresa suavemente al soltarla.
## Se aplica encima de la animación; no usa resortes para que el movimiento
## sea controlado y nunca exagerado.

const TAIL_BONES := ["Tail.1", "Tail.2", "Tail.3", "Tail.4", "Tail.5", "Tail.6", "Tail.7", "Tail.8",
		"Tail.9", "Tail.10", "Tail.11", "Tail.12", "Tail.13", "Tail.14", "Tail.15", "Tail.16"]

@export var max_angle := 0.045  ## radianes por hueso en la punta (16 vértebras: ~7° en total por tramo)
@export var strength := 0.01  ## cuánto se dobla por cada rad/s de giro
@export var follow_speed := 5.0  ## qué tan rápido alcanza/regresa a su posición

## La mascota actualiza este valor con su velocidad de giro (rad/s).
var spin_velocity := 0.0

var _bend := 0.0
var _bones: PackedInt32Array


func _ready() -> void:
	_bones.clear()
	var skeleton := get_skeleton()
	for bone_name in TAIL_BONES:
		_bones.append(skeleton.find_bone(bone_name))


func _process_modification_with_delta(delta: float) -> void:
	# Signo positivo: la cola se dobla hacia el lado contrario al que se mueve (se rezaga)
	var target := clampf(spin_velocity * strength, -max_angle, max_angle)
	_bend = lerpf(_bend, target, 1.0 - exp(-follow_speed * delta))
	if absf(_bend) < 0.0005:
		return
	var skeleton := get_skeleton()
	for i in _bones.size():
		var bone := _bones[i]
		if bone < 0:
			continue
		# La base casi no se mueve; la punta se dobla más
		var weight := float(i + 1) / _bones.size()
		var rot := skeleton.get_bone_pose_rotation(bone) * Quaternion(Vector3.FORWARD, _bend * weight)
		skeleton.set_bone_pose_rotation(bone, rot)
