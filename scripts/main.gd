extends Node3D
## Escena principal: muestra una sala a la vez y permite cambiar
## con la barra inferior, las flechas o deslizando el dedo (estilo Talking Tom).

const ROOM_SCENES := [
	preload("res://scenes/world/rooms/kitchen.tscn"),
	preload("res://scenes/world/rooms/bathroom.tscn"),
	preload("res://scenes/world/rooms/bedroom.tscn"),
	preload("res://scenes/world/rooms/playroom.tscn"),
]
const SWIPE_MIN := 120.0
const TAP_MAX := 20.0  # píxeles: menos que esto es un toque, no un arrastre

var rooms: Array[Room] = []
var current := 0
var swipe_start := Vector2.ZERO
var dragging_pet := false
var touched_pet := false
var moving_pet := false
const CARRY_GRIP_HEIGHT := 0.9  # altura del plano donde "agarra" el dedo

@onready var title_label: Label = $UI/Title
@onready var action_button: Button = $UI/ActionButton
@onready var tab_bar: HBoxContainer = $UI/TabBar
@onready var pet: Pet = $Pet


func _ready() -> void:
	for scene in ROOM_SCENES:
		var room: Room = scene.instantiate()
		$Rooms.add_child(room)
		room.visible = false
		rooms.append(room)

		var tab := Button.new()
		tab.text = room.room_name
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 110
		tab.pressed.connect(go_to_room.bind(rooms.size() - 1))
		tab_bar.add_child(tab)

	$UI/PrevButton.pressed.connect(func(): go_to_room(wrapi(current - 1, 0, rooms.size())))
	$UI/NextButton.pressed.connect(func(): go_to_room(wrapi(current + 1, 0, rooms.size())))
	action_button.pressed.connect(_on_action_pressed)
	pet.bed_changed.connect(func(in_bed: bool): rooms[current].pet_in_bed(in_bed))
	go_to_room(0)


func go_to_room(index: int) -> void:
	rooms[current].on_exit()
	# Al cambiar de sala la mascota despierta y vuelve a su lugar
	pet.reset_to_home()
	moving_pet = false
	rooms[current].visible = false
	current = index
	rooms[current].visible = true
	rooms[current].on_enter()
	title_label.text = rooms[current].room_name
	pet.set_spin_enabled(rooms[current].allows_spin)

	for i in tab_bar.get_child_count():
		(tab_bar.get_child(i) as Button).disabled = i == current

	# Botón de acción contextual de cada sala.
	match rooms[current].room_name:
		"Cocina": action_button.text = "Alimentar"
		"Baño": action_button.text = "Bañar"
		"Dormitorio": action_button.text = "Luz"
		"Juegos": action_button.text = "Jugar"


func _on_action_pressed() -> void:
	var room := rooms[current]
	if room.has_method("toggle_lights"):
		room.toggle_lights()
		pet.set_sleeping(not room.get("lights_on"))
	else:
		pet.happy()
	# TODO: conectar con las estadísticas de la mascota (hambre, higiene, energía, diversión).


func _unhandled_input(event: InputEvent) -> void:
	# Arrastrar sobre la mascota la gira 360° (si la sala lo permite);
	# tocarla la hace reaccionar. Deslizar en otro lado cambia de sala.
	if event is InputEventScreenTouch:
		if event.pressed:
			swipe_start = event.position
			touched_pet = pet.is_hit($Camera3D, event.position)
			dragging_pet = touched_pet and pet.spin_enabled
			moving_pet = false
			if dragging_pet:
				pet.begin_drag()
			return
		if moving_pet:  # soltar la mascota que llevabas
			moving_pet = false
			touched_pet = false
			pet.drop(rooms[current])
			return
		if dragging_pet:
			dragging_pet = false
			pet.end_drag()
		var was_tap: bool = event.position.distance_to(swipe_start) < TAP_MAX
		var spun := touched_pet and pet.spin_enabled
		touched_pet = false
		if was_tap and pet.is_hit($Camera3D, event.position):
			pet.poke()
		elif not spun:
			var dx: float = event.position.x - swipe_start.x
			if absf(dx) > SWIPE_MIN:
				var step := -1 if dx > 0 else 1
				go_to_room(wrapi(current + step, 0, rooms.size()))
	elif event is InputEventScreenDrag:
		if dragging_pet:
			pet.drag(event.relative.x, get_process_delta_time())
		elif touched_pet and rooms[current].allows_move:
			if not moving_pet and event.position.distance_to(swipe_start) > TAP_MAX:
				moving_pet = true
				pet.pick_up()
			if moving_pet:
				pet.carry_to(_floor_point(event.position))


## Punto bajo el dedo, sobre un plano horizontal a la altura donde se agarra.
func _floor_point(screen_pos: Vector2) -> Vector3:
	var cam: Camera3D = $Camera3D
	var plane := Plane(Vector3.UP, CARRY_GRIP_HEIGHT)
	var hit = plane.intersects_ray(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	if hit == null:  # dedo por encima del horizonte: se queda donde está, sin subir
		hit = Vector3(pet.position.x, 0.0, pet.position.z)
	var lim: Vector3 = rooms[current].move_limit
	var p := Vector3(clampf(hit.x, -lim.x, lim.x), 0.0, clampf(hit.z, lim.y, lim.z))
	return rooms[current].resolve_carry(p)  # esquiva muebles; 'y' = altura extra
