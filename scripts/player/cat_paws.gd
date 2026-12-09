class_name CatPaws
extends Node3D
## Manos del gato en primera persona (van pegadas a la cámara). Brazos con el
## pelaje atigrado y manos blancas como las del modelo. Se dibujan en su propia
## capa para que no salgan en el espejo.

const FUR := Color(0.36, 0.25, 0.18)
const STRIPE := Color(0.16, 0.11, 0.08)
const MITT := Color(0.97, 0.94, 0.91)
const PAD := Color(0.95, 0.62, 0.65)

const REST_L := Vector3(-0.12, -0.19, -0.42)
const REST_R := Vector3(0.12, -0.19, -0.42)

var _left: Node3D
var _right: Node3D
var _time := 0.0
var _washing := 0.0  # segundos que quedan frotándose las manos


func _ready() -> void:
	_left = _make_paw("PawL", -1)
	_right = _make_paw("PawR", 1)
	visible = false


## Se frota las manos un rato (bajo el grifo).
func wash(seconds := 2.5) -> void:
	_washing = seconds


func is_washing() -> bool:
	return _washing > 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var breathe := sin(_time * 2.0) * 0.006
	if _washing > 0.0:
		_washing -= delta
		var a := _time * 11.0
		# las manos se juntan y frotan en círculos, un poco más abajo (en el lavabo)
		var center := Vector3(0, -0.22, -0.44)
		_left.position = center + Vector3(-0.045 + cos(a) * 0.03, sin(a) * 0.02, 0)
		_right.position = center + Vector3(0.045 - cos(a) * 0.03, -sin(a) * 0.02, 0)
		_left.rotation = Vector3(-0.5, 0.0, -0.9)
		_right.rotation = Vector3(-0.5, 0.0, 0.9)
	else:
		_left.position = _left.position.lerp(REST_L + Vector3(0, breathe, 0), 1.0 - exp(-10.0 * delta))
		_right.position = _right.position.lerp(REST_R + Vector3(0, -breathe, 0), 1.0 - exp(-10.0 * delta))
		_left.rotation = _left.rotation.lerp(Vector3(-0.35, 0.15, -0.25), 1.0 - exp(-10.0 * delta))
		_right.rotation = _right.rotation.lerp(Vector3(-0.35, -0.15, 0.25), 1.0 - exp(-10.0 * delta))


## Brazo (cilindro peludo con rayas) que acaba en una mano blanca con almohadilla.
func _make_paw(node_name: String, side: int) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	add_child(root)
	# brazo: sale desde abajo de la pantalla hasta la mano (un poco hacia la cámara)
	var arm_pivot := Node3D.new()
	arm_pivot.rotation.x = 0.45
	root.add_child(arm_pivot)
	var arm := _mesh(_capsule(0.04, 0.32), FUR)
	arm.position = Vector3(0, -0.16, 0)
	arm_pivot.add_child(arm)
	for i in 3:
		var stripe := _mesh(_cylinder(0.042, 0.016), STRIPE)
		stripe.position = Vector3(0, -0.07 - 0.065 * i, 0)
		arm_pivot.add_child(stripe)
	# mano
	var mitt := _mesh(_sphere(0.055), MITT)
	mitt.scale = Vector3(1.0, 0.8, 1.15)
	root.add_child(mitt)
	var pad := _mesh(_sphere(0.022), PAD)
	pad.position = Vector3(0, -0.035, -0.01)
	root.add_child(pad)
	root.position = REST_L if side < 0 else REST_R
	return root


func _mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.layers = 0
	mi.set_layer_mask_value(Mirror.LAYER_FP, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	return m


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	return m


func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2
	return m
