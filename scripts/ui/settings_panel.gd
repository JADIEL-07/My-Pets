class_name SettingsPanel
extends Control
## Ventana de Ajustes (estilo de la referencia): pestañas a la izquierda
## (General, Sonido, Gráficos, Controles, Idioma, Acerca de), contenido a la
## derecha, Restablecer / Guardar cambios y la X para cerrar. Los ajustes se
## aplican al momento y se guardan en user://settings.cfg.

signal closed

const SAVE_PATH := "user://settings.cfg"
const PURPLE := Color(0.42, 0.3, 0.78)
const PURPLE_DARK := Color(0.3, 0.2, 0.6)
const CREAM := Color(0.98, 0.94, 0.88)
const TEXT_DARK := Color(0.2, 0.15, 0.35)
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const QUALITIES := ["Baja", "Media", "Alta"]
const MODES := ["Pantalla Completa", "Ventana"]
const FPS := [30, 60, 120, 0]  # 0 = sin límite
const DEFAULTS := {
	"master": 80.0, "music": 70.0, "sfx": 90.0, "resolution": 2, "quality": 2,
	"mode": 1, "fps": 1, "shadows": true, "effects": true, "vsync": false, "language": 0,
}
const TABS := [["⚙", "General"], ["🔊", "Sonido"], ["🖥", "Gráficos"], ["🎮", "Controles"], ["🌐", "Idioma"], ["ℹ", "Acerca de"]]

var values := DEFAULTS.duplicate()
var _content: VBoxContainer
var _tab_buttons: Array[Button] = []
var _tab := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _load():  # sin archivo guardado no se toca la ventana
		_apply()
	_build()
	visible = false


func open() -> void:
	visible = true
	_show_tab(_tab)


# --- construcción --------------------------------------------------------------
func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var frame := _panel(PURPLE, 28, Color(0.25, 0.16, 0.5), 6)
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -450
	frame.offset_right = 450
	frame.offset_top = -260
	frame.offset_bottom = 300
	add_child(frame)
	# título
	var banner := _panel(PURPLE_DARK, 24, Color(0.55, 0.42, 0.95), 4)
	banner.size = Vector2(340, 74)
	banner.position = Vector2(180, -46)
	frame.add_child(banner)
	var title := _label("⚙  Ajustes", 40, Color.WHITE)
	title.size = banner.size
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_child(title)
	# cerrar
	var close := _button("✖", Vector2(64, 64), Color(0.93, 0.25, 0.3), 32)
	close.position = Vector2(frame.size.x - 46, -30)
	close.pressed.connect(_close)
	frame.add_child(close)
	# pestañas
	var tabs := VBoxContainer.new()
	tabs.position = Vector2(22, 46)
	tabs.add_theme_constant_override("separation", 10)
	frame.add_child(tabs)
	for i in TABS.size():
		var b := _button("%s  %s" % TABS[i], Vector2(196, 64), PURPLE_DARK, 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_show_tab.bind(i))
		tabs.add_child(b)
		_tab_buttons.append(b)
	# contenido
	var page := _panel(CREAM, 22, Color(0.85, 0.78, 0.7), 3)
	page.position = Vector2(236, 40)
	page.size = Vector2(640, 500)
	frame.add_child(page)
	_content = VBoxContainer.new()
	_content.position = Vector2(24, 12)
	_content.size = Vector2(592, 380)
	_content.add_theme_constant_override("separation", 5)
	page.add_child(_content)
	var reset := _button("⟳  Restablecer", Vector2(230, 58), Color(0.2, 0.55, 1.0), 22)
	reset.position = Vector2(80, 432)
	reset.pressed.connect(_reset)
	page.add_child(reset)
	var save := _button("✔  Guardar Cambios", Vector2(260, 58), Color(0.35, 0.78, 0.25), 22)
	save.position = Vector2(330, 432)
	save.pressed.connect(func():
		_save()
		_close())
	page.add_child(save)


func _show_tab(i: int) -> void:
	_tab = i
	for k in _tab_buttons.size():
		_style_button(_tab_buttons[k], Color(1.0, 0.68, 0.15) if k == i else PURPLE_DARK)
	for c in _content.get_children():
		c.queue_free()
	match i:
		0:
			_sound_rows()
			_separator()
			_graphics_rows()
		1:
			_sound_rows()
		2:
			_graphics_rows()
		3:
			_controls_rows()
		4:
			_option_row("🌐", "Idioma", ["Español", "English"], "language")
		5:
			var about := _label("My Pets\nVersión 0.1 (en desarrollo)\n\nCuida a tu gatito: dale de comer,\nbáñalo, cepíllale los dientes y\nllévalo a dormir.\n\nHecho con Godot 4 y Blender.", 22, TEXT_DARK)
			_content.add_child(about)


func _sound_rows() -> void:
	_slider_row("🔊", "Volumen Principal", "master", Color(0.2, 0.6, 1.0))
	_slider_row("🎵", "Música", "music", Color(0.55, 0.35, 0.95))
	_slider_row("🎮", "Efectos de Sonido", "sfx", Color(0.4, 0.8, 0.25))


func _graphics_rows() -> void:
	var res: Array = RESOLUTIONS.map(func(r): return "%d × %d" % [r.x, r.y] + (" (Recomendada)" if r == Vector2i(1920, 1080) else ""))
	_option_row("🖥", "Resolución", res, "resolution")
	_option_row("⭐", "Calidad Gráfica", QUALITIES, "quality")
	_option_row("⛶", "Modo de Pantalla", MODES, "mode")
	_option_row("⏱", "FPS Máximos", FPS.map(func(f): return "%d FPS" % f if f > 0 else "Sin límite"), "fps")
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 14)
	_content.add_child(toggles)
	for t in [["Sombras", "shadows"], ["Efectos Visuales", "effects"], ["VSync", "vsync"]]:
		toggles.add_child(_toggle(t[0], t[1]))


