extends Room
## Dormitorio: cama, mesita de noche con lámpara, cuadro y alfombra
## (cada mueble es un modelo 3D propio en assets/models/props).
## Con la tecla E se apaga la luz para que la mascota duerma.

const BED := preload("res://assets/models/props/bed.glb")
const RUG := preload("res://assets/models/props/rug.glb")
const PICTURE := preload("res://assets/models/props/picture.glb")
const NIGHTSTAND := preload("res://assets/models/props/nightstand.glb")
const LAMP_OFFSET := Vector3(0, 1.02, 0)  # centro de la pantalla de la lámpara

var lights_on := true
var _lamp: OmniLight3D
var _lamp_glow: Array[MeshInstance3D] = []
var _day_blanket: Array[Node3D] = []
var _sleep_blanket: Array[Node3D] = []


func _init() -> void:
	room_name = "Dormitorio"
	floor_color = Color(0.93, 0.93, 0.93)
	wall_color = Color(0.86, 0.8, 0.96)  # lila suave


func action_name() -> String:
	return "Apagar luz" if lights_on else "Encender luz"


# --- Dormir en la cama --------------------------------------------------------
## Colchón (medido en blender/props/build_bed.py): el gatito se acuesta encima.
const MATTRESS_TOP := 0.62
const SLEEP_SPOT := Vector3(0.0, 0.1, 0.05)  # respecto a la cama: cabeza en la almohada
## En la pose Lie el cuerpo (tumbado, cabeza hacia atrás) queda a ~0,95 y el
## centro del cuerpo a ~1,1 unidades del modelo por encima de su origen.
const LIE_BODY_LIFT := 0.95
const LIE_CENTER := 1.1


## La cámara gira alrededor del cuerpo tumbado, no del origen del gato.
func station_pivot_height(player: CatPlayer) -> float:
	return LIE_CENTER * player.size
const BED_USE_DISTANCE := 1.6

var _bed_pos := Vector3.ZERO
var _sleeper: CatPlayer
var _cover: MeshInstance3D


func action_name_for(player: CatPlayer) -> String:
	if _near_bed(player):
		return "Dormir"
	return action_name()


func interact(player: CatPlayer) -> bool:
	if not _near_bed(player):
		return false
	_sleeper = player
	# la pose Lie sube el cuerpo ~0,95 del modelo: el origen va por debajo del colchón
	var lift := LIE_BODY_LIFT * player.size
	var spot := to_global(_bed_pos + SLEEP_SPOT + Vector3(0, MATTRESS_TOP - lift, 0))
	# se acuesta mirando a los pies de la cama (+Z de la sala)
	player.begin_station(self, spot, spot + global_basis.z, false)
	player.pet.set_sleeping(true)
	player.pet.anim.play("Lie", 0.6)  # pose tumbada hecha para la cama
	if player.stats:
		player.stats.sleeping = true  # dormir recupera la barra de sueño
	pet_in_bed(true)
	return true


func _near_bed(player: CatPlayer) -> bool:
	return player.global_position.distance_to(to_global(_bed_pos)) < BED_USE_DISTANCE


## Cámara desde arriba de la cama mirando al gato dormido.
func station_camera() -> Vector2:
	return Vector2(0.0, -0.75)  # desde los pies, mirando la cara del gato


func station_distance() -> float:
	return 1.25


func station_hint() -> String:
	return "Durmiendo... · Clic: acariciar · E: despertar"


func on_station_click() -> void:
	_sleeper.pet.poke()


## Al despertar baja de la cama por el lado de la puerta.
func exit_point() -> Vector3:
	return to_global(_bed_pos + Vector3(-1.1, 0, 0.6))


func on_station_exit() -> void:
	_sleeper.pet.set_sleeping(false)
	if _sleeper.stats:
		_sleeper.stats.sleeping = false
	pet_in_bed(false)
	_sleeper = null


func _build_props() -> void:
	# Posiciones: cama a la derecha con el cabecero contra la pared del fondo,
	# mesita a su izquierda, cuadro encima y alfombra delante.
	var bed_pos := Vector3(1.6, 0.0, back(0.8))
	_bed_pos = bed_pos
	var nightstand_pos := Vector3(0.45, 0.0, back(0.3))
	# Cama (blender/props/build_bed.py)
	var bed: Node3D = BED.instantiate()
	bed.name = "Bed"
	bed.position = bed_pos
	add_child(bed)
	add_model_collision(bed)
	for node in bed.find_children("*", "Node3D", true, false):
		var n := String(node.name)
		if n.begins_with("Sleep"):
			_sleep_blanket.append(node)
		elif n.begins_with("Blanket") or n.begins_with("SheetFold") or n.begins_with("SidePaw") \
				or n.begins_with("Pillow"):
			_day_blanket.append(node)
	pet_in_bed(false)
	var rug: Node3D = RUG.instantiate()
	rug.name = "Rug"
	rug.position = Vector3(0.0, 0.0, 0.8)
	add_child(rug)
	var picture: Node3D = PICTURE.instantiate()
	picture.name = "Picture"
	picture.position = Vector3(1.2, 2.1, back(0.02))
	add_child(picture)
	var stand: Node3D = NIGHTSTAND.instantiate()
	stand.name = "Nightstand"
	stand.position = nightstand_pos
	add_child(stand)
	add_model_collision(stand)
	_lamp = OmniLight3D.new()
	_lamp.name = "LampLight"
	_lamp.light_color = Color(1.0, 0.8, 0.5)
	_lamp.light_energy = 0.6
	_lamp.omni_range = 2.5
	_lamp.position = nightstand_pos + LAMP_OFFSET
	add_child(_lamp)
	# Partes que brillan (pantalla, aros, huella): se apagan con la lámpara
	for node in stand.find_children("*", "MeshInstance3D", true, false):
		var n := String(node.name)
		if n.begins_with("Shade") or n.begins_with("Rim"):
			_lamp_glow.append(node)


