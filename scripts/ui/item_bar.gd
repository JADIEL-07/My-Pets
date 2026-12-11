class_name ItemBar
extends Control
## Barra de objetos (estilo de la referencia): píldora translúcida abajo en el
## centro, flechas a los lados para pasar páginas, casillas redondeadas y la
## elegida en amarillo con un triángulo encima. Cada objeto es
## {"icon": String o Texture2D, "name": String, "use": Callable}; al pulsarlo
## se elige y se usa. Los iconos de texto son provisionales hasta tener los
## dibujos de cada objeto.

const SLOT := Vector2(96, 86)
const VISIBLE_SLOTS := 5
const BAR_COLOR := Color(0.45, 0.5, 0.75, 0.55)
const SLOT_COLOR := Color(0.32, 0.36, 0.62, 0.85)
const SELECTED := Color(1.0, 0.8, 0.2)

var items: Array = []
var selected := 0
var _first := 0
var _slots: Array[Button] = []
var _marker: Label
var _name: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := SLOT.x * VISIBLE_SLOTS + 12 * (VISIBLE_SLOTS - 1) + 150
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -w / 2
	offset_right = w / 2
	offset_top = -150
	offset_bottom = -40
	var bar := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = BAR_COLOR
	sb.set_corner_radius_all(48)
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.set_border_width_all(3)
	bar.add_theme_stylebox_override("panel", sb)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var left := _arrow("◀")
	left.position = Vector2(12, 27)
	left.pressed.connect(func(): _scroll(-1))
	add_child(left)
	var right := _arrow("▶")
	right.position = Vector2(w - 68, 27)
	right.pressed.connect(func(): _scroll(1))
	add_child(right)
	for i in VISIBLE_SLOTS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = SLOT
		b.size = SLOT
		b.position = Vector2(75 + i * (SLOT.x + 12), 12)
		b.add_theme_font_size_override("font_size", 44)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(_on_slot.bind(i))
		var num := Label.new()  # número de la casilla, en la esquina
		num.add_theme_font_size_override("font_size", 18)
		num.add_theme_color_override("font_color", Color.WHITE)
		num.add_theme_color_override("font_outline_color", Color(0.15, 0.12, 0.35))
		num.add_theme_constant_override("outline_size", 6)
		num.position = Vector2(8, 2)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(num)
		add_child(b)
		_slots.append(b)
	_marker = Label.new()
	_marker.text = "▼"
	_marker.add_theme_font_size_override("font_size", 28)
	_marker.add_theme_color_override("font_color", SELECTED)
	_marker.add_theme_color_override("font_outline_color", Color(0.5, 0.3, 0.0))
	_marker.add_theme_constant_override("outline_size", 6)
	add_child(_marker)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.25))
	_name.add_theme_constant_override("outline_size", 6)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.size = Vector2(w, 30)
	_name.position = Vector2(0, -64)
	add_child(_name)
	visible = false


## Pone los objetos de la acción actual (o vacío para ocultar la barra).
func set_items(new_items: Array) -> void:
	if new_items.map(func(it): return it["name"]) == items.map(func(it): return it["name"]):
		return  # mismos objetos: no reiniciar la selección
	items = new_items
	selected = 0
	_first = 0
	visible = not items.is_empty()
	_refresh()


## Usa el objeto 'index' (también lo pueden llamar las teclas numéricas).
func use(index: int) -> void:
	if index < 0 or index >= items.size():
		return
	selected = index
	_first = clampi(selected - VISIBLE_SLOTS + 1, 0, maxi(0, items.size() - VISIBLE_SLOTS)) if selected >= _first + VISIBLE_SLOTS else mini(_first, selected)
	_refresh()
	(items[index]["use"] as Callable).call()
	var b := _slots[selected - _first]
	var t := create_tween()
	t.tween_property(b, "scale", Vector2(1.12, 1.12), 0.08)
	t.tween_property(b, "scale", Vector2.ONE, 0.12)


## Teclas 1-9: eligen y usan el objeto con ese número.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.physical_keycode
	if k >= KEY_1 and k <= KEY_9:
		use(k - KEY_1)
		get_viewport().set_input_as_handled()


func _on_slot(i: int) -> void:
	use(_first + i)


func _scroll(dir: int) -> void:
	_first = clampi(_first + dir, 0, maxi(0, items.size() - VISIBLE_SLOTS))
	_refresh()


func _refresh() -> void:
	for i in VISIBLE_SLOTS:
		var b := _slots[i]
		var idx := _first + i
		b.visible = idx < items.size()
		if not b.visible:
			continue
		var it: Dictionary = items[idx]
		b.pivot_offset = SLOT / 2
		if it["icon"] is Texture2D:
			b.icon = it["icon"]
			b.text = ""
		else:
			b.icon = null
			b.text = it["icon"]
		(b.get_child(0) as Label).text = str(idx + 1)  # número para elegirlo con el teclado
		var on := idx == selected
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = SELECTED.lightened(0.15) if on else (SLOT_COLOR.lightened(0.1) if st == "hover" else SLOT_COLOR)
			sb.set_corner_radius_all(22)
			sb.border_color = Color(1, 0.95, 0.6) if on else Color(1, 1, 1, 0.35)
			sb.set_border_width_all(4 if on else 2)
			if on:
				sb.shadow_color = Color(1, 0.85, 0.3, 0.7)
				sb.shadow_size = 10
			b.add_theme_stylebox_override(st, sb)
	var vis := selected - _first
	_marker.visible = vis >= 0 and vis < VISIBLE_SLOTS and not items.is_empty()
	if _marker.visible:
		_marker.position = _slots[vis].position + Vector2(SLOT.x / 2 - 14, -38)
	_name.text = items[selected]["name"] if not items.is_empty() else ""


func _arrow(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(56, 56)
	b.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.25, 0.6, 1.0).lightened(0.1 if st == "hover" else 0.0)
		sb.set_corner_radius_all(18)
		sb.border_color = Color(1, 1, 1, 0.85)
		sb.set_border_width_all(3)
		b.add_theme_stylebox_override(st, sb)
	return b
