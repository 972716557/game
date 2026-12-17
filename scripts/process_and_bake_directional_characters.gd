extends SceneTree

## End-to-End Multi-Directional Character & Shiba Processor + Biomechanical Walk Baker:
## 1. Extracts clean halo-free alpha cutouts from #FF00FF chroma-magenta back-view & Shiba JPGs.
## 2. Normalizes ALL 9 humanoid characters (Protagonist + 8 NPCs) so BOTH `idle_down` and `idle_up`
##    stand on a unified 320x590 canvas with feet baseline at y=584 and canonical facing = RIGHT (+X).
## 3. Normalizes woodcut-gouache Shiba Inu (`idle_down` & `idle_up`) on 320x320 canvas (paws at y=308, facing RIGHT +X).
## 4. Bakes biomechanically accurate 4-frame `walk_down_0..3` (forward +X swing in air, backward -X push on ground)
##    AND 4-frame `walk_up_0..3` (northward heel-lift & away-stride) for all 9 characters + 4-frame quadruped trot for Shiba!
## 5. Exports `res://debug/directional_walk_down_preview.png` and `res://debug/directional_walk_up_preview.png`.

const ARTIFACT_DIR := "/Users/yuchen/.gemini/antigravity/brain/ec6fbc92-8dae-4e5b-b6fa-30239652e46d"

const HUMANOIDS := [
	{"id": "protagonist_young", "front_faces_left": true,  "back_raw": "protagonist_young_back_1797463088166.jpg"},
	{"id": "programmer",        "front_faces_left": false, "back_raw": "npc_programmer_back_1797463104654.jpg"},
	{"id": "noodle_boss",       "front_faces_left": false, "back_raw": "npc_noodle_boss_back_1797463125309.jpg"},
	{"id": "florist",           "front_faces_left": true,  "back_raw": "npc_florist_back_1797463156691.jpg"},
	{"id": "michelin_critic",   "front_faces_left": true,  "back_raw": "npc_michelin_critic_back_v2_1797463252468.jpg"},
	{"id": "doctor",            "front_faces_left": false, "back_raw": "npc_doctor_back_1797463280466.jpg"},
	{"id": "fishmonger",        "front_faces_left": false, "back_raw": "npc_fishmonger_back_1797463312431.jpg"},
	{"id": "captain",           "front_faces_left": false, "back_raw": "npc_captain_back_1797463270900.jpg"},
	{"id": "artist",            "front_faces_left": false, "back_raw": "npc_artist_back_1797463298391.jpg"}
]

const SHIBA_RAW_FRONT := "black_shiba_front_v3_1797467700850.jpg"
const SHIBA_RAW_BACK  := "black_shiba_back_1797467725132.jpg"
const SHIBA_RAW_SLEEP := "black_shiba_sleep_1797467735410.jpg"


