extends CanvasLayer

## Fresh watercolor-styled bottom Dialogue Box with portrait, name badge, and typewriter effect.

var is_active: bool = false

var _panel: PanelContainer
var _portrait_rect: TextureRect
var _name_lbl: Label
var _text_lbl: RichTextLabel
var _next_lbl: Label

var _lines: Array = []
var _line_idx: int = 0
var _typing: bool = false
var _char_acc: float = 0.0
var _last_blip_char: int = -1
var _voice_pitch: float = 1.0
const CHARS_PER_SEC := 34.0


func _ready() -> void:
	layer = 60
	_build_ui()
	_panel.visible = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -390
	_panel.offset_right = 390
	_panel.offset_top = -172
	_panel.offset_bottom = -20

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.96, 0.92, 0.84, 0.93)
	st.border_color = Color(0.38, 0.27, 0.19, 0.96)
	st.set_border_width_all(3)
	st.set_corner_radius_all(14)
	st.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", st)
	add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	_panel.add_child(hbox)

	# Portrait frame
	var p_frame := PanelContainer.new()
	p_frame.custom_minimum_size = Vector2(114, 118)
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.88, 0.84, 0.75, 0.85)
	pst.border_color = Color(0.54, 0.40, 0.28, 0.85)
	pst.set_border_width_all(2)
	pst.set_corner_radius_all(10)
	pst.set_content_margin_all(6)
	p_frame.add_theme_stylebox_override("panel", pst)
	hbox.add_child(p_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_frame.add_child(_portrait_rect)

	# Right column: Name + Typewriter Text + Next Hint
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	hbox.add_child(vbox)

	_name_lbl = Label.new()
	_name_lbl.add_theme_font_size_override("font_size", 18)
	_name_lbl.add_theme_color_override("font_color", Color(0.28, 0.18, 0.12))
	vbox.add_child(_name_lbl)

	_text_lbl = RichTextLabel.new()
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_lbl.fit_content = false
	_text_lbl.scroll_active = false
	_text_lbl.add_theme_font_size_override("normal_font_size", 17)
	_text_lbl.add_theme_color_override("default_color", Color(0.22, 0.16, 0.12))
	vbox.add_child(_text_lbl)

	_next_lbl = Label.new()
	_next_lbl.text = "▼ [E / Space]"
	_next_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_lbl.add_theme_font_size_override("font_size", 13)
	_next_lbl.add_theme_color_override("font_color", Color(0.48, 0.34, 0.22, 0.9))
	vbox.add_child(_next_lbl)


func start_dialogue(npc_name: String, portrait: Texture2D, lines: Array, voice_pitch: float = 1.0) -> void:
	if is_active or lines.is_empty():
		return
	is_active = true
	_lines = lines
	_line_idx = 0
	_voice_pitch = voice_pitch
	_name_lbl.text = npc_name
	_portrait_rect.texture = portrait
	_panel.visible = true
	_show_current_line()


func _show_current_line() -> void:
	var txt: String = str(_lines[_line_idx])
	_text_lbl.text = txt
	_text_lbl.visible_characters = 0
	_char_acc = 0.0
	_last_blip_char = -1
	_typing = true
	_next_lbl.visible = false


func _process(delta: float) -> void:
	if not is_active or not _typing:
		return
	_char_acc += delta * CHARS_PER_SEC
	var total := _text_lbl.get_total_character_count()
	var vis := int(_char_acc)
	if vis >= total:
		_text_lbl.visible_characters = -1
		_typing = false
		_next_lbl.visible = true
	else:
		_text_lbl.visible_characters = vis
		if vis >= _last_blip_char + 3:
			_last_blip_char = vis
			var am := get_node_or_null("/root/AudioManager")
			if am != null:
				am.play_dialogue_blip(_voice_pitch)


func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if _typing:
			_text_lbl.visible_characters = -1
			_typing = false
			_next_lbl.visible = true
		else:
			var am := get_node_or_null("/root/AudioManager")
			if am != null:
				am.play_dialogue_blip(_voice_pitch * 1.15)
			_line_idx += 1
			if _line_idx < _lines.size():
				_show_current_line()
			else:
				close_dialogue()


func close_dialogue() -> void:
	is_active = false
	_panel.visible = false
	_lines.clear()
