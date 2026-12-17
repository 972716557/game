extends SceneTree

## Chroma-keys and aligns the 3 wooden wayfinding / signpost assets:
## 1. `props/prop_signpost_crossroad.png` (320x260, post trunk base dead-centered at x=160, y=250)
## 2. `props/prop_signpost_coastal.png`   (320x260, post trunk base dead-centered at x=160, y=250)
## 3. `ui/wood_direction_board.png`       (440w proportional multi-line rope-corner wooden board)
## Exports `res://debug/wayfinder_assets_preview.png`.

const ARTIFACT_DIR  := "/Users/yuchen/.gemini/antigravity/brain/ec6fbc92-8dae-4e5b-b6fa-30239652e46d"
const CROSSROAD_RAW := "prop_signpost_inworld_3plank_1797472963914.jpg"
const COASTAL_RAW   := "prop_signpost_coastal_1797471989867.jpg"
const BOARD_RAW     := "ui_wood_direction_board_1797472002634.jpg"


func _init() -> void:
	var theme_base := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut")
	var props_dir := theme_base + "/props"
	var ui_dir := theme_base + "/ui"
	var debug_dir := ProjectSettings.globalize_path("res://debug")
	DirAccess.make_dir_recursive_absolute(props_dir)
	DirAccess.make_dir_recursive_absolute(ui_dir)
	DirAccess.make_dir_recursive_absolute(debug_dir)

	# 1. Bake 3-plank front-mounted in-world signpost onto 440x440 (trunk ground anchor at x=220, y=422)
	var cross_png := _bake_grounded_post_hd(ARTIFACT_DIR + "/" + CROSSROAD_RAW, 440, 440, 220, 422, 404, true)
	cross_png.save_png(props_dir + "/prop_signpost_crossroad.png")
	print("[WAYFINDER_BAKER] Saved prop_signpost_crossroad.png (440x440, grounded at 220,422)")
	_measure_crossroad_planks(cross_png)

	# 2. Bake coastal starfish single-plank signpost onto 460x340 (trunk ground anchor at x=160, y=324)
	var coast_png := _bake_grounded_post_hd(ARTIFACT_DIR + "/" + COASTAL_RAW, 460, 340, 160, 324, 292, false)
	coast_png.save_png(props_dir + "/prop_signpost_coastal.png")
	print("[WAYFINDER_BAKER] Saved prop_signpost_coastal.png (460x340, grounded at 160,324)")
	_measure_coastal_plank(coast_png)

	var prev := Image.create(940, 460, false, Image.FORMAT_RGBA8)
	prev.fill(Color(0.95, 0.92, 0.86, 1.0))
	_alpha_blit(prev, cross_png, Vector2i(20, 10))
	_alpha_blit(prev, coast_png, Vector2i(465, 92))
	prev.save_png(debug_dir + "/wayfinder_assets_preview.png")
	print("[WAYFINDER_BAKER] Exported res://debug/wayfinder_assets_preview.png")
	quit(0)


func _bake_grounded_post_hd(raw_path: String, cw: int, ch: int, anchor_x: int, anchor_y: int, target_h: int, has_grass_base: bool) -> Image:
	var keyed := _load_and_key(raw_path)
	var bb := _get_bbox(keyed)
	var crop := keyed.get_region(bb)
	var sc := float(target_h) / float(maxi(1, bb.size.y))
	var nw := maxi(1, int(round(float(bb.size.x) * sc)))
	var nh := maxi(1, int(round(float(bb.size.y) * sc)))
	crop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)

	# Measure wooden trunk X center (at 78% height for grass-base post so side pebbles don't bias X, or bottom 16px for plain post)
	var sample_y0 := int(float(nh) * 0.74) if has_grass_base else maxi(0, nh - 16)
	var sample_y1 := int(float(nh) * 0.84) if has_grass_base else nh
	var sum_x := 0.0
	var cnt := 0.0
	for y in range(sample_y0, sample_y1):
		for x in range(nw):
			var c := crop.get_pixel(x, y)
			if c.a > 0.5:
				sum_x += float(x) * c.a
				cnt += c.a
	var trunk_cx := int(round(sum_x / cnt)) if cnt > 0.0 else (nw / 2)

	var canvas := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
	var paste_x := clampi(anchor_x - trunk_cx, 4, maxi(4, cw - 4 - nw))
	var paste_y := anchor_y - nh + (10 if has_grass_base else 0)
	_alpha_blit(canvas, crop, Vector2i(paste_x, paste_y))
	return canvas