func _init() -> void:
	var theme_npc_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut/npcs")
	var walk_dir := theme_npc_dir + "/walk"
	var debug_dir := ProjectSettings.globalize_path("res://debug")
	DirAccess.make_dir_recursive_absolute(walk_dir)
	DirAccess.make_dir_recursive_absolute(debug_dir)

	var pw := 160
	var ph := 280
	var rows_total := HUMANOIDS.size() + 1 # +1 for Shiba
	var prev_down := Image.create(4 * pw, rows_total * ph, false, Image.FORMAT_RGBA8)
	var prev_up   := Image.create(4 * pw, rows_total * ph, false, Image.FORMAT_RGBA8)
	prev_down.fill(Color(0.88, 0.85, 0.78, 1.0))
	prev_up.fill(Color(0.84, 0.86, 0.82, 1.0))

	for i in range(HUMANOIDS.size()):
		var cfg: Dictionary = HUMANOIDS[i]
		var cid: String = cfg["id"]

		# 1. Load & canonicalize FRONT sprite to face RIGHT (+X) on 320x590 (feet at y=584)
		var front_src := Image.new()
		var front_path := "%s/npc_%s.png" % [theme_npc_dir, cid]
		if front_src.load(front_path) != OK:
			push_error("Failed to load front PNG: " + front_path)
			quit(1)
			return
		front_src.convert(Image.FORMAT_RGBA8)
		if bool(cfg["front_faces_left"]):
			front_src.flip_x()

		var front_bbox := _get_alpha_bbox(front_src)
		var target_char_h := maxi(380, front_bbox.size.y)
		# Rod on protagonist extends high above hood; match body height cleanly for back view!
		if cid == "protagonist_young":
			target_char_h = front_bbox.size.y

		var front_idle_path := "%s/npc_%s_idle_down.png" % [walk_dir, cid]
		front_src.save_png(front_idle_path)

		# 2. Chroma-key & normalize BACK sprite onto 320x590 (feet at y=584, matching target_char_h!)
		var back_raw_img := Image.new()
		var back_raw_path := ARTIFACT_DIR + "/" + str(cfg["back_raw"])
		if back_raw_img.load(back_raw_path) != OK:
			push_error("Failed to load back raw JPG: " + back_raw_path)
			quit(1)
			return
		back_raw_img.convert(Image.FORMAT_RGBA8)
		var back_src := _key_and_fit_canvas(back_raw_img, 320, 590, 584, target_char_h, 304)
		var back_idle_path := "%s/npc_%s_idle_up.png" % [walk_dir, cid]
		back_src.save_png(back_idle_path)
		back_src.save_png("%s/npc_%s_back.png" % [theme_npc_dir, cid])

		# 3. Bake 4-frame biomechanically forward WALK_DOWN (+X) & WALK_UP (northward heel-lift +X)
		var down_frames := _bake_humanoid_walk(front_src, false)
		var up_frames   := _bake_humanoid_walk(back_src, true)

		for fi in range(4):
			down_frames[fi].save_png("%s/npc_%s_walk_down_%d.png" % [walk_dir, cid, fi])
			# Keep legacy walk_0..3 alias pointing to canonical walk_down_0..3
			down_frames[fi].save_png("%s/npc_%s_walk_%d.png" % [walk_dir, cid, fi])
			up_frames[fi].save_png("%s/npc_%s_walk_up_%d.png" % [walk_dir, cid, fi])

			var td := down_frames[fi].duplicate() as Image
			td.resize(pw, ph, Image.INTERPOLATE_BILINEAR)
			_alpha_blit(prev_down, td, Vector2i(fi * pw, i * ph))

			var tu := up_frames[fi].duplicate() as Image
			tu.resize(pw, ph, Image.INTERPOLATE_BILINEAR)
			_alpha_blit(prev_up, tu, Vector2i(fi * pw, i * ph))

		print("[DIR_BAKER] Processed front + back 8-frame directional walk for: ", cid)

	# 4. Process Woodcut-Gouache Shiba Inu Companion (front + back 4-frame trot on 320x320, paws at y=308)
	var shiba_f_raw := Image.new()
	var shiba_b_raw := Image.new()
	if shiba_f_raw.load(ARTIFACT_DIR + "/" + SHIBA_RAW_FRONT) != OK or shiba_b_raw.load(ARTIFACT_DIR + "/" + SHIBA_RAW_BACK) != OK:
		push_error("Failed to load Shiba raw JPGs")
		quit(1)
		return
	shiba_f_raw.convert(Image.FORMAT_RGBA8)
	shiba_b_raw.convert(Image.FORMAT_RGBA8)

	var shiba_down_idle := _key_and_fit_canvas(shiba_f_raw, 320, 320, 308, 248, 288)
	var shiba_up_idle   := _key_and_fit_canvas(shiba_b_raw, 320, 320, 308, 248, 288)
	_enrich_black_shiba_coat(shiba_down_idle)
	_enrich_black_shiba_coat(shiba_up_idle)
	shiba_down_idle.save_png("%s/shiba_idle_down.png" % walk_dir)
	shiba_up_idle.save_png("%s/shiba_idle_up.png" % walk_dir)

	var shiba_down_frames := _bake_quadruped_trot(shiba_down_idle, false)
	var shiba_up_frames   := _bake_quadruped_trot(shiba_up_idle, true)
	var shiba_row := HUMANOIDS.size()
	for fi in range(4):
		shiba_down_frames[fi].save_png("%s/shiba_walk_down_%d.png" % [walk_dir, fi])
		shiba_up_frames[fi].save_png("%s/shiba_walk_up_%d.png" % [walk_dir, fi])

		var s_td := shiba_down_frames[fi].duplicate() as Image
		s_td.resize(pw, pw, Image.INTERPOLATE_BILINEAR)
		_alpha_blit(prev_down, s_td, Vector2i(fi * pw, shiba_row * ph + (ph - pw) / 2))

		var s_tu := shiba_up_frames[fi].duplicate() as Image
		s_tu.resize(pw, pw, Image.INTERPOLATE_BILINEAR)
		_alpha_blit(prev_up, s_tu, Vector2i(fi * pw, shiba_row * ph + (ph - pw) / 2))

	print("[DIR_BAKER] Processed Black Shiba woodcut-gouache front + back 8-frame trot!")

	# 5. Process Woodcut-Gouache Black Shiba 4-frame gentle breathing sleep animation (280x584 centered)
	var shiba_s_raw := Image.new()
	if shiba_s_raw.load(ARTIFACT_DIR + "/" + SHIBA_RAW_SLEEP) == OK:
		shiba_s_raw.convert(Image.FORMAT_RGBA8)
		var sleep_base := _key_and_fit_canvas(shiba_s_raw, 280, 584, 362, 146, 224)
		_enrich_black_shiba_coat(sleep_base)
		var legacy_sleep_dir := ProjectSettings.globalize_path("res://assets/sprites/sleep")
		DirAccess.make_dir_recursive_absolute(legacy_sleep_dir)
		var breath_scales := [1.0, 1.028, 1.0, 0.982]
		for sfi in range(4):
			var bs: float = breath_scales[sfi]
			var s_frame := _deform_upper_body(sleep_base, Vector2(140.0, 355.0), 210.0, 362.0, (1.0 - bs) * 36.0, 0.0, 0.0, 0.0)
			s_frame.save_png("%s/shiba_sleep_%d.png" % [walk_dir, sfi])
			s_frame.save_png("%s/shiba_sleep_%d.png" % [legacy_sleep_dir, sfi])
		print("[DIR_BAKER] Processed Black Shiba 4-frame sleeping sprites!")

	prev_down.save_png(debug_dir + "/directional_walk_down_preview.png")
	prev_up.save_png(debug_dir + "/directional_walk_up_preview.png")
	print("[DIR_BAKER] Exported directional QA sheets to res://debug/")
	quit(0)


