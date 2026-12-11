class_name HintBar
extends HBoxContainer
## Ayudas de acción con el estilo de la interfaz: cada acción es una pastilla
## redondeada con la tecla en un botoncito blanco ("E") y el texto al lado.
## Recibe textos como "E: Jugar" o "Clic: acariciar · E: salir" (separados por
## " · "); un trozo sin "tecla:" se muestra solo como texto.

const PILL := Color(0.24, 0.2, 0.48, 0.9)
const KEY_BG := Color(1, 1, 1)
const KEY_TEXT := Color(0.3, 0.22, 0.62)

var _text := ""


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 12)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -100
	offset_bottom = -52


## 'lift' sube las ayudas (p. ej. para dejar sitio a la barra de objetos).
func show_text(text: String, lift := 0.0) -> void:
	offset_top = -100 - lift
	offset_bottom = -52 - lift
	if text == _text:
		return
	_text = text
	for c in get_children():
		c.queue_free()
	if text == "":
		return
	var i := 0
	for part in text.split(" · "):
		var pill := _pill(part.strip_edges())
		add_child(pill)
		pill.modulate.a = 0.0
		pill.scale = Vector2(0.85, 0.85)
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(pill, "modulate:a", 1.0, 0.18).set_delay(i * 0.04)
		t.tween_property(pill, "scale", Vector2.ONE, 0.25).set_delay(i * 0.04)
		i += 1


func _pill(part: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = PILL
	sb.set_corner_radius_all(22)
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 6
	sb.content_margin_left = 8
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var key := ""
	var label := part
	var colon := part.find(":")
	if colon > 0 and colon <= 8:
		key = part.substr(0, colon).strip_edges()
		label = part.substr(colon + 1).strip_edges()
	if key != "":
		var badge := PanelContainer.new()
		var kb := StyleBoxFlat.new()
		kb.bg_color = KEY_BG
		kb.set_corner_radius_all(10)
		kb.border_color = Color(0.75, 0.72, 0.9)
		kb.set_border_width_all(2)
		kb.border_width_bottom = 5  # efecto de tecla
		kb.content_margin_left = 10
		kb.content_margin_right = 10
		kb.content_margin_top = 1
		kb.content_margin_bottom = 1
		badge.add_theme_stylebox_override("panel", kb)
		var k := Label.new()
		k.text = key
		k.add_theme_font_size_override("font_size", 20)
		k.add_theme_color_override("font_color", KEY_TEXT)
		badge.add_child(k)
		row.add_child(badge)
	var l := Label.new()
	l.text = label.substr(0, 1).to_upper() + label.substr(1)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.3))
	l.add_theme_constant_override("outline_size", 4)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return panel