func _measure_crossroad_planks(img: Image) -> void:
	# Scan left column (x=150) and right column (x=285) to measure exact Y centers & slope of the 3 planks!
	for col_x in [145, 220, 295]:
		var spans := []
		var in_span := false
		var y0 := 0
		for y in range(20, 320):
			var c := img.get_pixel(col_x, y)
			var is_wood := (c.a > 0.7 and c.r > 0.32)
			if is_wood and not in_span:
				in_span = true
				y0 = y
			elif not is_wood and in_span:
				in_span = false
				if y - y0 > 18:
					spans.append([y0, y - 1, (y0 + y - 1) * 0.5])
		print("  [CROSSROAD x=", col_x, "] wood spans: ", spans)
	for row_y in [95, 175, 250]:
		var x0 := 440; var x1 := 0
		for x in range(440):
			if img.get_pixel(x, row_y).a > 0.5:
				if x < x0: x0 = x
				if x > x1: x1 = x
		print("  [CROSSROAD y=", row_y, "] x=[", x0, "..", x1, "] mid=", (x0 + x1) * 0.5)


func _measure_coastal_plank(img: Image) -> void:
	for col_x in [230, 300, 370]:
		var y0 := 340; var y1 := 0
		for y in range(20, 280):
			if img.get_pixel(col_x, y).a > 0.5:
				if y < y0: y0 = y
				if y > y1: y1 = y
		print("  [COASTAL x=", col_x, "] y=[", y0, "..", y1, "] mid=", (y0 + y1) * 0.5)


func _load_and_key(path: String) -> Image:
	var img := Image.new()
	if img.load(path) != OK:
		push_error("Failed to load raw JPG: " + path)
		quit(1)
		return img
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var excess := minf(c.r, c.b) - c.g
			var magenta_dist := Vector2(c.r - 1.0, c.b - 1.0).length() + c.g * 1.35
			if excess > 0.28 or magenta_dist < 0.42:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			elif excess > 0.035:
				var a := clampf((0.28 - excess) / (0.28 - 0.035), 0.0, 1.0)
				var bg_w := 1.0 - a
				var nr := clampf((c.r - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.14)
				var nb := clampf((c.b - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.08)
				var ng := clampf(c.g / maxf(a, 0.28), 0.06, 0.92)
				img.set_pixel(x, y, Color(nr, ng, nb, a * a))
	return img


func _get_bbox(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := w; var y0 := h; var x1 := 0; var y1 := 0
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			if img.get_pixel(x, y).a > 0.35:
				var nb := 0
				if img.get_pixel(x + 1, y).a > 0.25: nb += 1
				if img.get_pixel(x - 1, y).a > 0.25: nb += 1
				if img.get_pixel(x, y + 1).a > 0.25: nb += 1
				if img.get_pixel(x, y - 1).a > 0.25: nb += 1
				if nb >= 2:
					if x < x0: x0 = x
					if x > x1: x1 = x
					if y < y0: y0 = y
					if y > y1: y1 = y
	if x1 < x0 or y1 < y0:
		return Rect2i(0, 0, w, h)
	return Rect2i(maxi(0, x0 - 2), maxi(0, y0 - 2), mini(w - x0 + 4, x1 - x0 + 5), mini(h - y0 + 4, y1 - y0 + 5))


func _alpha_blit(dst: Image, src: Image, offset: Vector2i) -> void:
	var dw := dst.get_width()
	var dh := dst.get_height()
	var sw := src.get_width()
	var sh := src.get_height()
	for sy in range(sh):
		var dy := sy + offset.y
		if dy < 0 or dy >= dh:
			continue
		for sx in range(sw):
			var dx := sx + offset.x
			if dx < 0 or dx >= dw:
				continue
			var sc := src.get_pixel(sx, sy)
			if sc.a <= 0.005:
				continue
			if sc.a >= 0.995:
				dst.set_pixel(dx, dy, sc)
			else:
				var dc := dst.get_pixel(dx, dy)
				var out_a := sc.a + dc.a * (1.0 - sc.a)
				if out_a > 0.001:
					var nr := (sc.r * sc.a + dc.r * dc.a * (1.0 - sc.a)) / out_a
					var ng := (sc.g * sc.a + dc.g * dc.a * (1.0 - sc.a)) / out_a
					var nb := (sc.b * sc.a + dc.b * dc.a * (1.0 - sc.a)) / out_a
					dst.set_pixel(dx, dy, Color(nr, ng, nb, out_a))
