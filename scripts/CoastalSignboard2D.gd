extends Node2D
class_name CoastalSignboard2D

## Rustic Coastal Wooden Signboard & Hanging `[E]` Key Badge (`OPTION 1` Design Implementation):
## - Standard Plaque: Weathered notched cedar plank (`wood_plaque_base.png`) + left hand-painted
##   category emblem (`icon_*.png`) + crisp dark-wood-outlined warm ivory CJK title (native 1:1 font rendering).
## - Interaction Prompt Variation: Smoothly unfurls & gently sways the hanging round wooden `[E]` Key Badge
##   (`wood_key_badge.png`) from the bottom-left hemp rope knot whenever the player enters doorstep range!

const STM := preload("res://scripts/SceneTransitionManager.gd")

var title_text: String = ""
var icon_key: String = "town_hall"
var key_hint_text: String = "[E]"
var compact_mode: bool = false

var _plaque_sp: Sprite2D
var _shadow_sp: Sprite2D
var _icon_sp: Sprite2D
var _title_lbl: Label

var _badge_pivot: Node2D
var _badge_sp: Sprite2D
var _badge_lbl: Label

var _interact_active: bool = false
var _badge_blend: float = 0.0
var _sway_time: float = 0.0
var _plaque_scale: float = 0.48


func setup(p_title: String, p_icon_key: String, p_compact: bool = false, p_start_active: bool = false) -> void:
	title_text = p_title.strip_edges()
	icon_key = p_icon_key
	compact_mode = p_compact
	_interact_active = p_start_active
	_badge_blend = 1.0 if p_start_active else 0.0
	if is_inside_tree():
		_rebuild_visuals()


func set_title_and_key(p_title: String, p_key_text: String = "[E]", p_icon_key: String = "") -> void:
	title_text = p_title.strip_edges()
	key_hint_text = p_key_text
	if not p_icon_key.is_empty():
		icon_key = p_icon_key
		var theme_res := preload("res://scripts/ArtTheme.gd").get_active()
		if _icon_sp != null and theme_res != null and theme_res.has_method("get_signboard_icon_path"):
			_icon_sp.texture = STM.load_tex(theme_res.get_signboard_icon_path(icon_key))
	if _title_lbl != null:
		_title_lbl.text = title_text
	if _badge_lbl != null:
		_badge_lbl.text = key_hint_text


func set_interact_active(active: bool, p_key_text: String = "[E]") -> void:
	_interact_active = active
	key_hint_text = p_key_text
	if _badge_lbl != null:
		_badge_lbl.text = key_hint_text
	set_process(true)


func is_interact_active() -> bool:
	return _interact_active


func _ready() -> void:
	_sway_time = randf_range(0.0, TAU)
	_rebuild_visuals()
	set_process(true)


