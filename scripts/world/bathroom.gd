extends Room
## Baño: en la zona de entrada, el lavabo con espejo; al fondo a la derecha,
## un cuarto aparte (tabiques hasta el techo y su propia puerta) con el
## inodoro y la ducha.

const TOILET_PATH := "res://assets/models/props/toilet.glb"
const TILE := Color(0.96, 0.97, 1.0)
const GLASS := Color(0.75, 0.9, 1.0, 0.28)
const CHROME := Color(0.78, 0.8, 0.84)

## Cuarto del inodoro y la ducha (coordenadas de la sala): esquina del fondo derecha.
const WC_MIN_X := 0.4  # tabique lateral
const WC_FRONT_Z := 0.6  # tabique delantero
const WC_DOOR_X := 1.4  # centro de su puerta (en el tabique delantero)
const WC_DOOR_WIDTH := 1.1
const WC_DOOR_HEIGHT := 2.4


func _init() -> void:
	room_name = "Baño"
	floor_color = Color(0.9, 0.95, 1.0)
	wall_color = Color(0.7, 0.85, 0.95)


var sink: SinkStation


func action_name() -> String:
	return "Bañarse"


func action_name_for(player: CatPlayer) -> String:
	return "Mirarse en el espejo" if sink.can_use(player) else action_name()


func interact(player: CatPlayer) -> bool:
	if sink.can_use(player):
		sink.use(player)
		return true
	return false


func _build_props() -> void:
	# --- Zona de entrada: lavamanos con espejo (se usa con E)
	sink = SinkStation.new()
	sink.name = "Sink"
	sink.position = Vector3(-2.4, 0, back(0.0))
	add_child(sink)
	add_box("TowelRack", Vector3(0.8, 0.05, 0.05), Vector3(-1.0, 1.4, back(0.05)), CHROME)
	add_box("Towel", Vector3(0.5, 0.7, 0.04), Vector3(-1.0, 1.08, back(0.08)), Color(0.95, 0.55, 0.6))
	add_box("BathMat", Vector3(1.2, 0.02, 0.7), Vector3(-1.6, 0.01, 0.4), Color(0.55, 0.75, 0.95))
	_build_wc_room()


## Tabiques del cuarto del inodoro y la ducha, con su puerta y su luz.
func _build_wc_room() -> void:
	var h := room_height
	var right := room_width / 2 - WALL  # cara interior de la pared derecha
	var color := wall_color.lightened(0.15)
	# tabique lateral (a lo largo de Z), del fondo al tabique delantero
	var depth := WC_FRONT_Z - back(0.0)
	add_box("WcSideWall", Vector3(WALL, h, depth), Vector3(WC_MIN_X, h / 2, back(0.0) + depth / 2), color)
	# tabique delantero (a lo largo de X) con hueco de puerta
	var a := WC_MIN_X - WALL / 2
	var b := WC_DOOR_X - WC_DOOR_WIDTH / 2
	var e := WC_DOOR_X + WC_DOOR_WIDTH / 2
	add_box("WcFrontA", Vector3(b - a, h, WALL), Vector3((a + b) / 2, h / 2, WC_FRONT_Z), color)
	add_box("WcFrontB", Vector3(right - e, h, WALL), Vector3((e + right) / 2, h / 2, WC_FRONT_Z), color)
	add_box("WcFrontTop", Vector3(WC_DOOR_WIDTH, h - WC_DOOR_HEIGHT, WALL),
			Vector3(WC_DOOR_X, WC_DOOR_HEIGHT + (h - WC_DOOR_HEIGHT) / 2, WC_FRONT_Z), color)
	# suelo de baldosas y luz propia
	add_box("WcFloor", Vector3(right - WC_MIN_X, 0.02, depth), Vector3((WC_MIN_X + right) / 2, 0.01, back(0.0) + depth / 2), TILE)
	var light := OmniLight3D.new()
	light.name = "WcLight"
	light.position = Vector3((WC_MIN_X + right) / 2, h - 0.6, back(0.0) + depth / 2)
	light.omni_range = 4.5
	light.light_energy = 1.1
	add_child(light)
	_build_shower(right)
	_add_toilet()


## Ducha de esquina (blender/props/shower.blend): cuarto de círculo de 0,95 m
## de radio con plato, mampara curva, puerta corredera abierta, alcachofa,
## mando y estantes con champú, gel y jabón. Su origen es la esquina.
const SHOWER_PATH := "res://assets/models/props/shower.glb"
const SHOWER_RADIUS := 0.95
const SHOWER_TRAY := 0.12
const SHOWER_DOOR := Vector2(0.36, 0.7)  # tramo del arco sin cristal fijo (la entrada)


func _build_shower(right: float) -> void:
	var corner := Vector3(right, 0, back(0.0))
	var shower: Node3D = load(SHOWER_PATH).instantiate()
	shower.name = "Shower"
	shower.position = corner
	add_child(shower)
	for node in shower.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# colisión: el plato (se sube a él) y la mampara curva, menos la puerta
	var body := StaticBody3D.new()
	body.name = "ShowerBody"
	body.position = corner
	add_child(body)
	var steps := 12
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var mid := (t0 + t1) / 2
		var a := deg_to_rad(180 + 90 * mid)
		# del arco de Blender (x, y) a Godot (x, -y): el interior queda hacia -X y +Z
		var dir := Vector3(cos(a), 0, -sin(a))
		var chord := SHOWER_RADIUS * deg_to_rad(90.0 / steps) * 1.05
		var tray := BoxShape3D.new()
		tray.size = Vector3(SHOWER_RADIUS, SHOWER_TRAY, chord)
		_add_shape(body, tray, dir * SHOWER_RADIUS / 2 + Vector3(0, SHOWER_TRAY / 2, 0), -atan2(dir.z, dir.x))
		if mid > SHOWER_DOOR.x and mid < SHOWER_DOOR.y:
			continue
		var glass := BoxShape3D.new()
		glass.size = Vector3(0.04, 1.9, chord)
		_add_shape(body, glass, dir * SHOWER_RADIUS + Vector3(0, 1.0, 0), -atan2(dir.z, dir.x))


func _add_shape(body: StaticBody3D, shape: Shape3D, pos: Vector3, yaw: float) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	col.rotation.y = yaw
	body.add_child(col)


## Inodoro contra el tabique lateral, mirando hacia la ducha (+X).
func _add_toilet() -> void:
	# modelo de 0,50 x 0,63 x 0,78 m: el tanque toca el tabique
	var pos := Vector3(WC_MIN_X + WALL / 2 + 0.34, 0.0, back(0.45))
	if ResourceLoader.exists(TOILET_PATH):
		var toilet: Node3D = load(TOILET_PATH).instantiate()
		toilet.name = "Toilet"
		toilet.position = pos
		toilet.rotation.y = PI / 2  # el modelo mira hacia +Z
		add_child(toilet)
		add_model_collision(toilet)
	else:  # mientras no esté el modelo
		add_cylinder("Toilet", 0.3, 0.45, pos + Vector3(0.1, 0.225, 0), Color(1, 1, 1))
		add_box("ToiletTank", Vector3(0.25, 0.7, 0.6), pos + Vector3(-0.22, 0.55, 0), Color(1, 1, 1))
