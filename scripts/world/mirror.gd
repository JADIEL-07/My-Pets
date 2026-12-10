class_name Mirror
extends Node3D
## Espejo de verdad: una cámara colocada en el reflejo de la cámara activa
## dibuja la escena en una textura que se pinta sobre el cristal. El cristal
## mira hacia +Z local. Solo trabaja mientras está activo (cuesta un render).

## Capas visuales del juego.
const LAYER_WORLD := 1
const LAYER_CAT := 2  # el gato: el espejo lo ve; en primera persona el jugador no

@export var size := Vector2(0.7, 0.55)
@export var resolution := 768
@export var glass_color := Color(0.72, 0.86, 0.96)

var active := false:
	set = set_active

var _viewport: SubViewport
var _camera: Camera3D
var _quad: MeshInstance3D
var _reflect_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(resolution, int(resolution * size.y / size.x))
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_FRUSTUM
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.cull_mask = 0
	_camera.set_cull_mask_value(LAYER_WORLD, true)
	_camera.set_cull_mask_value(LAYER_CAT, true)
	_viewport.add_child(_camera)
	# nítido: más resolución y suavizado de bordes en la imagen del espejo
	_viewport.size = Vector2i(resolution * 2, int(resolution * 2 * size.y / size.x))
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.use_hdr_2d = false


## La imagen del espejo vuelve a pasar por el tono de color de la cámara
## principal: aquí se dibuja sin tono ni ajustes para no aplicarlos dos veces.
func _mirror_environment() -> void:
	var world_env := get_viewport().find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env == null:
		var root := get_tree().current_scene if get_tree().current_scene else get_tree().root
		world_env = root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env and world_env.environment:
		var env := world_env.environment.duplicate() as Environment
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
		env.adjustment_enabled = false
		env.glow_enabled = false
		_camera.environment = env

	var quad := QuadMesh.new()
	quad.size = size
	_quad = MeshInstance3D.new()
	_quad.name = "Glass"
	_quad.mesh = quad
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_quad)
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = glass_color
	_glass_mat.roughness = 0.1
	_glass_mat.metallic = 0.3
	_reflect_mat = StandardMaterial3D.new()
	_reflect_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reflect_mat.albedo_texture = _viewport.get_texture()
	_reflect_mat.uv1_scale = Vector3(-1, 1, 1)  # el reflejo va al revés
	_reflect_mat.uv1_offset = Vector3(1, 0, 0)
	_quad.material_override = _glass_mat


func set_active(value: bool) -> void:
	active = value
	if not is_inside_tree():
		return
	if value and _camera.environment == null:
		_mirror_environment()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if value else SubViewport.UPDATE_DISABLED
	_quad.material_override = _reflect_mat if value else _glass_mat


func _process(_delta: float) -> void:
	if not active:
		return
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	var n := global_basis.z.normalized()  # normal del cristal, hacia la sala
	var c := global_position
	var p := view.global_position
	var dist := (p - c).dot(n)
	if dist <= 0.01:
		return  # la cámara está detrás del espejo
	var mirrored := p - 2.0 * dist * n
	# La cámara del espejo mira hacia la sala a través del cristal (-Z = n)
	var up := global_basis.y.normalized()
	var z_axis := -n
	var x_axis := up.cross(z_axis).normalized()
	_camera.global_transform = Transform3D(Basis(x_axis, up, z_axis), mirrored)
	# Frustum recortado justo al marco del cristal (el plano cercano es el espejo)
	var to_center := c - mirrored
	var offset := Vector2(to_center.dot(x_axis), to_center.dot(up))
	_camera.set_frustum(size.y, offset, dist, 60.0)