## Al acostarse aparece la manta que la arropa; al levantarse, la manta estirada.
func pet_in_bed(value: bool) -> void:
	for node in _sleep_blanket:
		# la manta con bulto del modelo era para el gato grande de antes y lo
		# atravesaba: en su lugar va una cobija a medida (_sleep_cover)
		node.visible = value and not (String(node.name).begins_with("SleepBlanket") or String(node.name).begins_with("SleepFold"))
	for node in _day_blanket:
		node.visible = not value
	if value and _cover == null:
		_cover = _make_cover()
	if _cover:
		_cover.visible = value


## Manta a medida del gatito tumbado (coordenadas de la cama, medidas en el
## juego): una sola tela que cubre el colchón desde el cuello hasta los pies,
## se eleva suave sobre el cuerpo (el gato llega a 0,84 m), cae por los lados y
## los pies del colchón, y lleva un doblez a la altura del cuello.
const MATTRESS_HALF_W := 0.66
const COVER_FROM := -0.04  # borde del cuello (la cabeza queda fuera)
const COVER_TO := 0.98  # pies del colchón
const COVER_Y := 0.665  # tela apoyada en el colchón
const FOLD_WIDTH := 0.13  # ancho del doblez de sábana
const DROP := 0.24  # cuánto cae por los lados y los pies
const BODY := Vector3(0.0, 0.2, 0.05)  # bulto del cuerpo: x, alto extra, z
const BODY_SIZE := Vector2(0.26, 0.16)  # ancho y largo del bulto


func _cover_height(x: float, z: float) -> float:
	var bump := BODY.y * exp(-pow(x / BODY_SIZE.x, 2) - pow((z - BODY.z) / BODY_SIZE.y, 2))
	return COVER_Y + bump


## Punto de la tela sobre la cama: sigue el colchón y el bulto del cuerpo, y por
## fuera del colchón cuelga hacia abajo redondeando el borde. 'lift' la separa
## un poco de la manta (para el doblez de sábana que va encima).
func _cloth_point(x: float, z: float, lift: float) -> Vector3:
	var p := Vector3(x, _cover_height(clampf(x, -MATTRESS_HALF_W, MATTRESS_HALF_W), minf(z, COVER_TO)) + lift, z)
	var over_x := maxf(0.0, absf(x) - MATTRESS_HALF_W)
	var over_z := maxf(0.0, z - COVER_TO)
	var over := sqrt(over_x * over_x + over_z * over_z)
	if over > 0.0:
		var k := over / DROP
		p.y = COVER_Y - DROP * sin(k * PI / 2) - 0.01 + lift
		var out := Vector3(signf(x) * over_x, 0, over_z).normalized() if over > 0.001 else Vector3.ZERO
		p -= out * (over * (1.0 - cos(k * PI / 2)) * 0.9 - lift)  # la caída se pega al colchón
	return p


## Tela de z0 a z1 (y de lado a lado, con su caída).
func _cloth_mesh(z0: float, z1: float, lift: float, nz: int, uv_rep: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 48
	var w := MATTRESS_HALF_W + DROP
	var pts := []
	for j in nz + 1:
		var row := []
		var z := lerpf(z0, z1, float(j) / nz)
		for i in nx + 1:
			row.append(_cloth_point(lerpf(-w, w, float(i) / nx), z, lift))
		pts.append(row)
	for j in nz:
		for i in nx:
			var quad := [pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i]]
			var uvs := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv((uvs[k] as Vector2) / Vector2(nx, nz) * uv_rep)
				st.add_vertex(quad[k])
	st.generate_normals()
	return st.commit()


func _make_cover() -> MeshInstance3D:
	var bed := get_node("Bed") as Node3D
	var mi := MeshInstance3D.new()
	mi.name = "SleepCover"
	mi.mesh = _cloth_mesh(COVER_FROM, COVER_TO + DROP, 0.0, 48, 2.0)
	var mat: StandardMaterial3D
	var blanket := bed.find_child("SleepBlanket", true, false) as MeshInstance3D
	if blanket and blanket.get_active_material(0) is StandardMaterial3D:
		mat = blanket.get_active_material(0).duplicate()
		mat.uv1_scale = Vector3.ONE
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.15, 0.4, 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # la tela se ve por los dos lados
	mi.material_override = mat
	bed.add_child(mi)
	# doblez de la sábana en el cuello: banda de tela blanca vuelta sobre la
	# manta, con la misma forma (bulto del cuerpo y caída por los lados)
	var fold := MeshInstance3D.new()
	fold.name = "SheetFold"
	fold.mesh = _cloth_mesh(COVER_FROM - 0.01, COVER_FROM + FOLD_WIDTH, 0.012, 8, 1.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.96, 0.96, 1.0)
	fmat.roughness = 0.9
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fold.material_override = fmat
	mi.add_child(fold)
	return mi


## Enciende/apaga la luz del cuarto y la lámpara de la mesita.
func toggle_lights() -> void:
	lights_on = not lights_on
	room_light.light_energy = 1.2 if lights_on else 0.0
	_lamp.light_energy = 0.6 if lights_on else 0.0
	for mesh in _lamp_glow:
		var mat := mesh.get_active_material(0) as StandardMaterial3D
		if mat:
			mat.emission_enabled = lights_on
