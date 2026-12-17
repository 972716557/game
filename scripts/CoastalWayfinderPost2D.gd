extends Node2D
class_name CoastalWayfinderPost2D

## Pure Diegetic In-World 2D Signpost Prop (场景指路牌物件 — ZERO floating popup UI or [E] prompts!):
## Renders chunky woodcut-ink & warm-ivory directional arrows (`↑`, `←`, `↓`, `→`) and foreshortened
## woodcut-outlined CJK destination text DIRECTLY onto each tilted wooden plank in 3/4 isometric perspective:
## - `"crossroad"`: 3 front-mounted wooden arrow planks (`prop_signpost_crossroad.png`, 440x440, grounded at 220,422)
##     * Plank 0 (top,    -13.1°): e.g. `↑ 市政厅/观海诊所`
##     * Plank 1 (middle,  -9.5°): e.g. `← 海鲜老馆`
##     * Plank 2 (bottom, +11.3°): e.g. `↓ 鱼骨港`
## - `"coastal"`: Wide angled wooden plank with coral starfish (`prop_signpost_coastal.png`, 460x340, grounded at 160,324)
##     * 2 stacked perspective-aligned plank lines painted directly beside the coral starfish!

const STM := preload("res://scripts/SceneTransitionManager.gd")

var variant: String = "crossroad"
var board_lines: Array = []
var flip_post: bool = false

var _shadow_tex: Texture2D = null
var _post_sp: Sprite2D = null
var _plank_rows: Array[Node2D] = []