func _rebuild_visuals() -> void:
	for c in get_children():
		c.queue_free()

	var theme_res := preload("res://scripts/ArtTheme.gd").get_active()
	var ui_paths: Dictionary = theme_res.get_signboard_ui_paths() if (theme_res != null and theme_res.has_method("get_signboard_ui_paths")) else {}
	var plaque_tex: Texture2D = STM.load_tex(str(ui_paths.get("plaque_base", "")))
	var badge_tex: Texture2D = STM.load_tex(str(ui_paths.get("key_badge", "")))
	var icon_tex: Texture2D = STM.load_tex(theme_res.get_signboard_icon_path(icon_key)) if (theme_res != null and theme_res.has_method("get_signboard_icon_path")) else null

	# Adaptive plaque width: compact prompts (0.42x = 202x55), standard buildings (0.50x = 240x65), 8+ chars (0.55x = 264x72)
	if compact_mode:
		_plaque_scale = 0.42
	elif title_text.length() >= 8:
		_plaque_scale = 0.55
	else:
		_plaque_scale = 0.50

	var pw := 480.0 * _plaque_scale
	var ph := 131.0 * _plaque_scale

	# 1. Soft tactile drop shadow beneath wooden signboard
	if plaque_tex != null:
		_shadow_sp = Sprite2D.new()
		_shadow_sp.name = "PlaqueDropShadow"
		_shadow_sp.texture = plaque_tex
		_shadow_sp.scale = Vector2(_plaque_scale, _plaque_scale)
		_shadow_sp.position = Vector2(1.0, 4.5)
		_shadow_sp.modulate = Color(0.05, 0.04, 0.03, 0.36)
		add_child(_shadow_sp)

		# 2. Main Rustic Coastal Cedar Plaque
		_plaque_sp = Sprite2D.new()
		_plaque_sp.name = "PlaqueSprite"
		_plaque_sp.texture = plaque_tex
		_plaque_sp.scale = Vector2(_plaque_scale, _plaque_scale)
		add_child(_plaque_sp)

	# 3. Left Hand-Painted Woodcut Category Icon (sits right inside left carved panel, matching design draft!)
	if icon_tex != null:
		_icon_sp = Sprite2D.new()
		_icon_sp.name = "CategoryIcon"
		_icon_sp.texture = icon_tex
		var icon_target := ph * 0.80
		var isc := icon_target / float(maxi(1, icon_tex.get_height()))
		_icon_sp.scale = Vector2(isc, isc)
		_icon_sp.position = Vector2(-pw * 0.285, 0.5)
		add_child(_icon_sp)

	# 4. Crisp Bold Native-Resolution Aged-Ivory CJK Lettering with Dark Woodcut Outline (matching design draft proportion!)
	_title_lbl = Label.new()
	_title_lbl.name = "PlaqueTitleLabel"
	_title_lbl.text = title_text
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var text_left := -pw * 0.165
	var text_right := pw * 0.450
	_title_lbl.position = Vector2(text_left, -ph * 0.46)
	_title_lbl.size = Vector2(text_right - text_left, ph * 0.92)
	_title_lbl.custom_minimum_size = _title_lbl.size

	var fsize := 17 if compact_mode else (19 if title_text.length() >= 8 else 21)
	_title_lbl.add_theme_font_size_override("font_size", fsize)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84, 1.0))
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.24, 0.14, 0.08, 1.0))
	_title_lbl.add_theme_constant_override("outline_size", 6)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.10, 0.06, 0.03, 0.55))
	_title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_title_lbl)

	# 5. Hanging Round Wooden `[E]` Key Badge anchored at the bottom-left rope knot!
	_badge_pivot = Node2D.new()
	_badge_pivot.name = "HangingKeyBadgePivot"
	# Aligns top rope loop directly with the plaque's left knotted rope eyelet
	_badge_pivot.position = Vector2(-pw * 0.405, ph * 0.13)
	add_child(_badge_pivot)

	var b_scale := _plaque_scale * 0.78
	var bh := 136.0 * b_scale
	if badge_tex != null:
		var b_shadow := Sprite2D.new()
		b_shadow.texture = badge_tex
		b_shadow.scale = Vector2(b_scale, b_scale)
		b_shadow.position = Vector2(1.0, bh * 0.46 + 3.0)
		b_shadow.modulate = Color(0.05, 0.04, 0.03, 0.34)
		_badge_pivot.add_child(b_shadow)

		_badge_sp = Sprite2D.new()
		_badge_sp.name = "KeyBadgeSprite"
		_badge_sp.texture = badge_tex
		_badge_sp.scale = Vector2(b_scale, b_scale)
		_badge_sp.position = Vector2(0.0, bh * 0.46)
		_badge_pivot.add_child(_badge_sp)

	_badge_lbl = Label.new()
	_badge_lbl.name = "KeyBadgeLabel"
	_badge_lbl.text = key_hint_text
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Disc center is at ~63% of badge height (below top braided rope loop)
	var disc_cy := bh * 0.60
	_badge_lbl.position = Vector2(-24.0, disc_cy - 13.0)
	_badge_lbl.size = Vector2(48.0, 26.0)
	_badge_lbl.custom_minimum_size = Vector2(48.0, 26.0)
	_badge_lbl.add_theme_font_size_override("font_size", 13 if compact_mode else 15)
	_badge_lbl.add_theme_color_override("font_color", Color(0.99, 0.95, 0.86, 1.0))
	_badge_lbl.add_theme_color_override("font_outline_color", Color(0.22, 0.13, 0.08, 0.98))
	_badge_lbl.add_theme_constant_override("outline_size", 4)
	_badge_pivot.add_child(_badge_lbl)

	_apply_badge_visual_state()


func _process(delta: float) -> void:
	_sway_time += delta
	var target := 1.0 if _interact_active else 0.0
	if absf(_badge_blend - target) > 0.004:
		_badge_blend = move_toward(_badge_blend, target, delta * 6.5)
	else:
		_badge_blend = target

	_apply_badge_visual_state()

	if not _interact_active and _badge_blend <= 0.001:
		set_process(false)


func _apply_badge_visual_state() -> void:
	if _badge_pivot == null:
		return
	if _badge_blend <= 0.01:
		_badge_pivot.visible = false
		if _plaque_sp != null:
			_plaque_sp.modulate = Color.WHITE
		return

	_badge_pivot.visible = true
	var pop := lerpf(0.62, 1.0, ease(_badge_blend, 0.45))
	_badge_pivot.scale = Vector2(pop, pop)
	_badge_pivot.modulate.a = _badge_blend
	# Gentle coastal sea-breeze pendulum sway on the hanging wooden [E] tag!
	_badge_pivot.rotation = sin(_sway_time * 3.2) * 0.075 * _badge_blend
	if _plaque_sp != null:
		var glow := lerpf(1.0, 1.07, _badge_blend)
		_plaque_sp.modulate = Color(glow, glow * 0.99, glow * 0.97, 1.0)
