extends CanvasLayer
class_name UnderwaterHUD

## Clean diegetic underwater HUD using sliced wood-framed O2 bubble bar & brass-framed stamina/grip bars.

const STM := preload("res://scripts/SceneTransitionManager.gd")

var _o2_ratio: float = 1.0
var _o2_bar_tex: Texture2D
var _stamina_bar_tex: Texture2D
var _o2_draw: Control

var _riding_panel: VBoxContainer
var _grip_fill: ColorRect
var _fish_stamina_fill: ColorRect
var _catch_lbl: Label
var _flash_time: float = 0.0


func _ready() -> void:
	_o2_bar_tex = STM.load_tex("res://assets/underwater/sliced/ui_o2_bar.png")
	_stamina_bar_tex = STM.load_tex("res://assets/underwater/sliced/ui_stamina_bar.png")

	# 1. Top-Left Wood-Framed O2 Bubble Bar
	var o2_wrap := Control.new()
	o2_wrap.position = Vector2(18, 14)
	o2_wrap.size = Vector2(266, 54)
	add_child(o2_wrap)

	if _o2_bar_tex != null:
		var o2_bg := TextureRect.new()
		o2_bg.texture = _o2_bar_tex
		o2_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		o2_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		o2_bg.size = Vector2(266, 54)
		o2_wrap.add_child(o2_bg)

	_o2_draw = Control.new()
	_o2_draw.size = Vector2(266, 54)
	_o2_draw.draw.connect(_on_draw_o2_overlay)
	o2_wrap.add_child(_o2_draw)

	var o2_tag := Label.new()
	o2_tag.text = "O2"
	o2_tag.position = Vector2(272, 14)
	o2_tag.add_theme_font_size_override("font_size", 16)
	o2_tag.add_theme_color_override("font_color", Color(0.84, 0.97, 1.0))
	o2_tag.add_theme_color_override("font_outline_color", Color(0.08, 0.20, 0.28))
	o2_tag.add_theme_constant_override("outline_size", 4)
	o2_wrap.add_child(o2_tag)

	# 2. Top-Center Brass-Framed Grip & Rare Fish Stamina Bars (visible only while riding)
	_riding_panel = VBoxContainer.new()
	_riding_panel.anchor_left = 0.5
	_riding_panel.anchor_right = 0.5
	_riding_panel.offset_left = -150
	_riding_panel.offset_right = 150
	_riding_panel.offset_top = 14
	_riding_panel.add_theme_constant_override("separation", 6)
	_riding_panel.visible = false
	add_child(_riding_panel)

	_grip_fill = _make_brass_bar("握力", Color(0.32, 0.86, 0.54))
	_fish_stamina_fill = _make_brass_bar("鱼体力", Color(0.96, 0.72, 0.24))

	# 3. Top-Right Compact Catch Counter
	var catch_box := PanelContainer.new()
	catch_box.anchor_left = 1.0
	catch_box.anchor_right = 1.0
	catch_box.offset_left = -170
	catch_box.offset_right = -18
	catch_box.offset_top = 16
	catch_box.offset_bottom = 52
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.24, 0.34, 0.85)
	st.border_color = Color(0.58, 0.86, 0.94, 0.9)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(6)
	catch_box.add_theme_stylebox_override("panel", st)
	add_child(catch_box)

	_catch_lbl = Label.new()
	_catch_lbl.text = "捕获: 0"
	_catch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_lbl.add_theme_font_size_override("font_size", 16)
	_catch_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	catch_box.add_child(_catch_lbl)


func _make_brass_bar(label_text: String, fill_col: Color) -> ColorRect:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_riding_panel.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(52, 0)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
	lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.10, 0.06))
	lbl.add_theme_constant_override("outline_size", 4)
	row.add_child(lbl)

	var bar_wrap := Control.new()
	bar_wrap.custom_minimum_size = Vector2(230, 42)
	row.add_child(bar_wrap)

	var fill := ColorRect.new()
	fill.position = Vector2(38, 14)
	fill.size = Vector2(174, 14)
	fill.color = fill_col
	bar_wrap.add_child(fill)

	if _stamina_bar_tex != null:
		var frame := TextureRect.new()
		frame.texture = _stamina_bar_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.size = Vector2(230, 42)
		frame.modulate = Color(1, 1, 1, 0.95)
		bar_wrap.add_child(frame)

	return fill


func _process(delta: float) -> void:
	_flash_time += delta
	if _o2_ratio < 0.25 and _o2_draw != null:
		_o2_draw.queue_redraw()


func set_o2(ratio: float) -> void:
	_o2_ratio = clampf(ratio, 0.0, 1.0)
	if _o2_draw != null:
		_o2_draw.queue_redraw()


func set_riding_bars(active: bool, grip_ratio: float = 1.0, stamina_ratio: float = 1.0) -> void:
	if _riding_panel != null:
		_riding_panel.visible = active
	if active:
		if _grip_fill != null:
			_grip_fill.size.x = 174.0 * clampf(grip_ratio, 0.0, 1.0)
			_grip_fill.color = Color(0.92, 0.30, 0.24) if grip_ratio < 0.3 else Color(0.32, 0.86, 0.54)
		if _fish_stamina_fill != null:
			_fish_stamina_fill.size.x = 174.0 * clampf(stamina_ratio, 0.0, 1.0)


func update_catches(catches: Dictionary) -> void:
	var total := 0
	for k in catches:
		total += int(catches[k])
	var rare_n := int(catches.get("rare_abyss_perch", 0))
	if _catch_lbl != null:
		_catch_lbl.text = ("捕获: %d (★稀有x%d)" % [total, rare_n]) if rare_n > 0 else ("捕获: %d" % total)


func show_popup(text: String, col: Color = Color(1.0, 0.96, 0.78)) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.anchor_left = 0.5
	lbl.anchor_right = 0.5
	lbl.offset_left = -160
	lbl.offset_right = 160
	lbl.offset_top = 110
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.16, 0.24))
	lbl.add_theme_constant_override("outline_size", 5)
	add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "offset_top", 78.0, 1.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.2).set_delay(0.4)
	tw.chain().tween_callback(lbl.queue_free)


func _on_draw_o2_overlay() -> void:
	# Mask out depleted bubbles on the right side of the 10-bubble wood frame
	var lost := 1.0 - _o2_ratio
	if lost > 0.01:
		var bar_w := 218.0
		var mask_w := bar_w * lost
		_o2_draw.draw_rect(Rect2(24.0 + bar_w - mask_w, 16.0, mask_w, 22.0), Color(0.16, 0.12, 0.10, 0.78))
	if _o2_ratio < 0.25:
		var pulse := 0.25 + 0.25 * sin(_flash_time * 10.0)
		_o2_draw.draw_rect(Rect2(14.0, 12.0, 238.0, 30.0), Color(0.95, 0.22, 0.18, pulse), false, 2.5)
