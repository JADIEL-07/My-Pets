class_name Hud
extends CanvasLayer
## Interfaz principal estilo juego de mascotas: retrato y nivel, nombre, barras
## de necesidades, monedas, regalos, menú lateral, joystick y botones de acción.
## Todo se construye por código. Los botones funcionan con el ratón visible
## (Esc lo suelta) o en pantalla táctil.

signal action_pressed  # botón de la huella (= tecla E)
signal feed_pressed  # comedero
signal camera_pressed  # gato (= tecla V)
signal menu_pressed(item: String)  # botones del menú lateral

const PORTRAIT := preload("res://assets/ui/cat_portrait.png")
const FONT_OUTLINE := Color(0.1, 0.12, 0.25)
const PANEL := Color(0.16, 0.2, 0.36, 0.88)
const STATS := [
	# clave, título, icono, color de la barra
	["health", "Salud", "❤", Color(0.93, 0.25, 0.35)],
	["hunger", "Hambre", "🍴", Color(0.98, 0.62, 0.15)],
	["hygiene", "Higiene", "💧", Color(0.2, 0.68, 0.98)],
	["sleep", "Sueño", "🌙", Color(0.55, 0.38, 0.92)],
	["happiness", "Felicidad", "😊", Color(0.45, 0.8, 0.25)],
]
const MENU := [["🏠", "Inicio"], ["🎒", "Inventario"], ["🛒", "Tienda"], ["🐾", "Mascotas"], ["⚙", "Ajustes"]]

var stats: PetStats
var _bars := {}
var _coins: Label
var _level: Label
var _joy_knob: Control
var _joy_vec := Vector2.ZERO
var _joy_touch := -2


func setup(pet_stats: PetStats) -> void:
	stats = pet_stats
	stats.changed.connect(_refresh)
	_build()
	_refresh()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_portrait(root)
	_build_stats(root)
	_build_coins(root)
	_build_menu(root)
	_build_joystick(root)
	_build_actions(root)


# --- piezas -------------------------------------------------------------------
func _build_portrait(root: Control) -> void:
	var ring := _circle(Vector2(96, 96), Color(1, 1, 1), Color(0.35, 0.55, 0.95), 5)
	ring.position = Vector2(16, 10)
	root.add_child(ring)
	var pic := TextureRect.new()
	pic.texture = PORTRAIT
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.size = Vector2(84, 84)
	pic.position = Vector2(6, 6)
	pic.clip_contents = true
	var mask := _circle(Vector2(84, 84), Color.WHITE)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.position = Vector2(6, 6)
	pic.position = Vector2.ZERO
	mask.add_child(pic)
	ring.add_child(mask)
	var star := _label("★", 46, Color(0.35, 0.65, 1.0))
	star.position = Vector2(4, 62)
	ring.add_child(star)
	_level = _label("1", 20, Color.WHITE)
	_level.position = Vector2(19, 77)
	ring.add_child(_level)
	var name_pill := _pill(Vector2(140, 40))
	name_pill.position = Vector2(122, 30)
	root.add_child(name_pill)
	var name := _label("🐾 My Pets", 20, Color.WHITE)
	name.position = Vector2(14, 6)
	name_pill.add_child(name)


func _build_stats(root: Control) -> void:
	var x := 280.0
	for s in STATS:
		var box := Control.new()
		box.position = Vector2(x, 14)
		root.add_child(box)
		var title := _label(s[1], 17, Color.WHITE)
		title.position = Vector2(46, -2)
		box.add_child(title)
		var bg := _pill(Vector2(110, 28))
		bg.position = Vector2(30, 22)
		box.add_child(bg)
		var fill := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = s[3]
		sb.set_corner_radius_all(12)
		fill.add_theme_stylebox_override("panel", sb)
		fill.position = Vector2(4, 4)
		fill.size = Vector2(102, 20)
		bg.add_child(fill)
		var pct := _label("100%", 16, Color.WHITE)
		pct.position = Vector2(34, 1)
		bg.add_child(pct)
		var icon := _label(s[2], 34, s[3])
		icon.position = Vector2(-2, 10)
		box.add_child(icon)
		_bars[s[0]] = [fill, pct]
		x += 150.0


func _build_coins(root: Control) -> void:
	var pill := _pill(Vector2(170, 46))
	pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pill.position = Vector2(-190, 16)
	root.add_child(pill)
	var coin := _circle(Vector2(50, 50), Color(1.0, 0.78, 0.15), Color(0.9, 0.55, 0.1), 4)
	coin.position = Vector2(-16, -2)
	pill.add_child(coin)
	var paw := _label("🐾", 22, Color(0.85, 0.5, 0.05))
	paw.position = Vector2(9, 8)
	coin.add_child(paw)
	_coins = _label("1.250", 22, Color.WHITE)
	_coins.position = Vector2(42, 8)
	pill.add_child(_coins)
	var plus := _round_button("+", Vector2(38, 38), Color(0.35, 0.8, 0.3))
	plus.position = Vector2(128, 4)
	pill.add_child(plus)
	var gift := _icon_button("🎁", "Regalos", Color(0.95, 0.3, 0.35))
	gift.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gift.position = Vector2(-96, 80)
	root.add_child(gift)


