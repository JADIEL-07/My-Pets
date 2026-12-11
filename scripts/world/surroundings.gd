class_name Surroundings
extends Node3D
## Paisaje alrededor de la casa: prado con lomas (llano junto a la casa),
## bosque en grupos, arbustos, flores, estanque con piedras, camino de tierra
## desde la valla, montañas nevadas al fondo y nubes que se mueven.
## Lo repetido (árboles, arbustos, flores, piedras) va en MultiMesh: cientos de
## copias en una sola llamada de dibujo. Todo es decorativo (sin colisión).

const TREE := preload("res://assets/models/props/tree_low.glb")
const SIZE := 420.0  # lado del terreno
const FLAT_RADIUS := 26.0  # alrededor de la casa el suelo es llano
const HOUSE_CENTER := Vector3(0, 0, -3)
const GRASS := Color(0.5, 0.78, 0.32)
const GRASS_DARK := Color(0.36, 0.63, 0.24)
const POND := Vector3(-38, 0, 30)
const PATH_X := 0.0  # el camino sale del frente de la casa (+Z)

var _noise := FastNoiseLite.new()
var _clouds: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	_noise.seed = 3
	_noise.frequency = 0.012
	_build_ground()
	_build_path()
	_build_pond()
	_build_forest()
	_build_bushes()
	_build_flowers()
	_build_mountains()
	_build_clouds()
	_build_boulders()
	_build_bridge_and_lilies()
	_build_lamps()
	_build_fireflies()
	_build_birds()


func _process(delta: float) -> void:
	for c in _clouds:  # las nubes cruzan el cielo despacio y vuelven a empezar
		c.position.x += delta * c.get_meta("speed")
		if c.position.x > 260:
			c.position.x = -260
	_t += delta
	for b in _birds:  # pájaros dando vueltas y aleteando
		var a: float = _t * b.get_meta("speed") + b.get_meta("phase")
		var r: float = b.get_meta("radius")
		var c: Vector3 = b.get_meta("center")
		b.position = c + Vector3(cos(a) * r, sin(a * 2.0) * 1.5, sin(a) * r)
		b.rotation.y = -a
		var flap := sin(_t * 12.0 + b.get_meta("phase")) * 0.6
		b.get_child(0).rotation.z = flap
		b.get_child(1).rotation.z = -flap
	if _fireflies:  # las luciérnagas suben y bajan
		_fireflies.position.y = sin(_t * 0.8) * 0.3


# --- detalles ----------------------------------------------------------------
var _t := 0.0
var _birds: Array[Node3D] = []
var _fireflies: Node3D


## Rocas grandes repartidas por el prado y junto al bosque.
func _build_boulders() -> void:
	var xf: Array[Transform3D] = []
	for i in 45:
		var p := Vector2(_rng.randf_range(-170, 170), _rng.randf_range(-170, 170))
		if _too_close(p, 32.0) or _on_path(p):
			continue
		var s := _rng.randf_range(0.8, 2.6)
		var basis := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)))
		xf.append(Transform3D(basis.scaled(Vector3(s * 1.4, s * 0.8, s)), Vector3(p.x, height(p.x, p.y) + s * 0.25, p.y)))
	var rock := _sphere(1.0, 7, 4)  # pocas caras: se ven facetadas
	var m := _mat(Color(0.58, 0.58, 0.62))
	_multimesh("Boulders", rock, m, xf)


