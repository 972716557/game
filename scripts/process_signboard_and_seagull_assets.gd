extends SceneTree

## Chroma-keys and slices:
## 1. Blank Rustic Coastal Wooden Plaque (`ui/wood_plaque_base.png`)
## 2. Hanging Round Wooden `[E]` Key Medallion (`ui/wood_key_badge.png`)
## 3. 12 Hand-Painted Woodcut Building & Prompt Category Icons (`ui/icons/icon_*.png`)
## 4. 4 Hand-Painted Woodcut Coastal Seagull Poses (`props/seagulls/seagull_*.png`)
## Exports visual verification contact sheet `res://debug/signboard_and_seagull_preview.png`.

const ARTIFACT_DIR := "/Users/yuchen/.gemini/antigravity/brain/ec6fbc92-8dae-4e5b-b6fa-30239652e46d"
const PLAQUE_RAW   := "ui_wood_plaque_base_1797469037622.jpg"
const BADGE_RAW    := "ui_wood_key_badge_1797469045973.jpg"
const ICONS_RAW    := "ui_sign_icons_grid_clean_1797469085397.jpg"
const SEAGULL_RAW  := "seagull_sprites_2x2_1797469032904.jpg"

const ICON_KEYS := [
	"festival_pavilion", "tavern_0star", "noodle_shop",    "flower_shop",
	"town_hall",         "bank",         "clinic",         "rival_plot",
	"fish_market",       "boatyard",     "lookout_shrine", "fishing_spot"
]

const SEAGULL_KEYS := [
	"fly_up",   "fly_glide",
	"fly_down", "perch"
]