func _controls_rows() -> void:
	for row in [["WASD", "Moverse"], ["Shift", "Correr"], ["Espacio", "Saltar"], ["Ratón", "Mirar alrededor"],
			["V / rueda", "Primera o tercera persona"], ["E", "Acción / puertas"], ["Clic", "Acariciar"],
			["F", "Grifo o regadera"], ["C", "Cepillo de dientes"], ["Esc", "Soltar el ratón"]]:
		var h := HBoxContainer.new()
		var k := _label(row[0], 20, PURPLE_DARK)
		k.custom_minimum_size.x = 150
		h.add_child(k)
		h.add_child(_label(row[1], 20, TEXT_DARK))
		_content.add_child(h)


func _slider_row(icon: String, text: String, key: String, color: Color) -> void:
	var h := _row(icon, text)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.value = values[key]
	s.custom_minimum_size = Vector2(250, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.3, 0.27, 0.45)
	track.set_corner_radius_all(10)
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = color
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", filled)
	s.add_theme_stylebox_override("grabber_area_highlight", filled)
	h.add_child(s)
	var pct := _pill_label("%d%%" % values[key])
	h.add_child(pct)
	s.value_changed.connect(func(v: float):
		values[key] = v
		(pct.get_child(0) as Label).text = "%d%%" % v
		_apply())


func _option_row(icon: String, text: String, items: Array, key: String) -> void:
	var h := _row(icon, text)
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.selected = values[key]
	o.custom_minimum_size = Vector2(320, 36)
	o.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PURPLE
	sb.set_corner_radius_all(14)
	for st in ["normal", "hover", "pressed", "focus"]:
		o.add_theme_stylebox_override(st, sb)
	o.add_theme_color_override("font_color", Color.WHITE)
	o.item_selected.connect(func(idx: int):
		values[key] = idx
		_apply())
	h.add_child(o)


func _toggle(text: String, key: String) -> Control:
	var box := _panel(Color(0.93, 0.88, 0.8), 14, Color(0.85, 0.78, 0.7), 2)
	box.custom_minimum_size = Vector2(186, 46)
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = values[key]
	c.add_theme_font_size_override("font_size", 17)
	c.add_theme_color_override("font_color", TEXT_DARK)
	c.add_theme_color_override("font_pressed_color", TEXT_DARK)
	c.add_theme_color_override("font_hover_color", TEXT_DARK)
	c.position = Vector2(6, 4)
	c.size = Vector2(176, 38)
	c.toggled.connect(func(on: bool):
		values[key] = on
		_apply())
	box.add_child(c)
	return box


func _row(icon: String, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_content.add_child(h)
	var i := _label(icon, 30, PURPLE)
	i.custom_minimum_size.x = 44
	h.add_child(i)
	var t := _label(text, 20, TEXT_DARK)
	t.custom_minimum_size.x = 190
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	return h


func _separator() -> void:
	var line := ColorRect.new()
	line.color = Color(0.85, 0.76, 0.66)
	line.custom_minimum_size = Vector2(580, 3)
	_content.add_child(line)


# --- aplicar, guardar, cargar ----------------------------------------------------
func _apply() -> void:
	_set_bus("Master", values.master)
	_set_bus("Music", values.music)
	_set_bus("SFX", values.sfx)
	var win := get_window()
	if values.mode == 0:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if win and not Engine.is_editor_hint():
			win.size = RESOLUTIONS[values.resolution]
	Engine.max_fps = FPS[values.fps]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	var scene := get_tree().current_scene if get_tree() else null
	var root: Node = scene if scene else get_tree().root
	var sun := root.find_child("KeyLight", true, false) as DirectionalLight3D
	if sun:
		sun.shadow_enabled = values.shadows
	var world := root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world and world.environment:
		var env := world.environment
		var high: bool = values.quality == 2
		env.ssao_enabled = values.effects and values.quality >= 1
		env.ssil_enabled = values.effects and high
		env.glow_enabled = values.effects
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_8X][values.quality]


func _set_bus(bus: String, volume: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volume / 100.0, 0.0001)))


func _save() -> void:
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("ajustes", k, values[k])
	cfg.save(SAVE_PATH)


func _load() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	for k in DEFAULTS:
		values[k] = cfg.get_value("ajustes", k, DEFAULTS[k])
	return true


func _reset() -> void:
	values = DEFAULTS.duplicate()
	_apply()
	_show_tab(_tab)


func _close() -> void:
	visible = false
	closed.emit()


# --- estilo --------------------------------------------------------------------
func _panel(color: Color, radius: int, border := Color.TRANSPARENT, border_w := 0) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_w)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if color == Color.WHITE:
		l.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.3))
		l.add_theme_constant_override("outline_size", 6)
	return l


func _pill_label(text: String) -> Panel:
	var p := _panel(Color(0.9, 0.88, 0.95), 14)
	p.custom_minimum_size = Vector2(80, 38)
	var l := _label(text, 20, TEXT_DARK)
	l.size = Vector2(80, 38)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _button(text: String, size: Vector2, color: Color, font: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.3))
	b.add_theme_constant_override("outline_size", 5)
	_style_button(b, color)
	return b


func _style_button(b: Button, color: Color) -> void:
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.1) if st == "hover" else color
		sb.set_corner_radius_all(18)
		sb.border_color = Color(1, 1, 1, 0.6)
		sb.set_border_width_all(3)
		sb.content_margin_left = 16
		b.add_theme_stylebox_override(st, sb)