## Puentecito de madera sobre el estanque y nenúfares con flor.
func _build_bridge_and_lilies() -> void:
	var wood := _mat(Color(0.62, 0.42, 0.25))
	var bridge := Node3D.new()
	bridge.name = "Bridge"
	bridge.position = POND + Vector3(0, 0.25, 0)
	add_child(bridge)
	for i in 12:  # tablones formando un arco
		var t := (i + 0.5) / 12.0
		var plank := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(2.4, 0.12, 1.9)
		plank.mesh = b
		plank.position = Vector3(0, sin(t * PI) * 1.2, (t - 0.5) * 22.0)
		plank.rotation.x = -cos(t * PI) * 0.18
		plank.material_override = wood
		bridge.add_child(plank)
	for side in [-1.0, 1.0]:  # barandillas
		for i in 7:
			var t := i / 6.0
			var post := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.08
			c.bottom_radius = 0.08
			c.height = 1.0
			post.mesh = c
			post.position = Vector3(side * 1.1, sin(t * PI) * 1.2 + 0.55, (t - 0.5) * 22.0)
			post.material_override = wood
			bridge.add_child(post)
	var lily: Array[Transform3D] = []
	var flower: Array[Transform3D] = []
	for i in 22:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(2.5, 9.5)
		var p := POND + Vector3(cos(a) * r, -0.08, sin(a) * r * 0.72)
		if absf(p.x - POND.x) < 1.8:
			continue
		lily.append(Transform3D(Basis.from_euler(Vector3(0, _rng.randf() * TAU, 0)).scaled(Vector3(1, 0.05, 1)), p))
		if _rng.randf() < 0.45:
			flower.append(Transform3D(Basis(), p + Vector3(0.1, 0.12, 0)))
	_multimesh("LilyPads", _sphere(0.6, 12, 4), _mat(Color(0.25, 0.6, 0.25)), lily)
	_multimesh("LilyFlowers", _sphere(0.18, 8, 4), _mat(Color(1.0, 0.6, 0.8)), flower)


## Farolas a lo largo del camino de tierra; se encienden de noche.
func _build_lamps() -> void:
	var pole := _mat(Color(0.18, 0.18, 0.22))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.85, 0.55)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.75, 0.4)
	glow.emission_energy_multiplier = 3.0
	for k in 7:
		var z := 14.0 + k * 18.0
		var side := -1.0 if k % 2 == 0 else 1.0
		var x := sin(z * 0.03) * 6.0 * smoothstep(10.0, 40.0, z) + side * 2.8
		var base := Vector3(x, height(x, z), z)
		var post := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.07
		c.bottom_radius = 0.1
		c.height = 3.2
		post.mesh = c
		post.position = base + Vector3(0, 1.6, 0)
		post.material_override = pole
		add_child(post)
		var bulb := MeshInstance3D.new()
		bulb.mesh = _sphere(0.28, 12, 8)
		bulb.position = base + Vector3(0, 3.35, 0)
		bulb.material_override = glow
		bulb.add_to_group("night_light")
		add_child(bulb)
		var light := OmniLight3D.new()
		light.position = base + Vector3(0, 3.2, 0)
		light.light_color = Color(1.0, 0.8, 0.5)
		light.light_energy = 1.6
		light.omni_range = 9.0
		light.add_to_group("night_light")
		add_child(light)


## Luciérnagas que brillan de noche cerca de la casa y del estanque.
func _build_fireflies() -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 1.0, 0.5)
	var xf: Array[Transform3D] = []
	for i in 120:
		var p := Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-50, 60))
		if _too_close(p, 18.0):
			continue
		xf.append(Transform3D(Basis(), Vector3(p.x, height(p.x, p.y) + _rng.randf_range(0.4, 2.2), p.y)))
	_multimesh("Fireflies", _sphere(0.05, 6, 3), glow, xf)
	_fireflies = get_node("Fireflies")
	_fireflies.add_to_group("night_light")


## Bandadas de pájaros sencillos (cuerpo y dos alas) dando vueltas en el cielo.
func _build_birds() -> void:
	var mat := _mat(Color(0.25, 0.25, 0.3))
	for i in 9:
		var bird := Node3D.new()
		for side in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.9, 0.04, 0.35)
			wing.mesh = b
			wing.position = Vector3(side * 0.45, 0, 0)
			wing.material_override = mat
			var pivot := Node3D.new()
			pivot.add_child(wing)
			bird.add_child(pivot)
		var body := MeshInstance3D.new()
		body.mesh = _sphere(0.18, 8, 4)
		body.scale = Vector3(1, 0.8, 2)
		body.material_override = mat
		bird.add_child(body)
		bird.set_meta("center", Vector3(_rng.randf_range(-60, 60), _rng.randf_range(22, 34), _rng.randf_range(-70, 40)))
		bird.set_meta("radius", _rng.randf_range(12, 25))
		bird.set_meta("speed", _rng.randf_range(0.15, 0.3))
		bird.set_meta("phase", _rng.randf() * TAU)
		add_child(bird)
		_birds.append(bird)


