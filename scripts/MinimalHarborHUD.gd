extends CanvasLayer
class_name MinimalHarborHUD

## Minimalist diegetic HUD matching ONLY the two wooden plaques from the master concept art:
## - Top-left wooden board: "第1天 · 春" + 5 heart icons
## - Top-right gold coin counter: "$580" (animates gently when earning coins from fishing/harvesting)
## Zero extra text banners, tutorials, or clutter!

var _coins: int = 580
var _day: int = 1
var _day_lbl: Label
var _coin_lbl: Label
var _zone_banner: PanelContainer
var _zone_lbl: Label
var _zone_tween: Tween


func _ready() -> void:
	if Engine.has_singleton("SceneTransitionManager") or get_node_or_null("/root/SceneTransitionManager") != null:
		var stm := get_node("/root/SceneTransitionManager")
		_coins = stm.coins
		_day = stm.day

	# 1. Top-Left Wooden Day/Hearts Plaque
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.92, 0.86, 0.74, 0.96)
	style.border_color = Color(0.45, 0.31, 0.20, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	_day_lbl = Label.new()
	_day_lbl.text = "第%d天 · 春" % _day
	_day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day_lbl.add_theme_font_size_override("font_size", 18)
	_day_lbl.add_theme_color_override("font_color", Color(0.28, 0.19, 0.13))
	vbox.add_child(_day_lbl)

	var hearts := Label.new()
	hearts.text = "♥ ♥ ♥ ♡ ♡"
	hearts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hearts.add_theme_font_size_override("font_size", 16)
	hearts.add_theme_color_override("font_color", Color(0.82, 0.28, 0.24))
	vbox.add_child(hearts)

	# 2. Top-Right Coin Readout
	_coin_lbl = Label.new()
	_coin_lbl.text = "$%d" % _coins
	_coin_lbl.anchor_left = 1.0
	_coin_lbl.anchor_right = 1.0
	_coin_lbl.offset_left = -140
	_coin_lbl.offset_right = -24
	_coin_lbl.offset_top = 20
	_coin_lbl.offset_bottom = 56
	_coin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coin_lbl.pivot_offset = Vector2(100, 18)
	_coin_lbl.add_theme_font_size_override("font_size", 24)
	_coin_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74))
	_coin_lbl.add_theme_color_override("font_outline_color", Color(0.24, 0.16, 0.11))
	_coin_lbl.add_theme_constant_override("outline_size", 5)
	add_child(_coin_lbl)

	var stm := get_node_or_null("/root/SceneTransitionManager")
	if stm != null and not stm.pending_return_summary.is_empty():
		_show_return_summary(stm.pending_return_summary)
		stm.pending_return_summary = {}

	# 3. Top-Center Region Banner (fade in/out on entering town zones)
	_zone_banner = PanelContainer.new()
	_zone_banner.anchor_left = 0.5
	_zone_banner.anchor_right = 0.5
	_zone_banner.offset_left = -130
	_zone_banner.offset_right = 130
	_zone_banner.offset_top = 74
	_zone_banner.offset_bottom = 110
	_zone_banner.modulate.a = 0.0
	var zst := StyleBoxFlat.new()
	zst.bg_color = Color(0.18, 0.24, 0.28, 0.84)
	zst.border_color = Color(0.92, 0.84, 0.66, 0.9)
	zst.set_border_width_all(2)
	zst.set_corner_radius_all(14)
	zst.set_content_margin_all(6)
	_zone_banner.add_theme_stylebox_override("panel", zst)
	add_child(_zone_banner)

	_zone_lbl = Label.new()
	_zone_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_lbl.add_theme_font_size_override("font_size", 16)
	_zone_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	_zone_banner.add_child(_zone_lbl)


func show_zone_banner(zone_name: String) -> void:
	if _zone_banner == null or _zone_lbl == null:
		return
	_zone_lbl.text = "— %s —" % zone_name
	if _zone_tween != null and _zone_tween.is_valid():
		_zone_tween.kill()
	_zone_banner.modulate.a = 0.0
	_zone_tween = create_tween()
	_zone_tween.tween_property(_zone_banner, "modulate:a", 1.0, 0.35).set_ease(Tween.EASE_OUT)
	_zone_tween.tween_interval(1.6)
	_zone_tween.tween_property(_zone_banner, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)


func _show_return_summary(summary: Dictionary) -> void:
	var catches: Dictionary = summary.get("catches", {})
	var total_fish := 0
	for k in catches:
		total_fish += int(catches[k])
	var earned := int(summary.get("earned", 0))
	var emergency := bool(summary.get("emergency", false))

	var toast := PanelContainer.new()
	toast.anchor_left = 0.5
	toast.anchor_right = 0.5
	toast.offset_left = -165
	toast.offset_right = 165
	toast.offset_top = 24
	toast.offset_bottom = 66
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14, 0.34, 0.42, 0.92) if not emergency else Color(0.55, 0.24, 0.20, 0.92)
	st.border_color = Color(0.88, 0.80, 0.62, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(8)
	toast.add_theme_stylebox_override("panel", st)
	add_child(toast)

	var lbl := Label.new()
	if emergency:
		lbl.text = "氧气耗尽紧急上浮！带回 %d 条鱼 (+$%d)" % [total_fish, earned]
	else:
		lbl.text = "满载而归：捕获 %d 条鱼 (+$%d)" % [total_fish, earned]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	toast.add_child(lbl)

	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(toast, "modulate:a", 0.0, 0.6)
	tw.tween_callback(toast.queue_free)


func refresh_day(new_day: int) -> void:
	_day = new_day
	if _day_lbl != null:
		_day_lbl.text = "第%d天 · 春" % _day


func add_coins(amount: int) -> void:
	_coins += amount
	var stm := get_node_or_null("/root/SceneTransitionManager")
	if stm != null:
		stm.coins = _coins
	if _coin_lbl != null:
		_coin_lbl.text = "$%d" % _coins
		var tw := create_tween()
		tw.tween_property(_coin_lbl, "scale", Vector2(1.22, 1.22), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(_coin_lbl, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_IN_OUT)