func _build_menu(root: Control) -> void:
	var y := 128.0
	for i in MENU.size():
		var item = MENU[i]
		var b := _icon_button(item[0], item[1], Color(1.0, 0.78, 0.2) if i == 0 else Color(0.3, 0.38, 0.62))
		b.position = Vector2(20, y)
		b.pressed.connect(func(): menu_pressed.emit(item[1]))
		root.add_child(b)
		y += 84.0


func _build_joystick(root: Control) -> void:
	var base := _circle(Vector2(140, 140), Color(0.2, 0.25, 0.4, 0.55), Color(1, 1, 1, 0.5), 4)
	base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	base.position = Vector2(120, -170)
	base.mouse_filter = Control.MOUSE_FILTER_STOP
	base.gui_input.connect(_on_joystick_input.bind(base))
	root.add_child(base)
	for a in [["▲", Vector2(58, 4)], ["▼", Vector2(58, 108)], ["◀", Vector2(6, 56)], ["▶", Vector2(110, 56)]]:
		var arrow := _label(a[0], 18, Color(1, 1, 1, 0.8))
		arrow.position = a[1]
		base.add_child(arrow)
	_joy_knob = _circle(Vector2(56, 56), Color(0.85, 0.88, 1.0), Color(0.55, 0.6, 0.85), 3)
	_joy_knob.position = Vector2(42, 42)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(_joy_knob)


func _build_actions(root: Control) -> void:
	var paw := _round_button("🐾", Vector2(110, 110), Color(0.2, 0.55, 1.0))
	paw.add_theme_font_size_override("font_size", 48)
	paw.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	paw.position = Vector2(-140, -140)
	paw.pressed.connect(func(): action_pressed.emit())
	root.add_child(paw)
	var bowl := _round_button("🥣", Vector2(76, 76), Color(0.3, 0.38, 0.62))
	bowl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bowl.position = Vector2(-230, -130)
	bowl.pressed.connect(func(): feed_pressed.emit())
	root.add_child(bowl)
	var cat := _round_button("🐱", Vector2(76, 76), Color(0.3, 0.38, 0.62))
	cat.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cat.position = Vector2(-110, -240)
	cat.pressed.connect(func(): camera_pressed.emit())
	root.add_child(cat)


# --- joystick -----------------------------------------------------------------
func _on_joystick_input(event: InputEvent, base: Control) -> void:
	var pressed := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		pos = event.position
		_joy_touch = 0 if pressed else -2
	elif event is InputEventMouseMotion and _joy_touch == 0:
		pressed = true
		pos = event.position
	elif event is InputEventScreenTouch:
		pressed = event.pressed
		pos = event.position
		_joy_touch = event.index if pressed else -2
	elif event is InputEventScreenDrag and event.index == _joy_touch:
		pressed = true
		pos = event.position
	else:
		return
	var center := base.size / 2
	_joy_vec = ((pos - center) / 60.0).limit_length(1.0) if pressed else Vector2.ZERO
	_joy_knob.position = center + _joy_vec * 50.0 - _joy_knob.size / 2
	for pair in [["move_left", -_joy_vec.x], ["move_right", _joy_vec.x], ["move_forward", -_joy_vec.y], ["move_back", _joy_vec.y]]:
		if pair[1] > 0.15:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


# --- datos --------------------------------------------------------------------
func _refresh() -> void:
	if stats == null:
		return
	for key in _bars:
		var v: float = stats.health() if key == "health" else stats.get(key)
		var fill: Panel = _bars[key][0]
		fill.size.x = maxf(8.0, 102.0 * v / 100.0)
		(_bars[key][1] as Label).text = "%d%%" % roundi(v)
	_coins.text = _thousands(stats.coins)
	_level.text = str(stats.level)


func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


# --- ayudantes de estilo --------------------------------------------------------
func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", FONT_OUTLINE)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pill(size: Vector2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.set_corner_radius_all(int(size.y / 2))
	sb.border_color = Color(1, 1, 1, 0.25)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _circle(size: Vector2, fill: Color, border := Color.TRANSPARENT, border_w := 0) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(size.x / 2))
	sb.border_color = border
	sb.set_border_width_all(border_w)
	p.add_theme_stylebox_override("panel", sb)
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _round_button(text: String, size: Vector2, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.size = size
	b.add_theme_font_size_override("font_size", int(size.y * 0.45))
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.15) if state == "pressed" else color)
		sb.set_corner_radius_all(int(size.x / 2))
		sb.border_color = Color(1, 1, 1, 0.85)
		sb.set_border_width_all(4)
		sb.shadow_color = Color(0, 0, 0, 0.3)
		sb.shadow_size = 4
		b.add_theme_stylebox_override(state, sb)
	b.focus_mode = Control.FOCUS_NONE
	return b


## Botón cuadrado redondeado con icono grande y texto debajo (menú y regalos).
func _icon_button(icon: String, text: String, color: Color) -> Button:
	var b := _round_button("", Vector2(78, 74), color)
	for state in ["normal", "hover", "pressed", "focus"]:
		(b.get_theme_stylebox(state) as StyleBoxFlat).set_corner_radius_all(16)
	var i := _label(icon, 32, Color.WHITE)
	i.position = Vector2(19, 2)
	b.add_child(i)
	var t := _label(text, 14, Color.WHITE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size = Vector2(78, 20)
	t.position = Vector2(0, 50)
	b.add_child(t)
	return b