## Draws a single perspective-aligned plank inscription (chunky woodcut arrow + high-DPI outlined CJK text)
class PlankInscription2D extends Node2D:
	var arrow_dir: String = "" # "up", "down", "left", "right", or ""
	var clean_text: String = ""
	var max_plank_w: float = 92.0
	var base_font_px: int = 26

	const INK_OUTLINE := Color(0.20, 0.12, 0.07, 0.98)
	const IVORY_FILL  := Color(0.98, 0.94, 0.84, 0.98)
	const DROP_SHADOW := Color(0.10, 0.06, 0.03, 0.45)

	var _arrow_x: float = 0.0
	var _lbl_holder: Node2D

	func setup_row(raw_line: String, p_max_w: float, p_font_px: int = 26) -> void:
		max_plank_w = p_max_w
		base_font_px = p_font_px
		var s := raw_line.strip_edges()
		arrow_dir = ""
		if s.begins_with("↑"):
			arrow_dir = "up"
			s = s.substr(1).strip_edges()
		elif s.begins_with("↓"):
			arrow_dir = "down"
			s = s.substr(1).strip_edges()
		elif s.begins_with("←"):
			arrow_dir = "left"
			s = s.substr(1).strip_edges()
		elif s.begins_with("→"):
			arrow_dir = "right"
			s = s.substr(1).strip_edges()
		clean_text = s
		_rebuild()

	func _rebuild() -> void:
		for c in get_children():
			c.queue_free()

		# Supersample font at 2x resolution then scale down with 0.82x horizontal isometric foreshortening!
		var char_cnt := maxi(1, clean_text.length())
		var fpx := base_font_px
		if char_cnt >= 7:
			fpx = int(round(float(base_font_px) * 0.78))
		elif char_cnt >= 5:
			fpx = int(round(float(base_font_px) * 0.88))

		var lbl_scale_y := 0.44
		var lbl_scale_x := lbl_scale_y * (0.78 if char_cnt >= 6 else 0.84)

		var est_char_w := float(fpx) * lbl_scale_x * 0.96
		# ASCII '/' or spaces are narrower than full-width CJK glyphs
		var text_w := 0.0
		for i in range(clean_text.length()):
			var ch_code := clean_text.unicode_at(i)
			text_w += (est_char_w * 0.45) if ch_code < 128 else est_char_w

		var arrow_w := 13.5 if not arrow_dir.is_empty() else 0.0
		var gap := 3.0 if not arrow_dir.is_empty() else 0.0
		var total_w := arrow_w + gap + text_w

		# Auto-fit inside usable plank width so lettering never touches plank edges or rope wraps
		if total_w > max_plank_w and total_w > 1.0:
			var fit := max_plank_w / total_w
			lbl_scale_x *= fit
			lbl_scale_y *= clampf(fit * 1.06, 0.78, 1.0)
			text_w *= fit
			total_w = arrow_w + gap + text_w

		var start_x := -total_w * 0.5
		_arrow_x = start_x + arrow_w * 0.5

		_lbl_holder = Node2D.new()
		var text_cx := start_x + arrow_w + gap + text_w * 0.5
		_lbl_holder.position = Vector2(text_cx, 0.0)
		_lbl_holder.scale = Vector2(lbl_scale_x, lbl_scale_y)
		add_child(_lbl_holder)

		var lbl := Label.new()
		lbl.text = clean_text
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var box_w := 360.0
		var box_h := 64.0
		lbl.position = Vector2(-box_w * 0.5, -box_h * 0.5)
		lbl.size = Vector2(box_w, box_h)
		lbl.custom_minimum_size = lbl.size
		lbl.add_theme_font_size_override("font_size", fpx)
		lbl.add_theme_color_override("font_color", IVORY_FILL)
		lbl.add_theme_color_override("font_outline_color", INK_OUTLINE)
		lbl.add_theme_constant_override("outline_size", 7)
		lbl.add_theme_color_override("font_shadow_color", DROP_SHADOW)
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 2)
		_lbl_holder.add_child(lbl)
		queue_redraw()

	func _draw() -> void:
		if arrow_dir.is_empty():
			return
		var c := Vector2(_arrow_x, 0.5)
		var rot := 0.0
		match arrow_dir:
			"up":    rot = -PI * 0.5
			"down":  rot = PI * 0.5
			"left":  rot = PI
			"right": rot = 0.0

		# Chunky hand-crafted woodcut arrow (pointing +X before rotation)
		var outer := _rotate_pts(PackedVector2Array([
			Vector2(-6.4, -2.5), Vector2(-0.4, -2.5), Vector2(-0.4, -5.8),
			Vector2(6.8, 0.0),
			Vector2(-0.4, 5.8),  Vector2(-0.4, 2.5),  Vector2(-6.4, 2.5)
		]), rot, c)
		var inner := _rotate_pts(PackedVector2Array([
			Vector2(-5.0, -1.3), Vector2(0.8, -1.3), Vector2(0.8, -3.7),
			Vector2(4.9, 0.0),
			Vector2(0.8, 3.7),   Vector2(0.8, 1.3),  Vector2(-5.0, 1.3)
		]), rot, c)
		var shad := _rotate_pts(PackedVector2Array([
			Vector2(-6.4, -2.5), Vector2(-0.4, -2.5), Vector2(-0.4, -5.8),
			Vector2(6.8, 0.0),
			Vector2(-0.4, 5.8),  Vector2(-0.4, 2.5),  Vector2(-6.4, 2.5)
		]), rot, c + Vector2(0.0, 1.2))

		draw_colored_polygon(shad, DROP_SHADOW)
		draw_colored_polygon(outer, INK_OUTLINE)
		draw_colored_polygon(inner, IVORY_FILL)

	func _rotate_pts(pts: PackedVector2Array, ang: float, center: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in pts:
			out.append(center + p.rotated(ang))
		return out


func setup(cfg: Dictionary, _player_node: Node2D, shadow_tex: Texture2D) -> void:
	variant = str(cfg.get("variant", "crossroad"))
	flip_post = bool(cfg.get("flip", false))
	_shadow_tex = shadow_tex

	board_lines = cfg.get("lines", [])
	if board_lines.is_empty() and cfg.has("text"):
		board_lines = str(cfg["text"]).strip_edges().split("  ", false)

	if is_inside_tree():
		_build_nodes()


func get_inscribed_plank_count() -> int:
	return _plank_rows.size()


func _ready() -> void:
	_build_nodes()


func _build_nodes() -> void:
	for c in get_children():
		c.queue_free()
	_plank_rows.clear()

	var theme_res := preload("res://scripts/ArtTheme.gd").get_active()
	var prop_key := "signpost_coastal" if variant == "coastal" else "signpost_crossroad"
	var post_tex: Texture2D = STM.load_tex(theme_res.get_prop_sprite_path(prop_key)) if theme_res != null else null

	# 1. Soft warm ground contact shadow directly under the wooden post trunk
	if _shadow_tex != null:
		var sh := Sprite2D.new()
		sh.name = "PostContactShadow"
		sh.texture = _shadow_tex
		sh.scale = Vector2(0.42, 0.24)
		sh.position = Vector2(0.0, 2.0)
		sh.z_index = -1
		add_child(sh)

	# 2. Hand-painted Woodcut Signpost Prop + Direct Perspective-Aligned Plank Lettering!
	if post_tex != null:
		_post_sp = Sprite2D.new()
		_post_sp.name = "SignpostSprite"
		_post_sp.texture = post_tex
		_post_sp.centered = false

		if variant == "coastal":
			# 460x340 canvas, trunk ground anchor at (160, 324)
			var psc := 0.44
			_post_sp.scale = Vector2(psc, psc)
			_post_sp.position = Vector2(-160.0 * psc, -324.0 * psc)
			add_child(_post_sp)

			# Paint 1-2 lines directly onto the angled wooden plank to the right of the coral starfish!
			# Measured plank center relative to trunk anchor (160, 324): (+146, -200), slope = -14.4 deg
			var plank_center := Vector2(146.0, -200.0) * psc
			var plank_ang := deg_to_rad(-14.4)
			var normal_dir := Vector2(-sin(plank_ang), cos(plank_ang))
			var cnt := mini(2, board_lines.size())
			for li in range(cnt):
				var row_off := 0.0 if cnt == 1 else (-12.5 if li == 0 else 12.5)
				var row := PlankInscription2D.new()
				row.name = "PlankRow_%d" % li
				row.position = plank_center + normal_dir * row_off
				row.rotation = plank_ang
				row.skew = deg_to_rad(7.0)
				row.setup_row(str(board_lines[li]), 72.0, 25)
				add_child(row)
				_plank_rows.append(row)
		else:
			# 440x440 canvas (`prop_signpost_crossroad.png`), trunk ground anchor at (220, 422)
			var psc := 0.43
			_post_sp.scale = Vector2(psc, psc)
			_post_sp.position = Vector2(-220.0 * psc, -422.0 * psc)
			add_child(_post_sp)

			# Exact pixel-measured centers & angles of the 3 front-nailed wooden arrow planks:
			# - Plank 0 (top,    right-tipped): rel (+5.5,  -325.0), slope -13.1 deg, usable w = 88px
			# - Plank 1 (middle, left-tipped):  rel (+2.0,  -243.0), slope  -9.5 deg, usable w = 80px
			# - Plank 2 (bottom, right-roped):  rel (-22.0, -168.5), slope +11.3 deg, usable w = 62px (left of rope!)
			var plank_specs := [
				{"rel": Vector2(5.5, -325.0),   "deg": -13.1, "skew":  6.0, "max_w": 88.0, "fpx": 25},
				{"rel": Vector2(2.0, -243.0),   "deg":  -9.5, "skew":  5.0, "max_w": 78.0, "fpx": 27},
				{"rel": Vector2(-22.0, -168.5), "deg":  11.3, "skew": -5.0, "max_w": 62.0, "fpx": 27}
			]
			var cnt3 := mini(3, board_lines.size())
			for pi in range(cnt3):
				var sp: Dictionary = plank_specs[pi]
				var row3 := PlankInscription2D.new()
				row3.name = "PlankRow_%d" % pi
				row3.position = Vector2(sp["rel"]) * psc
				row3.rotation = deg_to_rad(float(sp["deg"]))
				row3.skew = deg_to_rad(float(sp["skew"]))
				row3.setup_row(str(board_lines[pi]), float(sp["max_w"]), int(sp["fpx"]))
				add_child(row3)
				_plank_rows.append(row3)

	# 3. Physical trunk collider so characters walk naturally around the wooden post
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22.0, 14.0)
	cs.shape = rect
	cs.position = Vector2(0.0, -5.0)
	body.add_child(cs)
	add_child(body)
