extends Node3D
## Escena principal: la casa en 3D. El patio está en el centro y cada
## habitación da a él por su puerta: dormitorio al fondo, cocina a la
## izquierda y baño a la derecha. El gato se controla con WASD y ratón.

const PATIO := preload("res://scenes/world/rooms/patio.tscn")
## Habitaciones alrededor del patio: escena, lado del patio en el que va
## (dirección hacia fuera) y giro para que su puerta (+Z) mire al patio.
const ROOMS_AROUND := [
	[preload("res://scenes/world/rooms/bedroom.tscn"), Vector3(0, 0, -1), 0.0],
	[preload("res://scenes/world/rooms/kitchen.tscn"), Vector3(-1, 0, 0), PI / 2],
	[preload("res://scenes/world/rooms/bathroom.tscn"), Vector3(1, 0, 0), -PI / 2],
]
const CONTROLS_TEXT := "WASD moverse · Shift correr · Espacio saltar · Ratón mirar · V cámara · Clic acariciar · Esc soltar ratón"

var rooms: Array[Room] = []
var stats: PetStats
var settings: SettingsPanel
var item_bar: ItemBar
var hint_bar: HintBar


func open_settings() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	settings.open()
var current := -1

@onready var player: CatPlayer = $Player
@onready var title_label: Label = $UI/Title
@onready var action_label: Label = $UI/ActionHint
@onready var controls_label: Label = $UI/Controls