## Altura del terreno: 0 junto a la casa y lomas suaves cuanto más lejos.
func height(x: float, z: float) -> float:
	var d := Vector2(x - HOUSE_CENTER.x, z - HOUSE_CENTER.z).length()
	var ramp := smoothstep(FLAT_RADIUS, FLAT_RADIUS + 30.0, d)
	var h := (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * 9.0 * ramp
	var pd := Vector2(x - POND.x, z - POND.z).length()
	h = lerpf(-0.35, h, smoothstep(9.0, 15.0, pd))  # hueco del estanque
	if absf(x - PATH_X) < 3.0 and z > 7.5:
		h *= 0.4  # el camino va por una vaguada suave
	return h - 0.03  # justo bajo los suelos de las salas


func _build_ground() -> void:
	var n := 140
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for j in n + 1:
		var row := []
		for i in n + 1:
			var x := -SIZE / 2 + SIZE * i / n
			var z := -SIZE / 2 + SIZE * j / n
			row.append(Vector3(x, height(x, z), z))
		pts.append(row)
	for j in n:
		for i in n:
			var q := [pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i]]
			for k in [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = q[k]
				var t := clampf(_noise.get_noise_2d(p.x * 3.0 + 100, p.z * 3.0) * 0.8 + 0.5, 0.0, 1.0)
				st.set_color(GRASS.lerp(GRASS_DARK, t))
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true  # si no, el verde sale lavado (casi blanco)
	mat.roughness = 0.95
	mi.material_override = mat
	add_child(mi)


func _build_path() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := 7.3
	var steps := 60
	for s in steps:
		var za := z0 + s * 3.0
		var zb := za + 3.0
		var wa := 1.4 + 0.25 * sin(za * 0.2)
		var wb := 1.4 + 0.25 * sin(zb * 0.2)
		var xa := sin(za * 0.03) * 6.0 * smoothstep(10.0, 40.0, za)
		var xb := sin(zb * 0.03) * 6.0 * smoothstep(10.0, 40.0, zb)
		var q := [Vector3(xa - wa, 0, za), Vector3(xa + wa, 0, za), Vector3(xb + wb, 0, zb), Vector3(xb - wb, 0, zb)]
		for k in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = q[k]
			p.y = height(p.x, p.z) + 0.03
			st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "DirtPath"
	mi.mesh = st.commit()
	mi.material_override = _mat(Color(0.78, 0.62, 0.42))
	add_child(mi)


func _build_pond() -> void:
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 11.0
	disc.bottom_radius = 11.0
	disc.height = 0.05
	disc.radial_segments = 48
	water.mesh = disc
	water.position = POND + Vector3(0, -0.12, 0)
	water.scale = Vector3(1.0, 1.0, 0.75)
	var m := _mat(Color(0.35, 0.68, 0.95))
	m.roughness = 0.08
	m.metallic_specular = 0.9
	water.material_override = m
	add_child(water)
	var rocks: Array[Transform3D] = []
	for i in 40:
		var a := TAU * i / 40.0 + _rng.randf_range(-0.05, 0.05)
		var p := POND + Vector3(cos(a) * 11.3, 0, sin(a) * 11.3 * 0.75)
		var s := _rng.randf_range(0.4, 0.9)
		rocks.append(Transform3D(Basis.from_euler(Vector3(0, _rng.randf() * TAU, 0)).scaled(Vector3(s * 1.3, s * 0.6, s)), p + Vector3(0, height(p.x, p.z), 0)))
	_multimesh("PondRocks", _sphere(0.5, 8, 5), _mat(Color(0.62, 0.62, 0.66)), rocks)


func _build_forest() -> void:
	var src := TREE.instantiate()
	var tree_mi := src.find_child("*", true, false) as MeshInstance3D
	if tree_mi == null:
		for c in src.find_children("*", "MeshInstance3D", true, false):
			tree_mi = c
	var xf: Array[Transform3D] = []
	var groups := 18
	for g in groups:
		var a := TAU * g / groups + _rng.randf_range(-0.15, 0.15)
		var r := _rng.randf_range(42.0, 150.0)
		var c := Vector2(cos(a), sin(a)) * r
		for t in _rng.randi_range(3, 7):
			var p := c + Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-12, 12))
			if _too_close(p, 34.0) or _on_path(p) or Vector2(p.x - POND.x, p.y - POND.z).length() < 15.0:
				continue
			var s := _rng.randf_range(1.0, 2.2)
			xf.append(Transform3D(Basis.from_euler(Vector3(0, _rng.randf() * TAU, 0)).scaled(Vector3.ONE * s),
					Vector3(p.x, height(p.x, p.y), p.y)))
	if tree_mi:
		_multimesh("Forest", tree_mi.mesh, null, xf)
	src.free()


