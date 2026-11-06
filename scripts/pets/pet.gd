class_name Pet
extends Node3D
## Mascota principal: reproduce las animaciones del modelo de Blender
## (Idle, Blink, Happy, Sleep) según lo que pase en el juego.

const LOOPING := ["Idle", "Sleep"]

var sleeping := false
var anim: AnimationPlayer


func _ready() -> void:
	_enable_fur_colors(self)
	anim = find_child("AnimationPlayer", true, false)
	for anim_name in LOOPING:
		if anim.has_animation(anim_name):
			anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")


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