func _init() -> void:
	var theme_base := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut")
	var ui_dir := theme_base + "/ui"
	var icon_dir := ui_dir + "/icons"
	var gull_dir := theme_base + "/props/seagulls"
	var debug_dir := ProjectSettings.globalize_path("res://debug")
	DirAccess.make_dir_recursive_absolute(icon_dir)
	DirAccess.make_dir_recursive_absolute(gull_dir)
	DirAccess.make_dir_recursive_absolute(debug_dir)

	# 1. Process Rustic Coastal Wooden Plaque Base -> 480 width proportional
	var plaque_img := _load_and_key(ARTIFACT_DIR + "/" + PLAQUE_RAW)
	var p_bbox := _get_bbox(plaque_img)
	var plaque_crop := plaque_img.get_region(p_bbox)
	var p_target_w := 480
	var p_target_h := maxi(1, int(round(float(p_bbox.size.y) * float(p_target_w) / float(p_bbox.size.x))))
	plaque_crop.resize(p_target_w, p_target_h, Image.INTERPOLATE_LANCZOS)
	plaque_crop.save_png(ui_dir + "/wood_plaque_base.png")
	print("[UI_BAKER] Saved wood_plaque_base.png (", p_target_w, "x", p_target_h, ")")

	# 2. Process Hanging Round Wooden Key Badge -> 128 height proportional
	var badge_img := _load_and_key(ARTIFACT_DIR + "/" + BADGE_RAW)
	var b_bbox := _get_bbox(badge_img)
	var badge_crop := badge_img.get_region(b_bbox)
	var b_target_h := 136
	var b_target_w := maxi(1, int(round(float(b_bbox.size.x) * float(b_target_h) / float(b_bbox.size.y))))
	badge_crop.resize(b_target_w, b_target_h, Image.INTERPOLATE_LANCZOS)
	badge_crop.save_png(ui_dir + "/wood_key_badge.png")
	print("[UI_BAKER] Saved wood_key_badge.png (", b_target_w, "x", b_target_h, ")")

	# 3. Slice 4x3 Grid of 12 Hand-Painted Category Icons -> 96x96 centered PNGs
	var icons_sheet := _load_and_key(ARTIFACT_DIR + "/" + ICONS_RAW)
	var iw := icons_sheet.get_width()
	var ih := icons_sheet.get_height()
	var cell_w := iw / 4
	var cell_h := ih / 3
	var baked_icons: Array[Image] = []
	for idx in range(12):
		var col := idx % 4
		var row := idx / 4
		var sub := icons_sheet.get_region(Rect2i(col * cell_w, row * cell_h, cell_w, cell_h))
		var ib := _get_bbox(sub)
		var icrop := sub.get_region(ib)
		var sc := minf(84.0 / float(maxi(1, ib.size.x)), 84.0 / float(maxi(1, ib.size.y)))
		var nw := maxi(1, int(round(float(ib.size.x) * sc)))
		var nh := maxi(1, int(round(float(ib.size.y) * sc)))
		icrop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		var out_ic := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		_alpha_blit(out_ic, icrop, Vector2i((96 - nw) / 2, (96 - nh) / 2))
		var ikey: String = ICON_KEYS[idx]
		out_ic.save_png("%s/icon_%s.png" % [icon_dir, ikey])
		if ikey == "tavern_0star":
			out_ic.save_png("%s/icon_tavern_3star.png" % icon_dir)
		baked_icons.append(out_ic)
	print("[UI_BAKER] Saved 12 category icons (96x96) to ", icon_dir)

	# 4. Slice 2x2 Grid of 4 Woodcut-Gouache Coastal Seagull Poses -> 160x160 PNGs
	var gull_sheet := _load_and_key(ARTIFACT_DIR + "/" + SEAGULL_RAW)
	var gw := gull_sheet.get_width()
	var gh := gull_sheet.get_height()
	var gcw := gw / 2
	var gch := gh / 2
	var baked_gulls: Array[Image] = []
	for gidx in range(4):
		var gc := gidx % 2
		var gr := gidx / 2
		var gsub := gull_sheet.get_region(Rect2i(gc * gcw, gr * gch, gcw, gch))
		var gb := _get_bbox(gsub)
		var gcrop := gsub.get_region(gb)
		var gkey: String = SEAGULL_KEYS[gidx]
		var max_dim := 116.0 if gkey == "perch" else 144.0
		var gsc := minf(max_dim / float(maxi(1, gb.size.x)), max_dim / float(maxi(1, gb.size.y)))
		var gnw := maxi(1, int(round(float(gb.size.x) * gsc)))
		var gnh := maxi(1, int(round(float(gb.size.y) * gsc)))
		gcrop.resize(gnw, gnh, Image.INTERPOLATE_LANCZOS)
		var out_g := Image.create(160, 160, false, Image.FORMAT_RGBA8)
		if gkey == "perch":
			# Align standing webbed feet to y=148 so perched gulls stand flush on bollards/rocks!
			_alpha_blit(out_g, gcrop, Vector2i((160 - gnw) / 2, 148 - gnh))
		else:
			_alpha_blit(out_g, gcrop, Vector2i((160 - gnw) / 2, (160 - gnh) / 2))
		out_g.save_png("%s/seagull_%s.png" % [gull_dir, gkey])
		baked_gulls.append(out_g)
	print("[UI_BAKER] Saved 4 woodcut coastal seagull sprites (160x160) to ", gull_dir)

	# 5. Export Visual QA Preview Sheet (`debug/signboard_and_seagull_preview.png`)
	var prev := Image.create(960, 620, false, Image.FORMAT_RGBA8)
	prev.fill(Color(0.95, 0.92, 0.86, 1.0))
	_alpha_blit(prev, plaque_crop, Vector2i(50, 32))
	_alpha_blit(prev, baked_icons[0], Vector2i(118, 32 + (p_target_h - 96) / 2))
	_alpha_blit(prev, badge_crop, Vector2i(36, 32 + p_target_h - 32))
	for i in range(12):
		_alpha_blit(prev, baked_icons[i], Vector2i(36 + (i % 6) * 106, 260 + (i / 6) * 108))
	for gi in range(4):
		_alpha_blit(prev, baked_gulls[gi], Vector2i(660 + (gi % 2) * 145, 40 + (gi / 2) * 165))
	prev.save_png(debug_dir + "/signboard_and_seagull_preview.png")
	print("[UI_BAKER] Saved preview sheet res://debug/signboard_and_seagull_preview.png")
	quit(0)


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
