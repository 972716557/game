extends SceneTree

## Processes:
## 1. `npcs/fishing/hero_fish_showoff.png` (640x590, boots grounded at 320,584, body height matched to `idle_down`)
##    + auto-detects raised hands midpoint and prints `SHOWOFF_FISH_POS` in Player2D local units!
## 2. 6 top-down dorsal swimming fish (`props/sea_fish/swim_*.png`, 160x112 with generous S-wave tail margin)
## 3. 2 new side-view caught fish (`props/fish_catch_snapper.png`, `props/fish_catch_puffer.png`)
## Exports visual QA contact sheet `res://debug/swimming_and_showoff_preview.png`.

const ARTIFACT_DIR := "/Users/yuchen/.gemini/antigravity/brain/ec6fbc92-8dae-4e5b-b6fa-30239652e46d"
const SHOWOFF_RAW  := "hero_fish_showoff_1797473793832.jpg"
const SWIM_RAW     := "sea_fish_topdown_grid_v2_1797473839440.jpg"
const EXTRA_RAW    := "caught_fish_extra_pair_1797473813492.jpg"

const SWIM_KEYS := [
	"sardine", "mackerel", "seabass",
	"snapper", "puffer",   "angler"
]


func _init() -> void:
	var theme_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut")
	var fish_pose_dir := theme_dir + "/npcs/fishing"
	var props_dir := theme_dir + "/props"
	var swim_dir := props_dir + "/sea_fish"
	var debug_dir := ProjectSettings.globalize_path("res://debug")
	DirAccess.make_dir_recursive_absolute(fish_pose_dir)
	DirAccess.make_dir_recursive_absolute(swim_dir)
	DirAccess.make_dir_recursive_absolute(debug_dir)

	# 1. Measure reference hood-to-sole height on `npc_protagonist_young_idle_down.png`
	var ref_idle := Image.new()
	ref_idle.load(theme_dir + "/npcs/walk/npc_protagonist_young_idle_down.png")
	ref_idle.convert(Image.FORMAT_RGBA8)
	var ref_info := _measure_center_hood_and_sole(ref_idle)
	var target_body_h := float(ref_info["body_h"])

	# 2. Key & align `hero_fish_showoff.png` onto 640x590 (sole at 320, 584)
	var show_raw := _load_and_key(ARTIFACT_DIR + "/" + SHOWOFF_RAW)
	var s_info := _measure_center_hood_and_sole(show_raw)
	var sc := target_body_h / maxf(100.0, float(s_info["body_h"]))

	var s_bbox := _get_bbox(show_raw)
	var s_crop := show_raw.get_region(s_bbox)
	var nw := maxi(1, int(round(float(s_bbox.size.x) * sc)))
	var nh := maxi(1, int(round(float(s_bbox.size.y) * sc)))
	s_crop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)

	var body_cx_in_crop := (float(s_info["sole_cx"]) - float(s_bbox.position.x)) * sc
	var sole_y_in_crop := (float(s_info["sole_y"]) - float(s_bbox.position.y)) * sc

	var show_canvas := Image.create(640, 590, false, Image.FORMAT_RGBA8)
	var paste_x := int(round(320.0 - body_cx_in_crop))
	var paste_y := int(round(584.0 - sole_y_in_crop))
	_alpha_blit(show_canvas, s_crop, Vector2i(paste_x, paste_y))
	show_canvas.save_png(fish_pose_dir + "/hero_fish_showoff.png")

	# Measure exact raised-hands midpoint (skin-toned pixels above hood_top)
	var hood_y_canvas := paste_y + int(round((float(s_info["hood_top"]) - float(s_bbox.position.y)) * sc))
	var hand_sum := Vector2.ZERO
	var hand_cnt := 0.0
	for y in range(20, maxi(60, hood_y_canvas + 16)):
		for x in range(100, 540):
			# Exclude center hood band (270..370) so we average the left & right raised palms!
			if x > 268 and x < 372:
				continue
			var c := show_canvas.get_pixel(x, y)
			if c.a > 0.6:
				hand_sum += Vector2(float(x), float(y)) * c.a
				hand_cnt += c.a
	var hands_mid := (hand_sum / hand_cnt) if hand_cnt > 0.0 else Vector2(320.0, 145.0)
	var player_scale := 98.0 / 480.0
	var local_hands := Vector2((hands_mid.x - 320.0) * player_scale, (hands_mid.y - 584.0) * player_scale)
	print("[SHOWOFF_BAKER] Saved hero_fish_showoff.png (640x590). hood_y=", hood_y_canvas, " hands_px=", hands_mid, " -> SHOWOFF_FISH_POS=Vector2(%.1f, %.1f)" % [local_hands.x, local_hands.y])

	# 3. Slice 6 Top-Down Dorsal Swimming Fish -> 160x112 padded PNGs (nose at x~142, tail at x~18)
	var swim_sheet := _load_and_key(ARTIFACT_DIR + "/" + SWIM_RAW)
	var sw := swim_sheet.get_width()
	var sh := swim_sheet.get_height()
	var cw := sw / 3
	var ch := sh / 2
	var swim_imgs: Array[Image] = []
	for idx in range(6):
		var col := idx % 3
		var row := idx / 3
		var sub := swim_sheet.get_region(Rect2i(col * cw, row * ch, cw, ch))
		var fb := _get_bbox(sub)
		var fcrop := sub.get_region(fb)
		# Fit inside 128x74 inside 160x112 canvas -> generous 19px top/bottom margin for S-wave tail sweep!
		var fsc := minf(128.0 / float(maxi(1, fb.size.x)), 74.0 / float(maxi(1, fb.size.y)))
		var fnw := maxi(1, int(round(float(fb.size.x) * fsc)))
		var fnh := maxi(1, int(round(float(fb.size.y) * fsc)))
		fcrop.resize(fnw, fnh, Image.INTERPOLATE_LANCZOS)
		var fcanvas := Image.create(160, 112, false, Image.FORMAT_RGBA8)
		_alpha_blit(fcanvas, fcrop, Vector2i((160 - fnw) / 2, (112 - fnh) / 2))
		var skey: String = SWIM_KEYS[idx]
		fcanvas.save_png("%s/swim_%s.png" % [swim_dir, skey])
		swim_imgs.append(fcanvas)
	print("[SHOWOFF_BAKER] Saved 6 top-down swimming fish (160x112) to ", swim_dir)

	# 4. Slice 2 Extra Side-View Caught Fish (`snapper`, `puffer`)
	var extra_sheet := _load_and_key(ARTIFACT_DIR + "/" + EXTRA_RAW)
	var ew := extra_sheet.get_width()
	var eh := extra_sheet.get_height()
	var extra_keys := ["snapper", "puffer"]
	var extra_widths := [126, 118]
	var extra_imgs: Array[Image] = []
	for ei in range(2):
		var esub := extra_sheet.get_region(Rect2i(ei * (ew / 2), 0, ew / 2, eh))
		var eb := _get_bbox(esub)
		var ecrop := esub.get_region(eb)
		var tw: int = extra_widths[ei]
		var esc := float(tw) / float(maxi(1, eb.size.x))
		ecrop.resize(tw, maxi(1, int(round(float(eb.size.y) * esc))), Image.INTERPOLATE_LANCZOS)
		var eout := "%s/fish_catch_%s.png" % [props_dir, extra_keys[ei]]
		ecrop.save_png(eout)
		extra_imgs.append(ecrop)
		print("[SHOWOFF_BAKER] Saved ", eout, " (", ecrop.get_width(), "x", ecrop.get_height(), ")")

	# 5. Export QA Preview Sheet (`debug/swimming_and_showoff_preview.png`)
	var prev := Image.create(1120, 620, false, Image.FORMAT_RGBA8)
	prev.fill(Color(0.92, 0.89, 0.82, 1.0))
	_alpha_blit(prev, show_canvas, Vector2i(0, 15))
	# Composite Coral Snapper held aloft right at `hands_mid` to visually verify hand placement!
	var snap_demo := extra_imgs[0].duplicate() as Image
	snap_demo.resize(int(snap_demo.get_width() * 1.9), int(snap_demo.get_height() * 1.9), Image.INTERPOLATE_LANCZOS)
	_alpha_blit(prev, snap_demo, Vector2i(int(hands_mid.x) - snap_demo.get_width() / 2, 15 + int(hands_mid.y) - snap_demo.get_height() / 2 - 14))

	# Teal water swatch on right half to preview top-down swimming fish
	for wy in range(30, 390):
		for wx in range(560, 1090):
			prev.set_pixel(wx, wy, Color(0.18, 0.36, 0.39, 1.0))
	for si in range(6):
		_alpha_blit(prev, swim_imgs[si], Vector2i(570 + (si % 3) * 170, 55 + (si / 3) * 165))
	_alpha_blit(prev, extra_imgs[0], Vector2i(600, 445))
	_alpha_blit(prev, extra_imgs[1], Vector2i(800, 445))
	prev.save_png(debug_dir + "/swimming_and_showoff_preview.png")
	print("[SHOWOFF_BAKER] Saved preview res://debug/swimming_and_showoff_preview.png")
	quit(0)