## Deepens low-saturation mid-dark charcoal fur so the Black Shiba reads rich matte black even at 34px scale,
## while preserving crisp #191615 ink lines, coral-red kerchief, warm tan eyebrow pips, and ivory urajiro!
func _enrich_black_shiba_coat(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a < 0.05:
				continue
			if c.s < 0.34 and c.v < 0.48:
				var mult := 0.76
				img.set_pixel(x, y, Color(c.r * mult, c.g * mult * 0.98, c.b * mult * 0.98, c.a))


func _get_alpha_bbox(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := w; var y0 := h; var x1 := 0; var y1 := 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.08:
				if x < x0: x0 = x
				if x > x1: x1 = x
				if y < y0: y0 = y
				if y > y1: y1 = y
	if x1 < x0 or y1 < y0:
		return Rect2i(0, 0, w, h)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


## Clean #FF00FF chroma-key + purple-fringe despill + feet-aligned canvas fit
func _key_and_fit_canvas(raw: Image, out_w: int, out_h: int, feet_y: int, target_h: int, max_w: int) -> Image:
	var src := raw.duplicate() as Image
	var w := src.get_width()
	var h := src.get_height()

	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			var excess := minf(c.r, c.b) - c.g
			# Handle JPEG #FF00FF compression artifacts cleanly
			var magenta_dist := Vector2(c.r - 1.0, c.b - 1.0).length() + c.g * 1.35
			if excess > 0.30 or magenta_dist < 0.42:
				src.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			elif excess > 0.04:
				var a := clampf((0.30 - excess) / (0.30 - 0.04), 0.0, 1.0)
				var bg_w := 1.0 - a
				var nr := clampf((c.r - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.08)
				var nb := clampf((c.b - bg_w * 0.96) / maxf(a, 0.10), 0.06, c.g + 0.08)
				var ng := clampf(c.g / maxf(a, 0.28), 0.06, 0.88)
				src.set_pixel(x, y, Color(nr, ng, nb, a * a))

	# Remove isolated 1-2px JPEG border speckles before computing bounding box
	var bbox := _get_alpha_bbox_filtered(src)
	var cropped := src.get_region(bbox)
	var sc := float(target_h) / float(maxi(1, bbox.size.y))
	if float(bbox.size.x) * sc > float(max_w):
		sc = float(max_w) / float(maxi(1, bbox.size.x))

	var nw := maxi(1, int(round(float(bbox.size.x) * sc)))
	var nh := maxi(1, int(round(float(bbox.size.y) * sc)))
	cropped.resize(nw, nh, Image.INTERPOLATE_LANCZOS)

	var canvas := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	var paste_x := (out_w - nw) / 2
	var paste_y := feet_y - nh
	_alpha_blit(canvas, cropped, Vector2i(paste_x, paste_y))
	return canvas


func _get_alpha_bbox_filtered(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := w; var y0 := h; var x1 := 0; var y1 := 0
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			if img.get_pixel(x, y).a > 0.35:
				# Require at least 2 opaque neighbors to ignore single JPEG dust pixels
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


## Bakes 4-frame humanoid walk cycle assuming canonical sprite faces RIGHT (+X):
## - is_back_view=false: Forward +X stride (planted foot moves +14 -> +1 -> -13; lifted foot swings -13 -> +3 -> +14 at dy=-21!)
## - is_back_view=true:  Northward away-stride (alternating boots kick heel HIGH dy=-22 as character walks away up-right!)
func _bake_humanoid_walk(src: Image, is_back_view: bool) -> Array[Image]:
	var w := src.get_width()
	var h := src.get_height()
	var bbox := _get_alpha_bbox(src)
	var top_y := bbox.position.y
	var bot_y := bbox.position.y + bbox.size.y - 1

	var sole_y0 := maxi(top_y, bot_y - 34)
	var col_hits := PackedInt32Array(); col_hits.resize(w)
	for y in range(sole_y0, bot_y + 1):
		for x in range(w):
			if src.get_pixel(x, y).a > 0.20:
				col_hits[x] += 1

	var sole_min_x := w; var sole_max_x := 0
	for x in range(w):
		if col_hits[x] > 2:
			if x < sole_min_x: sole_min_x = x
			if x > sole_max_x: sole_max_x = x
	var sole_mid := int((sole_min_x + sole_max_x) * 0.5) if sole_max_x > sole_min_x else (w / 2)

	var split_x := sole_mid
	var best_score := 999999
	for x in range(maxi(20, sole_mid - 36), mini(w - 20, sole_mid + 37)):
		var score := col_hits[x] * 100 + absi(x - sole_mid)
		if score < best_score:
			best_score = score
			split_x = x

	var l_x0 := split_x; var l_x1 := 0
	for x in range(0, split_x):
		if col_hits[x] > 2:
			if x < l_x0: l_x0 = x
			if x > l_x1: l_x1 = x

	var r_x0 := w; var r_x1 := split_x
	for x in range(split_x, w):
		if col_hits[x] > 2:
			if x < r_x0: r_x0 = x
			if x > r_x1: r_x1 = x

	var l_base_w := maxi(28, l_x1 - l_x0 + 1)
	var r_base_w := maxi(28, r_x1 - r_x0 + 1)
	var max_leg_h := clampi(int(float(bot_y - top_y) * 0.25), 88, 128)
	var min_leg_top := bot_y - max_leg_h

	var row_split := PackedInt32Array(); row_split.resize(h)
	var cur_split := split_x
	for y in range(bot_y, -1, -1):
		var best_x := cur_split
		var best_a := 999.0
		for x in range(maxi(16, cur_split - 15), mini(w - 16, cur_split + 16)):
			var a_score := src.get_pixel(x, y).a * 10.0 + float(absi(x - cur_split)) * 0.05
			if a_score < best_a:
				best_a = a_score
				best_x = x
		cur_split = best_x
		row_split[y] = cur_split

	var l_top_y := bot_y - 68
	for y in range(bot_y - 28, min_leg_top - 1, -1):
		var rsx := row_split[y]
		var rx0 := w; var rx1 := 0
		for x in range(maxi(0, l_x0 - 14), rsx):
			if src.get_pixel(x, y).a > 0.20:
				if x < rx0: rx0 = x
				if x > rx1: rx1 = x
		var rw := (rx1 - rx0 + 1) if rx1 >= rx0 else 0
		var gap_closed := src.get_pixel(rsx, y).a > 0.18
		# Only stop early for huge wide side-props (fish basket / brass scale > 1.65x boot width);
		# never stop on boot cuffs/laces while a clean transparent gap still separates the two legs!
		if rw > int(float(l_base_w) * 1.65) or (gap_closed and y < bot_y - 56):
			l_top_y = y + 2
			break
		l_top_y = y

	var r_top_y := bot_y - 68
	for y in range(bot_y - 28, min_leg_top - 1, -1):
		var rsx := row_split[y]
		var rx0 := w; var rx1 := 0
		for x in range(rsx, mini(w, r_x1 + 18)):
			if src.get_pixel(x, y).a > 0.20:
				if x < rx0: rx0 = x
				if x > rx1: rx1 = x
		var rw := (rx1 - rx0 + 1) if rx1 >= rx0 else 0
		var gap_closed := src.get_pixel(rsx, y).a > 0.18
		if rw > int(float(r_base_w) * 1.65) or (gap_closed and y < bot_y - 56):
			r_top_y = y + 2
			break
		r_top_y = y

	var upper := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var left_leg := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var right_leg := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var l_search_x0 := maxi(0, l_x0 - 14)
	var r_search_x1 := mini(w - 1, r_x1 + 14)
	var min_top := mini(l_top_y, r_top_y)

	# 2-Point Connected-Component BFS Flood-Fill from outer left boot sole & outer right boot sole:
	# Cannot jump across transparent air gap -> 0.0px chance of ever nicking the opposite boot!
	var owner_map := PackedByteArray(); owner_map.resize(w * h); owner_map.fill(0) # 1=left, 2=right
	var bfs_q: Array[Vector2i] = []
	for sx in range(sole_min_x, mini(w, sole_min_x + 24)):
		for sy in range(maxi(min_top, bot_y - 18), bot_y + 1):
			if src.get_pixel(sx, sy).a > 0.40:
				owner_map[sy * w + sx] = 1
				bfs_q.append(Vector2i(sx, sy))
	for sx in range(maxi(0, sole_max_x - 24), sole_max_x + 1):
		for sy in range(maxi(min_top, bot_y - 18), bot_y + 1):
			if src.get_pixel(sx, sy).a > 0.40 and owner_map[sy * w + sx] == 0:
				owner_map[sy * w + sx] = 2
				bfs_q.append(Vector2i(sx, sy))

	var q_head := 0
	while q_head < bfs_q.size():
		var cur := bfs_q[q_head]
		q_head += 1
		var tag := owner_map[cur.y * w + cur.x]
		var top_lim := l_top_y if tag == 1 else r_top_y
		for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cur.x + off.x
			var ny: int = cur.y + off.y
			if nx < l_search_x0 or nx > r_search_x1 or ny < top_lim or ny >= h:
				continue
			var nidx := ny * w + nx
			if owner_map[nidx] == 0 and src.get_pixel(nx, ny).a > 0.32:
				owner_map[nidx] = tag
				bfs_q.append(Vector2i(nx, ny))

	# Dilate 1px into soft anti-aliased outline fringes (0.01 < a <= 0.32) without crossing boots
	var fringe_copy := owner_map.duplicate()
	for fy in range(min_top, h):
		for fx in range(l_search_x0, r_search_x1 + 1):
			var fidx := fy * w + fx
			if owner_map[fidx] == 0 and src.get_pixel(fx, fy).a > 0.008:
				for off2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx2: int = clampi(fx + off2.x, 0, w - 1)
					var ny2: int = clampi(fy + off2.y, 0, h - 1)
					var ntag := owner_map[ny2 * w + nx2]
					if ntag != 0:
						fringe_copy[fidx] = ntag
						break
	owner_map = fringe_copy

	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			if c.a <= 0.005:
				continue
			var tag := owner_map[y * w + x]
			if tag == 1:
				left_leg.set_pixel(x, y, c)
			elif tag == 2:
				right_leg.set_pixel(x, y, c)
			else:
				upper.set_pixel(x, y, c)

	_extrude_leg_hip_tuck(left_leg, l_top_y, l_search_x0, row_split[clampi(l_top_y, 0, h - 1)], 18)
	_extrude_leg_hip_tuck(right_leg, r_top_y, row_split[clampi(r_top_y, 0, h - 1)], r_search_x1, 18)

	var l_pivot := Vector2(float(l_x0 + l_x1) * 0.5, float(l_top_y - 4))
	var r_pivot := Vector2(float(r_x0 + r_x1) * 0.5, float(r_top_y - 4))
	var torso_pivot := Vector2(float(bbox.position.x + bbox.size.x * 0.5), float(top_y + bot_y) * 0.52)

	# [l_dx, l_dy, l_deg, r_dx, r_dy, r_deg, left_in_front, body_dy, body_deg, arm_swing, hem_sway]
	var poses: Array
	if not is_back_view:
		# Verified +X forward biomechanics:
		# Lifted foot (-21px Y) ALWAYS swings forward (-13 -> +3 -> +14),
		# Planted foot (0px Y) ALWAYS pushes backward (+14 -> +1 -> -13), torso leans gently forward (+1..+2 deg)!
		poses = [
			[-13.0, -7.0,  18.0,   14.0, -1.0, -17.0,  false,  4.5,  2.0,  6.5,  4.5],
			[  3.0,-21.0,  -9.0,    1.0,  0.0,   1.5,  true,  -5.0,  0.8,  1.2,  1.0],
			[ 15.0, -1.0, -16.0,  -13.0, -8.0,  19.0,  true,   4.5,  1.8, -6.5, -4.5],
			[  1.0,  0.0,   2.0,    3.0,-21.0,  -9.0,  false, -5.0,  0.8, -1.2, -1.0]
		]
	else:
		# Verified Northward/Up-Right Back-View gait:
		# Alternating boots kick heels HIGH UP (-23px Y) into northward depth while backpack/coat sways naturally!
		poses = [
			[ -7.0, -2.0,   9.0,    8.0, -6.0, -10.0,  true,   4.0,  1.5,  5.8,  3.5],
			[  2.0,-23.0,  -6.0,    1.0,  0.0,   1.0,  false, -5.0,  0.6,  1.0,  0.8],
			[  8.0, -6.0,  -9.0,   -7.0, -2.0,  10.0,  false,  4.0, -1.0, -5.8, -3.5],
			[ -1.0,  0.0,   1.0,    2.0,-23.0,  -6.0,  true,  -5.0,  0.6, -1.0, -0.8]
		]

	var out_frames: Array[Image] = []
	for pi in range(4):
		var p: Array = poses[pi]
		var canvas := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var l_warped := _transform_limb(left_leg, l_pivot, Vector2(float(p[0]), float(p[1])), deg_to_rad(float(p[2])), bot_y)
		var r_warped := _transform_limb(right_leg, r_pivot, Vector2(float(p[3]), float(p[4])), deg_to_rad(float(p[5])), bot_y)
		var u_warped := _deform_upper_body(upper, torso_pivot, float(top_y), float(minf(l_top_y, r_top_y)), float(p[7]), deg_to_rad(float(p[8])), float(p[9]), float(p[10]))

		if bool(p[6]):
			_alpha_blit(canvas, r_warped, Vector2i.ZERO)
			_alpha_blit(canvas, l_warped, Vector2i.ZERO)
		else:
			_alpha_blit(canvas, l_warped, Vector2i.ZERO)
			_alpha_blit(canvas, r_warped, Vector2i.ZERO)
		_alpha_blit(canvas, u_warped, Vector2i.ZERO)
		out_frames.append(canvas)

	return out_frames


## Bakes 4-frame cheerful quadruped trot for woodcut-gouache Shiba Inu (hind legs vs front legs + body bounce & tail wag!)
func _bake_quadruped_trot(src: Image, is_back_view: bool) -> Array[Image]:
	var w := src.get_width()
	var h := src.get_height()
	var bbox := _get_alpha_bbox(src)
	var top_y := bbox.position.y
	var bot_y := bbox.position.y + bbox.size.y - 1
	var mid_x := bbox.position.x + int(float(bbox.size.x) * 0.48)
	var leg_top_y := bot_y - int(float(bbox.size.y) * 0.34)

	var body_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hind_legs := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var front_legs := Image.create(w, h, false, Image.FORMAT_RGBA8)

	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			if c.a <= 0.005:
				continue
			if y >= leg_top_y and x < mid_x:
				hind_legs.set_pixel(x, y, c)
			elif y >= leg_top_y and x >= mid_x:
				front_legs.set_pixel(x, y, c)
			else:
				body_img.set_pixel(x, y, c)

	_extrude_leg_hip_tuck(hind_legs, leg_top_y, 0, mid_x - 1, 16)
	_extrude_leg_hip_tuck(front_legs, leg_top_y, mid_x, w - 1, 16)

	var hind_piv := Vector2(float(bbox.position.x + mid_x) * 0.5, float(leg_top_y - 2))
	var front_piv := Vector2(float(mid_x + bbox.position.x + bbox.size.x) * 0.5, float(leg_top_y - 2))
	var body_piv := Vector2(float(bbox.position.x + bbox.size.x * 0.5), float(top_y + leg_top_y) * 0.55)

	# [hind_dx, hind_dy, hind_deg, front_dx, front_dy, front_deg, body_dy, body_deg, wag]
	var poses := [
		[-10.0, -4.0,  16.0,   11.0, -2.0, -16.0,   3.5,  2.2,  4.0],
		[  4.0,-15.0,  -8.0,   -2.0,  0.0,   4.0,  -5.0, -1.0, -3.0],
		[ 10.0, -1.0, -14.0,  -10.0, -6.0,  15.0,   3.5,  1.4, -4.0],
		[ -2.0,  0.0,   4.0,    5.0,-16.0, -10.0,  -4.5, -1.5,  3.0]
	]
	if is_back_view:
		poses = [
			[ -6.0, -2.0,  12.0,    8.0, -8.0, -12.0,   3.5,  1.8,  5.0],
			[  3.0,-18.0,  -7.0,   -1.0,  0.0,   2.0,  -5.0, -0.8, -4.5],
			[  7.0, -6.0, -11.0,   -7.0, -2.0,  12.0,   3.5, -1.4, -5.0],
			[ -1.0,  0.0,   2.0,    4.0,-18.0,  -8.0,  -4.5,  1.2,  4.5]
		]

	var out: Array[Image] = []
	for pi in range(4):
		var p: Array = poses[pi]
		var canvas := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var hw := _transform_limb(hind_legs, hind_piv, Vector2(float(p[0]), float(p[1])), deg_to_rad(float(p[2])), bot_y)
		var fw := _transform_limb(front_legs, front_piv, Vector2(float(p[3]), float(p[4])), deg_to_rad(float(p[5])), bot_y)
		var bw := _deform_upper_body(body_img, body_piv, float(top_y), float(leg_top_y), float(p[6]), deg_to_rad(float(p[7])), float(p[8]), float(p[8]) * 0.5)
		if is_back_view:
			_alpha_blit(canvas, fw, Vector2i.ZERO)
			_alpha_blit(canvas, hw, Vector2i.ZERO)
		else:
			_alpha_blit(canvas, hw, Vector2i.ZERO)
			_alpha_blit(canvas, fw, Vector2i.ZERO)
		_alpha_blit(canvas, bw, Vector2i.ZERO)
		out.append(canvas)
	return out


func _extrude_leg_hip_tuck(leg: Image, top_y: int, x0: int, x1: int, tuck_px: int) -> void:
	var h := leg.get_height()
	var sample_y := clampi(top_y + 2, 0, h - 1)
	for x in range(maxi(0, x0), mini(leg.get_width() - 1, x1) + 1):
		var c := leg.get_pixel(x, sample_y)
		if c.a <= 0.15:
			continue
		for dy in range(1, tuck_px + 1):
			var ty := top_y - dy
			if ty < 0:
				break
			var fade := clampf(1.0 - float(dy - 10) / 9.0, 0.25, 1.0)
			leg.set_pixel(x, ty, Color(c.r * 0.92, c.g * 0.92, c.b * 0.92, c.a * fade))


func _transform_limb(src: Image, pivot: Vector2, offset: Vector2, angle_rad: float, max_y: int) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var dst := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ca := cos(-angle_rad)
	var sa := sin(-angle_rad)
	var y_start := maxi(0, int(pivot.y) - 38)
	var y_end := mini(h - 1, max_y + 4)

	for y in range(y_start, y_end + 1):
		for x in range(w):
			var rel := Vector2(float(x), float(y)) - (pivot + offset)
			var sx := pivot.x + rel.x * ca - rel.y * sa
			var sy := pivot.y + rel.x * sa + rel.y * ca
			var col := _sample_bilinear(src, sx, sy)
			if col.a > 0.01:
				dst.set_pixel(x, y, col)
	return dst


func _deform_upper_body(src: Image, pivot: Vector2, top_y: float, hem_y: float, dy_bob: float, tilt_rad: float, arm_swing: float, hem_sway: float) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var dst := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ca := cos(-tilt_rad)
	var sa := sin(-tilt_rad)
	var span_h := maxf(50.0, hem_y - top_y)

	for y in range(h):
		var v_norm := clampf((float(y) - top_y) / span_h, 0.0, 1.25)
		var hem_w := clampf((v_norm - 0.55) / 0.45, 0.0, 1.0)
		var row_hem_dx := hem_sway * hem_w * hem_w
		var arm_v := sin(clampf((v_norm - 0.24) / 0.72, 0.0, 1.0) * PI)

		for x in range(w):
			var side_norm := clampf((float(x) - pivot.x) / 85.0, -1.2, 1.2)
			var local_arm_dy := -side_norm * arm_swing * arm_v
			var local_arm_dx := -absf(side_norm) * 0.15 * arm_swing * arm_v

			var p := Vector2(float(x) - row_hem_dx - local_arm_dx, float(y) - dy_bob - local_arm_dy) - pivot
			var sx := pivot.x + p.x * ca - p.y * sa
			var sy := pivot.y + p.x * sa + p.y * ca
			var col := _sample_bilinear(src, sx, sy)
			if col.a > 0.01:
				dst.set_pixel(x, y, col)
	return dst


func _sample_bilinear(img: Image, fx: float, fy: float) -> Color:
	var w := img.get_width()
	var h := img.get_height()
	if fx < 0.0 or fy < 0.0 or fx >= float(w - 1) or fy >= float(h - 1):
		return Color(0, 0, 0, 0)
	var x0 := int(fx)
	var y0 := int(fy)
	var tx := fx - float(x0)
	var ty := fy - float(y0)

	var c00 := img.get_pixel(x0, y0)
	var c10 := img.get_pixel(x0 + 1, y0)
	var c01 := img.get_pixel(x0, y0 + 1)
	var c11 := img.get_pixel(x0 + 1, y0 + 1)
	if c00.a + c10.a + c01.a + c11.a <= 0.001:
		return Color(0, 0, 0, 0)

	var w00 := (1.0 - tx) * (1.0 - ty)
	var w10 := tx * (1.0 - ty)
	var w01 := (1.0 - tx) * ty
	var w11 := tx * ty
	var a := c00.a * w00 + c10.a * w10 + c01.a * w01 + c11.a * w11
	if a <= 0.005:
		return Color(0, 0, 0, 0)
	var r := (c00.r * c00.a * w00 + c10.r * c10.a * w10 + c01.r * c01.a * w01 + c11.r * c11.a * w11) / a
	var g := (c00.g * c00.a * w00 + c10.g * c10.a * w10 + c01.g * c01.a * w01 + c11.g * c11.a * w11) / a
	var b := (c00.b * c00.a * w00 + c10.b * c10.a * w10 + c01.b * c01.a * w01 + c11.b * c11.a * w11) / a
	return Color(r, g, b, a)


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
