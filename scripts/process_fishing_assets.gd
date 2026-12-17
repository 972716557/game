extends SceneTree

## Processes the 3 woodcut-gouache Protagonist Fishing Action Poses + 3 Caught Harbor Fish:
## - Matches exact hood-to-boot body scale & horizontal body center (x=320, feet_y=584) on a 640x590 canvas
##   so switching between `idle_down` (320x590) and `fish_cast/wait/pull` (640x590) has ZERO size/position jump
##   and flipping (`flip_h`) keeps the boots dead-centered on `(0, 0)`!
## - Automatically locates the exact rod-tip pixel in each pose and prints local `Player2D` rod-tip offsets.
## - Splits `caught_fish_trio` into `fish_catch_sardine.png`, `fish_catch_mackerel.png`, `fish_catch_seabass.png`.

const ARTIFACT_DIR := "/Users/yuchen/.gemini/antigravity/brain/ec6fbc92-8dae-4e5b-b6fa-30239652e46d"

const POSES := [
	{"key": "cast", "raw": "hero_fish_cast_1797464912187.jpg"},
	{"key": "wait", "raw": "hero_fish_wait_1797464933878.jpg"},
	{"key": "pull", "raw": "hero_fish_pull_1797464957248.jpg"}
]
const FISH_RAW := "caught_fish_trio_1797464979776.jpg"


func _init() -> void:
	var theme_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut")
	var fish_pose_dir := theme_dir + "/npcs/fishing"
	var props_dir := theme_dir + "/props"
	var debug_dir := ProjectSettings.globalize_path("res://debug")
	DirAccess.make_dir_recursive_absolute(fish_pose_dir)
	DirAccess.make_dir_recursive_absolute(props_dir)
	DirAccess.make_dir_recursive_absolute(debug_dir)

	# 1. Measure reference body height (yellow hood top -> boot sole) on npc_protagonist_young_idle_down.png
	var ref_idle := Image.new()
	ref_idle.load(theme_dir + "/npcs/walk/npc_protagonist_young_idle_down.png")
	ref_idle.convert(Image.FORMAT_RGBA8)
	var ref_info := _measure_yellow_hood_body(ref_idle)
	var target_body_h: float = float(ref_info["body_h"])
	print("[FISH_PROC] Reference protagonist body_h (hood->sole) = ", target_body_h, " px")

	var preview := Image.create(640 * 2, 590 * 2, false, Image.FORMAT_RGBA8)
	preview.fill(Color(0.87, 0.84, 0.77, 1.0))
	_alpha_blit(preview, ref_idle, Vector2i(160, 0))

	var player_scale := 98.0 / 480.0
	for i in range(POSES.size()):
		var p: Dictionary = POSES[i]
		var key: String = p["key"]
		var raw := Image.new()
		if raw.load(ARTIFACT_DIR + "/" + str(p["raw"])) != OK:
			push_error("Failed to load " + str(p["raw"]))
			quit(1)
			return
		raw.convert(Image.FORMAT_RGBA8)
		var keyed := _chroma_key_magenta(raw)
		var info := _measure_yellow_hood_body(keyed)
		var cur_body_h := maxf(100.0, float(info["body_h"]))
		var sc := target_body_h / cur_body_h
		# Pull pose leans back ~18 deg so vertical hood-to-sole foreshortens ~6%; boost slightly to keep identical head size!
		if key == "pull":
			sc *= 1.055
		elif key == "cast":
			sc *= 1.025

		var bbox := _get_bbox_filtered(keyed)
		var crop := keyed.get_region(bbox)
		var nw := maxi(1, int(round(float(bbox.size.x) * sc)))
		var nh := maxi(1, int(round(float(bbox.size.y) * sc)))
		crop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)

		var body_cx_in_crop := (float(info["sole_cx"]) - float(bbox.position.x)) * sc
		var sole_y_in_crop := (float(info["sole_y"]) - float(bbox.position.y)) * sc

		var canvas := Image.create(640, 590, false, Image.FORMAT_RGBA8)
		var paste_x := int(round(320.0 - body_cx_in_crop))
		var paste_y := int(round(584.0 - sole_y_in_crop))
		# Ensure the rod tip on the right never clips off x=638
		if paste_x + nw > 634:
			var shrink := float(634 - paste_x) / float(nw)
			if shrink < 1.0 and shrink > 0.75:
				nw = int(round(float(nw) * shrink))
				nh = int(round(float(nh) * shrink))
				crop = keyed.get_region(bbox)
				crop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
				body_cx_in_crop *= shrink
				sole_y_in_crop *= shrink
				paste_x = int(round(320.0 - body_cx_in_crop))
				paste_y = int(round(584.0 - sole_y_in_crop))

		_alpha_blit(canvas, crop, Vector2i(paste_x, paste_y))
		var out_file := "%s/hero_fish_%s.png" % [fish_pose_dir, key]
		canvas.save_png(out_file)

		# Locate exact rod-tip pixel (rightmost opaque pixel in upper-right rod quadrant x > 360, y < 440)
		var tip_px := Vector2i(480, 160)
		var best_tip_score := -99999
		for y in range(440):
			for x in range(350, 640):
				if canvas.get_pixel(x, y).a > 0.35:
					var score := x * 3 - y
					if score > best_tip_score:
						best_tip_score = score
						tip_px = Vector2i(x, y)

		var local_tip := Vector2((float(tip_px.x) - 320.0) * player_scale, (float(tip_px.y) - 584.0) * player_scale)
		print("[FISH_PROC] Pose '%s': tip_px=%s -> Player2D local_tip=Vector2(%.1f, %.1f)" % [key, str(tip_px), local_tip.x, local_tip.y])

		var px_slot := Vector2i(((i + 1) % 2) * 640, ((i + 1) / 2) * 590)
		_alpha_blit(preview, canvas, px_slot)
		# Draw red crosshair on preview at detected rod tip for visual verification!
		for d in range(-6, 7):
			var cx := clampi(px_slot.x + tip_px.x + d, 0, preview.get_width() - 1)
			var cy := clampi(px_slot.y + tip_px.y, 0, preview.get_height() - 1)
			preview.set_pixel(cx, cy, Color(0.95, 0.15, 0.15, 1.0))
			var cx2 := clampi(px_slot.x + tip_px.x, 0, preview.get_width() - 1)
			var cy2 := clampi(px_slot.y + tip_px.y + d, 0, preview.get_height() - 1)
			preview.set_pixel(cx2, cy2, Color(0.95, 0.15, 0.15, 1.0))

	# 2. Split caught_fish_trio into 3 individual halo-free fish PNGs
	var trio_raw := Image.new()
	if trio_raw.load(ARTIFACT_DIR + "/" + FISH_RAW) != OK:
		push_error("Failed to load " + FISH_RAW)
		quit(1)
		return
	trio_raw.convert(Image.FORMAT_RGBA8)
	var trio_keyed := _chroma_key_magenta(trio_raw)
	var tw := trio_keyed.get_width()
	var th := trio_keyed.get_height()

	var col_has := PackedByteArray(); col_has.resize(tw); col_has.fill(0)
	for x in range(tw):
		for y in range(th):
			if trio_keyed.get_pixel(x, y).a > 0.25:
				col_has[x] = 1
				break

	var spans: Array[Vector2i] = []
	var in_span := false
	var s0 := 0
	for x in range(tw):
		if col_has[x] == 1 and not in_span:
			in_span = true
			s0 = x
		elif col_has[x] == 0 and in_span:
			in_span = false
			if x - s0 > 30:
				spans.append(Vector2i(s0, x - 1))
	if in_span and tw - s0 > 30:
		spans.append(Vector2i(s0, tw - 1))

	var fish_names := ["sardine", "mackerel", "seabass"]
	for fi in range(mini(3, spans.size())):
		var sp := spans[fi]
		var sub := trio_keyed.get_region(Rect2i(sp.x, 0, sp.y - sp.x + 1, th))
		var fbbox := _get_bbox_filtered(sub)
		var fcrop := sub.get_region(fbbox)
		var target_fw := 96 + fi * 18 # sardine=96, mackerel=114, seabass=132
		var fsc := float(target_fw) / float(maxi(1, fcrop.get_width()))
		fcrop.resize(target_fw, maxi(1, int(round(float(fcrop.get_height()) * fsc))), Image.INTERPOLATE_LANCZOS)
		var fout := "%s/fish_catch_%s.png" % [props_dir, fish_names[fi]]
		fcrop.save_png(fout)
		_alpha_blit(preview, fcrop, Vector2i(36 + fi * 150, 460))
		print("[FISH_PROC] Saved caught fish sprite: ", fout, " (", fcrop.get_width(), "x", fcrop.get_height(), ")")

	preview.save_png(debug_dir + "/fishing_assets_preview.png")
	print("[FISH_PROC] Saved preview: ", debug_dir + "/fishing_assets_preview.png")
	quit(0)