func _measure_center_hood_and_sole(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var sole_y := 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.45 and y > sole_y:
				sole_y = y

	var sole_x0 := w; var sole_x1 := 0
	for y in range(maxi(0, sole_y - 45), sole_y + 1):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.45:
				if x < sole_x0: sole_x0 = x
				if x > sole_x1: sole_x1 = x
	var sole_cx := float(sole_x0 + sole_x1) * 0.5 if sole_x1 >= sole_x0 else float(w) * 0.5

	# Scan ONLY near center X (`abs(x - sole_cx) < w * 0.08`) to find top of yellow hood without hitting raised cuffs!
	var band := int(float(w) * 0.08)
	var cx_i := int(round(sole_cx))
	var hood_top := h
	for y in range(h):
		for x in range(maxi(0, cx_i - band), mini(w, cx_i + band)):
			var c := img.get_pixel(x, y)
			if c.a > 0.45 and c.r > 0.62 and c.g > 0.45 and (c.r - c.b) > 0.24:
				if y < hood_top:
					hood_top = y
	return {
		"hood_top": hood_top,
		"sole_y": sole_y,
		"body_h": maxi(80, sole_y - hood_top),
		"sole_cx": sole_cx
	}


func _load_and_key(path: String) -> Image:
	var img := Image.new()
	if img.load(path) != OK:
		push_error("Failed to load " + path)
		quit(1)
		return img
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var excess := minf(c.r, c.b) - c.g
			var mdist := Vector2(c.r - 1.0, c.b - 1.0).length() + c.g * 1.35
			if excess > 0.28 or mdist < 0.42:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif excess > 0.035:
				var a := clampf((0.28 - excess) / (0.28 - 0.035), 0.0, 1.0)
				var bg_w := 1.0 - a
				var nr := clampf((c.r - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.14)
				var nb := clampf((c.b - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.08)
				var ng := clampf(c.g / maxf(a, 0.28), 0.06, 0.90)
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