func _ready() -> void:
	var patio: Room = PATIO.instantiate()
	$Rooms.add_child(patio)
	rooms.append(patio)
	for entry in ROOMS_AROUND:
		var room: Room = entry[0].instantiate()
		var side: Vector3 = entry[1]
		# pegada a la pared del patio: medio patio + media habitación
		var patio_half := patio.room_depth / 2.0 if side.z != 0 else patio.room_width / 2.0
		room.position = side * (patio_half + room.room_depth / 2.0)
		room.rotation.y = entry[2]
		room.own_roof = false  # la casa pone un tejado común (_build_house_roof)
		room.exterior_color = HOUSE_WALL  # por fuera, todas del color de la fachada
		$Rooms.add_child(room)
		rooms.append(room)
	_build_house_roof(patio.room_width / 2.0, rooms[1].room_depth, rooms[1].room_width, rooms[1].room_height)
	_build_surroundings()
	# optimización: piezas simples quietas juntadas en una malla por material
	# (cada sala por separado, para que se sigan ocultando las que no se ven)
	for room in rooms:
		MeshMerger.merge(room)
	MeshMerger.merge($HouseRoof)
	MeshMerger.merge($Surroundings)
	controls_label.text = CONTROLS_TEXT
	controls_label.visible = false
	player.interact_pressed.connect(_on_interact)
	# necesidades de la mascota y la interfaz
	stats = PetStats.new()
	stats.name = "PetStats"
	add_child(stats)
	player.stats = stats
	var hud := Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.setup(stats)
	hud.action_pressed.connect(_on_interact)
	hud.feed_pressed.connect(func():
		stats.care("hunger", 25.0)
		player.pet.happy())
	hud.camera_pressed.connect(func(): player.set_first_person(not player.first_person))
	# barra de objetos: aparece al usar un mueble que ofrece objetos
	item_bar = ItemBar.new()
	item_bar.name = "ItemBar"
	hud.add_child(item_bar)
	hint_bar = HintBar.new()
	hint_bar.name = "HintBar"
	hud.add_child(hint_bar)
	# ventana de Ajustes (botón del menú); con ella abierta el ratón queda libre
	settings = SettingsPanel.new()
	settings.name = "Settings"
	hud.add_child(settings)
	settings.closed.connect(func(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	hud.menu_pressed.connect(func(item: String):
		if item == "Ajustes":
			open_settings())
	title_label.position.y = 96  # nombre de la sala debajo de las barras


## Una sola casa en U alrededor del patio: rellena las esquinas entre
## habitaciones con dos bloques cerrados y pone un tejado a dos aguas común:
## el ala del fondo (dormitorio y esquinas) de punta a punta, y las alas de
## los lados (cocina y baño) que se unen a ella.
const ROOF_RISE := 2.4
const ROOF_OVERHANG := 0.5
const ROOF_THICK := 0.2
const ROOF_COLOR := Color(0.9, 0.38, 0.22)
const HOUSE_WALL := Color(0.98, 0.8, 0.6)  # mismo melocotón que la fachada del patio
const TRIM_COLOR := Color(1.0, 0.93, 0.78)  # tablas de remate y alero
const TILE_R := 0.13  # radio de cada hilera de tejas
const TILE_STEP := 0.2


func _build_house_roof(patio_half: float, wing_depth: float, wing_len: float, wall_h: float) -> void:
	var house := Node3D.new()
	house.name = "HouseRoof"
	add_child(house)
	var outer := patio_half + wing_depth  # borde exterior de la casa
	var mid := patio_half + wing_depth / 2  # eje de cada ala
	var base := wall_h + 0.2
	# esquinas del fondo: bloques cerrados que unen dormitorio con cocina y baño
	for sx in [-1.0, 1.0]:
		_solid(house, Vector3(wing_depth, wall_h + 0.2, wing_depth), Vector3(sx * mid, (wall_h + 0.2) / 2, -mid), HOUSE_WALL)
	# ala del fondo: de un extremo de la casa al otro (cumbrera a lo largo de X)
	_gable_roof(house, Vector3(0, base, -mid), outer * 2, wing_depth, true, [true, true])
	# alas de los lados: cumbrera a lo largo de Z, desde la cumbrera del fondo hasta el frente
	var side_end := wing_len / 2  # frente de las alas (z)
	var side_len := side_end + mid
	for sx in [-1.0, 1.0]:
		_gable_roof(house, Vector3(sx * mid, base, (side_end - mid) / 2), side_len, wing_depth, false, [true, false])  # hastial en el frente (girada, -X local = +Z)


## Tejado a dos aguas de 'length' a lo largo de su cumbrera y 'depth' de ancho.
## 'gables' dice en qué extremos (inicio, fin) se cierra con un hastial.
func _gable_roof(parent: Node3D, center: Vector3, length: float, depth: float, along_x: bool, gables: Array) -> void:
	var roof := Node3D.new()
	roof.position = center
	if not along_x:
		roof.rotation.y = PI / 2
	parent.add_child(roof)
	var half_d := depth / 2 + ROOF_OVERHANG
	var slope := atan2(ROOF_RISE, depth / 2)
	var slab_len := half_d / cos(slope)
	var w := length + ROOF_OVERHANG * 2
	for s in [-1.0, 1.0]:
		var c := Vector3(0, (ROOF_RISE - ROOF_OVERHANG * tan(slope)) / 2, s * half_d / 2.0)
		var slab := _solid(roof, Vector3(w, ROOF_THICK, slab_len), c, ROOF_COLOR.darkened(0.35))
		slab.rotation.x = s * slope
		# tejas: hileras de medio cilindro (estilo caricatura), alternando dos tonos
		var rows := int(slab_len / TILE_STEP)
		for i in rows:
			var t := (i + 0.5) / rows
			var p := c + Vector3(0, ROOF_THICK / 2, (t - 0.5) * slab_len).rotated(Vector3.RIGHT, s * slope)
			var tile := _cylinder_x(roof, TILE_R, w - 0.04, p, ROOF_COLOR if i % 2 == 0 else ROOF_COLOR.lightened(0.12))
			tile.rotation.x = s * slope
		# alero: tabla crema a lo largo del borde bajo del faldón
		var eave := c + Vector3(0, -0.02, slab_len / 2).rotated(Vector3.RIGHT, s * slope)
		var fascia := _solid(roof, Vector3(w + 0.08, 0.26, 0.1), eave, TRIM_COLOR, false)
		fascia.rotation.x = s * slope
		# tablas de remate en los extremos: tapan el corte de las tejas
		for e in [-1.0, 1.0]:
			var board := _solid(roof, Vector3(0.14, 0.34, slab_len + 0.1), c + Vector3(e * (w / 2 + 0.05), 0.06, 0), TRIM_COLOR, false)
			board.rotation.x = s * slope
	# cumbrera redonda
	_cylinder_x(roof, 0.2, w + 0.3, Vector3(0, ROOF_RISE + 0.08, 0), ROOF_COLOR.darkened(0.2))
	for k in 2:
		if not gables[k]:
			continue
		var x := (-1.0 if k == 0 else 1.0) * length / 2
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector3(x, 0, -depth / 2), Vector3(x, ROOF_RISE, 0), Vector3(x, 0, depth / 2)]:
			st.add_vertex(v)
		st.generate_normals()
		var gable := MeshInstance3D.new()
		gable.mesh = st.commit()
		var mat := _flat(HOUSE_WALL)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		gable.material_override = mat
		roof.add_child(gable)


## Cilindro tumbado a lo largo de X (tejas y cumbrera).
func _cylinder_x(parent: Node3D, radius: float, length: float, pos: Vector3, color: Color) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation.z = PI / 2
	mi.material_override = _flat(color)
	holder.add_child(mi)
	return holder


func _solid(parent: Node3D, size: Vector3, pos: Vector3, color: Color, collide := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _flat(color)
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi


## Alrededores de la casa: un prado grande (el suelo ya no acaba en el vacío),
## un anillo de árboles y colinas suaves a lo lejos. Solo decoran.
## Versión ligera del árbol (2 400 caras en vez de 40 000) para los de lejos.
const SURROUND_TREE := preload("res://assets/models/props/tree_low.glb")
const MEADOW := Color(0.5, 0.78, 0.32)


func _build_surroundings() -> void:
	var world := Node3D.new()
	world.name = "Surroundings"
	add_child(world)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	ground.mesh = plane
	ground.position.y = -0.03  # justo bajo los suelos de las salas
	ground.material_override = _flat(MEADOW)
	world.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# árboles en anillo alrededor de la casa (la casa ocupa unos 30 x 22 m)
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(28.0, 40.0)
		var tree: Node3D = SURROUND_TREE.instantiate()
		tree.position = Vector3(cos(a) * r, 0, sin(a) * r - 3.0)
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * rng.randf_range(1.0, 1.6)
		world.add_child(tree)
	# colinas: medias esferas aplastadas, de verdes distintos
	for i in 9:
		var a := TAU * i / 9.0 + 0.3
		var hill := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		hill.mesh = sphere
		var rad := rng.randf_range(22.0, 34.0)
		hill.scale = Vector3(rad, rng.randf_range(6.0, 11.0), rad * 0.8)
		hill.position = Vector3(cos(a) * 85, -1.0, sin(a) * 85)
		hill.material_override = _flat(MEADOW.darkened(rng.randf_range(0.0, 0.25)))
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(hill)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	return mat


func _process(_delta: float) -> void:
	for i in rooms.size():
		if i != current and rooms[i].contains(player.global_position):
			_enter_room(i)
			break
	_update_action_hint()


func _enter_room(index: int) -> void:
	if current >= 0:
		rooms[current].on_exit()
	current = index
	rooms[current].on_enter()
	title_label.text = rooms[current].room_name


## Calcula el texto de ayuda (en action_label, que no se ve) y lo muestra con
## las pastillas de HintBar, por encima de la barra de objetos si está abierta.
func _update_action_hint() -> void:
	_compute_action_hint()
	action_label.visible = false
	if hint_bar:
		hint_bar.show_text(action_label.text, 130.0 if item_bar and item_bar.visible else 0.0)


func _compute_action_hint() -> void:
	if item_bar:
		var with_items: bool = player.station != null and player.station.has_method("station_items")
		item_bar.set_items(player.station.station_items() if with_items else [])
		var up := 130.0 if item_bar.visible else 0.0  # el texto, encima de la barra
		action_label.offset_top = -110 - up
		action_label.offset_bottom = -70 - up
	if player.station != null:
		if player.station.has_method("station_hint"):
			action_label.text = player.station.station_hint()
		else:
			action_label.text = "Clic: acariciar · F: abrir el grifo · E: salir"
		controls_label.visible = false
		return
	var door := _door_near()
	if door:
		action_label.text = "E: " + ("Cerrar puerta" if door.door_is_open() else "Abrir puerta")
		return
	var action := rooms[current].action_name_for(player) if current >= 0 else ""
	action_label.text = "E: " + action if action != "" else ""


## Habitación cuya puerta tiene el gato al lado (o null).
func _door_near() -> Room:
	for room in rooms:
		if room.near_door(player):
			return room
	return null


func _on_interact() -> void:
	var door := _door_near()
	if door:
		door.toggle_door()
		return
	if current < 0:
		return
	var room := rooms[current]
	if room.interact(player):
		return
	if room.has_method("toggle_lights"):
		room.toggle_lights()
	else:
		player.pet.happy()
		match room.room_name:
			"Cocina": stats.care("hunger", 25.0)
			"Patio": stats.care("happiness", 15.0)
	_update_action_hint()
	# TODO: conectar con las estadísticas de la mascota (hambre, higiene, energía, diversión).