func _build_bushes() -> void:
	var xf: Array[Transform3D] = []
	for i in 260:
		var p := Vector2(_rng.randf_range(-190, 190), _rng.randf_range(-190, 190))
		if _too_close(p, 31.0) or _on_path(p):
			continue
		var s := _rng.randf_range(0.7, 1.6)
		xf.append(Transform3D(Basis().scaled(Vector3(s * 1.3, s * 0.85, s * 1.1)), Vector3(p.x, height(p.x, p.y) + s * 0.3, p.y)))
	_multimesh("Bushes", _sphere(1.0, 10, 6), _mat(Color(0.3, 0.58, 0.22)), xf)


func _build_flowers() -> void:
	var colors := [Color(1.0, 0.45, 0.6), Color(1.0, 0.88, 0.3), Color(0.75, 0.55, 1.0), Color(1, 1, 1)]
	for ci in colors.size():
		var xf: Array[Transform3D] = []
		for i in 160:
			var p := Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-60, 80))
			if _too_close(p, 28.0) or _on_path(p):
				continue
			xf.append(Transform3D(Basis(), Vector3(p.x, height(p.x, p.y) + 0.12, p.y)))
		_multimesh("Flowers%d" % ci, _sphere(0.13, 8, 4), _mat(colors[ci], true), xf)


func _build_mountains() -> void:
	for i in 11:
		var a := TAU * i / 11.0 + _rng.randf_range(-0.12, 0.12)
		var r := _rng.randf_range(185.0, 205.0)
		var h := _rng.randf_range(45.0, 80.0)
		var base := Vector3(cos(a) * r, -2.0, sin(a) * r)
		var rock := _cone(h * 0.9, h)
		var m := MeshInstance3D.new()
		m.mesh = rock
		m.position = base + Vector3(0, h / 2, 0)
		m.material_override = _mat(Color(0.45, 0.52, 0.6).lerp(Color(0.35, 0.5, 0.42), _rng.randf()))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var snow := MeshInstance3D.new()  # cumbre nevada
		snow.mesh = _cone(h * 0.9 * 0.3, h * 0.3)
		snow.position = base + Vector3(0, h * 0.85 + 0.3, 0)
		snow.material_override = _mat(Color(0.97, 0.98, 1.0))
		snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(snow)


func _build_clouds() -> void:
	var mat := _mat(Color(1, 1, 1), true)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 14:
		var cloud := Node3D.new()
		cloud.position = Vector3(_rng.randf_range(-250, 250), _rng.randf_range(45, 70), _rng.randf_range(-220, 160))
		cloud.set_meta("speed", _rng.randf_range(1.0, 2.5))
		for b in _rng.randi_range(4, 7):
			var puff := MeshInstance3D.new()
			puff.mesh = _sphere(1.0, 12, 8)
			var s := _rng.randf_range(5.0, 9.0)
			puff.scale = Vector3(s * 1.4, s * 0.8, s)
			puff.position = Vector3(b * 7.0 - 20 + _rng.randf_range(-2, 2), _rng.randf_range(-1, 2), _rng.randf_range(-4, 4))
			puff.material_override = mat
			if b == 0:
				puff.add_to_group("cloud")  # todas comparten material: basta uno
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cloud.add_child(puff)
		add_child(cloud)
		_clouds.append(cloud)


# --- ayudantes ---------------------------------------------------------------
func _too_close(p: Vector2, r: float) -> bool:
	return Vector2(p.x - HOUSE_CENTER.x, p.y - HOUSE_CENTER.z).length() < r


func _on_path(p: Vector2) -> bool:
	return p.y > 6.0 and absf(p.x - sin(p.y * 0.03) * 6.0 * smoothstep(10.0, 40.0, p.y)) < 4.0


func _multimesh(node_name: String, mesh: Mesh, mat: Material, xf: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if mat:
		mmi.material_override = mat
	add_child(mmi)


func _sphere(r: float, seg: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = seg
	s.rings = rings
	return s


func _cone(radius: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = radius
	c.height = h
	c.radial_segments = 10
	return c


func _mat(color: Color, no_shadow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if no_shadow:
		m.disable_receive_shadows = true
	return m