func _chroma_key_magenta(raw: Image) -> Image:
	var src := raw.duplicate() as Image
	var w := src.get_width()
	var h := src.get_height()
	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			var excess := minf(c.r, c.b) - c.g
			var mdist := Vector2(c.r - 1.0, c.b - 1.0).length() + c.g * 1.35
			if excess > 0.30 or mdist < 0.42:
				src.set_pixel(x, y, Color(0, 0, 0, 0))
			elif excess > 0.04:
				var a := clampf((0.30 - excess) / (0.30 - 0.04), 0.0, 1.0)
				var bg_w := 1.0 - a
				var nr := clampf((c.r - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.08)
				var nb := clampf((c.b - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.08)
				var ng := clampf(c.g / maxf(a, 0.28), 0.06, 0.88)
				src.set_pixel(x, y, Color(nr, ng, nb, a * a))
	return src


## Measures top of yellow oilskin hood -> bottom of rubber boot soles & horizontal midpoint of boots!
func _measure_yellow_hood_body(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var hood_top := h
	var sole_y := 0
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a > 0.45:
				if y > sole_y:
					sole_y = y
				# Detect warm yellow raincoat hood pixels (high R & G, lower B) to ignore the high wooden fishing rod!
				if c.r > 0.62 and c.g > 0.45 and (c.r - c.b) > 0.24 and y < hood_top:
					hood_top = y

	var sole_x0 := w; var sole_x1 := 0
	for y in range(maxi(0, sole_y - 40), sole_y + 1):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.45:
				if x < sole_x0: sole_x0 = x
				if x > sole_x1: sole_x1 = x
	var sole_cx := float(sole_x0 + sole_x1) * 0.5 if sole_x1 >= sole_x0 else float(w) * 0.5
	return {
		"hood_top": hood_top,
		"sole_y": sole_y,
		"body_h": maxi(80, sole_y - hood_top),
		"sole_cx": sole_cx
	}


func _get_bbox_filtered(img: Image) -> Rect2i:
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
	return Rect2i(maxi(0, x0 - 2), maxi(0, y0 - 2), mini(w - x0 + 2, x1 - x0 + 5), mini(h - y0 + 2, y1 - y0 + 5))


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
