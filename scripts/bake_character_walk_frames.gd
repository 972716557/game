extends SceneTree

## Articulates all 9 woodcut-gouache characters into clean 4-frame striding walk cycles
## (`res://assets/themes/anglerfish_woodcut/npcs/walk/npc_<id>_walk_0..3.png`, 320x590 RGBA8)
## with zero identity/palette drift:
## - Automatically isolates Left Boot/Leg, Right Boot/Leg (with 16px upper hip tuck behind hem),
##   and Upper Body/Arms/Props (preserving low-hanging baskets, brass scales, and rope coils).
## - Renders 4 distinct gait poses:
##     Frame 0: Contact A (Right leg forward stride, Left leg back push-off, body dip, left arm swing)
##     Frame 1: Pass High A (Left boot lifted high passing, Right leg planted, body rise)
##     Frame 2: Contact B (Left leg crosses forward, Right leg kicks back behind, body dip, right arm swing)
##     Frame 3: Pass High B (Right boot lifted high passing, Left leg planted, body rise)
## - Exports `res://debug/walk_cycles_preview.png` contact sheet for visual QA inspection.

const CHAR_IDS := [
	"protagonist_young",
	"programmer",
	"noodle_boss",
	"florist",
	"michelin_critic",
	"doctor",
	"fishmonger",
	"captain",
	"artist"
]

func _init() -> void:
	var base_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut/npcs")
	var walk_dir := base_dir + "/walk"
	var debug_dir := ProjectSettings.globalize_path("res://debug")
	DirAccess.make_dir_recursive_absolute(walk_dir)
	DirAccess.make_dir_recursive_absolute(debug_dir)

	var preview_cols := 4
	var preview_rows := CHAR_IDS.size()
	var pw := 160
	var ph := 295
	var preview := Image.create(preview_cols * pw, preview_rows * ph, false, Image.FORMAT_RGBA8)
	preview.fill(Color(0.88, 0.85, 0.78, 1.0))

	for ci in range(CHAR_IDS.size()):
		var cid: String = CHAR_IDS[ci]
		var src_path := "%s/npc_%s.png" % [base_dir, cid]
		var src := Image.new()
		if src.load(src_path) != OK:
			push_error("Missing source character PNG: " + src_path)
			quit(1)
			return
		src.convert(Image.FORMAT_RGBA8)

		var frames := _bake_four_walk_frames(src, cid)
		for fi in range(4):
			var f_img: Image = frames[fi]
			var out_path := "%s/npc_%s_walk_%d.png" % [walk_dir, cid, fi]
			f_img.save_png(out_path)

			var thumb := f_img.duplicate() as Image
			thumb.resize(pw, ph, Image.INTERPOLATE_BILINEAR)
			_alpha_blit(preview, thumb, Vector2i(fi * pw, ci * ph))

		print("[WALK_BAKER] Baked 4 walk frames for ", cid)

	preview.save_png(debug_dir + "/walk_cycles_preview.png")
	print("[WALK_BAKER] Saved contact sheet: ", debug_dir + "/walk_cycles_preview.png")
	quit(0)


func _bake_four_walk_frames(src: Image, _cid: String) -> Array[Image]:
	var w := src.get_width()
	var h := src.get_height()

	# 1. Find character vertical bounds
	var top_y := h
	var bot_y := 0
	var min_x := w
	var max_x := 0
	for y in range(h):
		for x in range(w):
			if src.get_pixel(x, y).a > 0.08:
				if y < top_y: top_y = y
				if y > bot_y: bot_y = y
				if x < min_x: min_x = x
				if x > max_x: max_x = x

	# 2. Detect Left Boot and Right Boot columns from bottom 34px of soles
	var sole_y0 := maxi(top_y, bot_y - 34)
	var col_hits := PackedInt32Array()
	col_hits.resize(w)
	for y in range(sole_y0, bot_y + 1):
		for x in range(w):
			if src.get_pixel(x, y).a > 0.20:
				col_hits[x] += 1

	var sole_min_x := w
	var sole_max_x := 0
	for x in range(w):
		if col_hits[x] > 2:
			if x < sole_min_x: sole_min_x = x
			if x > sole_max_x: sole_max_x = x
	var char_cx := int((sole_min_x + sole_max_x) * 0.5) if sole_max_x > sole_min_x else int((min_x + max_x) * 0.5)
	# Find best transparent gap near center between boots
	var split_x := char_cx
	var best_score := 999999
	for x in range(maxi(20, char_cx - 32), mini(w - 20, char_cx + 33)):
		var score := col_hits[x] * 100 + absi(x - char_cx)
		if score < best_score:
			best_score = score
			split_x = x

	var l_x0 := split_x
	var l_x1 := 0
	for x in range(0, split_x):
		if col_hits[x] > 2:
			if x < l_x0: l_x0 = x
			if x > l_x1: l_x1 = x

	var r_x0 := w
	var r_x1 := split_x
	for x in range(split_x, w):
		if col_hits[x] > 2:
			if x < r_x0: r_x0 = x
			if x > r_x1: r_x1 = x

	var l_base_w := maxi(28, l_x1 - l_x0 + 1)
	var r_base_w := maxi(28, r_x1 - r_x0 + 1)

	# 3. Trace each leg upward until it hits the coat/apron hem or a hand-held prop (basket/scale)
	var max_leg_h := clampi(int(float(bot_y - top_y) * 0.25), 88, 128)
	var min_leg_top := bot_y - max_leg_h

	var l_top_y := bot_y - 68
	for y in range(bot_y - 28, min_leg_top - 1, -1):
		var rx0 := w
		var rx1 := 0
		for x in range(maxi(0, l_x0 - 16), split_x + 2):
			if src.get_pixel(x, y).a > 0.20:
				if x < rx0: rx0 = x
				if x > rx1: rx1 = x
		var rw := (rx1 - rx0 + 1) if rx1 >= rx0 else 0
		# Stop if merged firmly across split_x AND flared wider than leg/cuff (coat hem or scale pan)
		if rw > int(float(l_base_w) * 1.34) or (src.get_pixel(split_x, y).a > 0.35 and y < bot_y - 62):
			l_top_y = y + 2
			break
		l_top_y = y

	var r_top_y := bot_y - 68
	for y in range(bot_y - 28, min_leg_top - 1, -1):
		var rx0 := w
		var rx1 := 0
		for x in range(split_x - 1, mini(w, r_x1 + 22)):
			if src.get_pixel(x, y).a > 0.20:
				if x < rx0: rx0 = x
				if x > rx1: rx1 = x
		var rw := (rx1 - rx0 + 1) if rx1 >= rx0 else 0
		if rw > int(float(r_base_w) * 1.34) or (src.get_pixel(split_x, y).a > 0.35 and y < bot_y - 62):
			r_top_y = y + 2
			break
		r_top_y = y

	# Build per-row split_x[y] following the exact transparent gap between the two legs!
	var row_split := PackedInt32Array()
	row_split.resize(h)
	var cur_split := split_x
	for y in range(bot_y, -1, -1):
		var best_x := cur_split
		var best_a := 999.0
		for x in range(maxi(16, cur_split - 16), mini(w - 16, cur_split + 17)):
			var a_score := src.get_pixel(x, y).a * 10.0 + float(absi(x - cur_split)) * 0.04
			if a_score < best_a:
				best_a = a_score
				best_x = x
		cur_split = best_x
		row_split[y] = cur_split

	# Build separated Upper Body, Left Leg (with 16px upper hip extension tucked behind hem), and Right Leg!
	var upper := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var left_leg := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var right_leg := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var l_search_x0 := maxi(0, l_x0 - 10)
	var r_search_x1 := mini(w - 1, r_x1 + 10)

	for y in range(h):
		var rsx := row_split[y]
		for x in range(w):
			var c := src.get_pixel(x, y)
			if c.a <= 0.005:
				continue
			var in_left_leg := (y >= l_top_y and x >= l_search_x0 and x < rsx)
			var in_right_leg := (y >= r_top_y and x >= rsx and x <= r_search_x1)
			if in_left_leg:
				left_leg.set_pixel(x, y, c)
			elif in_right_leg:
				right_leg.set_pixel(x, y, c)
			else:
				upper.set_pixel(x, y, c)

	# Extrude top 3 rows of each leg upward by 18px so swinging legs stay seamlessly tucked behind coat/apron hem!
	_extrude_leg_hip_tuck(left_leg, l_top_y, l_search_x0, row_split[clampi(l_top_y, 0, h - 1)], 18)
	_extrude_leg_hip_tuck(right_leg, r_top_y, row_split[clampi(r_top_y, 0, h - 1)], r_search_x1, 18)

	var l_pivot := Vector2(float(l_x0 + l_x1) * 0.5, float(l_top_y - 4))
	var r_pivot := Vector2(float(r_x0 + r_x1) * 0.5, float(r_top_y - 4))
	var torso_pivot := Vector2(float(min_x + max_x) * 0.5, float(top_y + bot_y) * 0.52)

	# 4 Gait Poses:
	# [l_dx, l_dy, l_deg, r_dx, r_dy, r_deg, left_in_front, body_dy, body_deg, arm_swing, hem_sway]
	var poses := [
		# Frame 0: Contact A — Right leg forward stride, Left leg back push-off
		[-12.0, -7.0, 18.0,   13.0, -1.0, -17.0,  false,  4.5,  1.8,  6.5,  4.5],
		# Frame 1: Pass High A — Left boot lifted 20px off ground passing forward, Right leg planted
		[  4.0,-20.0,-10.0,    1.0,  0.0,   2.0,  true,  -5.0, -0.6,  1.0,  1.0],
		# Frame 2: Contact B — Left leg planted forward (crosses in front), Right leg kicks back behind
		[ 14.0, -1.0,-16.0,  -13.0, -8.0,  19.0,  true,   4.5, -1.6, -6.5, -4.5],
		# Frame 3: Pass High B — Right boot lifted 20px off ground passing forward, Left leg planted
		[ -1.0,  0.0,  2.0,   -3.0,-20.0,  -9.0,  false, -5.0,  0.6, -1.0, -1.0]
	]

	var out_frames: Array[Image] = []
	for pi in range(4):
		var p: Array = poses[pi]
		var canvas := Image.create(w, h, false, Image.FORMAT_RGBA8)

		var l_warped := _transform_limb(left_leg, l_pivot, Vector2(float(p[0]), float(p[1])), deg_to_rad(float(p[2])), bot_y)
		var r_warped := _transform_limb(right_leg, r_pivot, Vector2(float(p[3]), float(p[4])), deg_to_rad(float(p[5])), bot_y)
		var u_warped := _deform_upper_body(upper, torso_pivot, float(top_y), float(minf(l_top_y, r_top_y)), float(p[7]), deg_to_rad(float(p[8])), float(p[9]), float(p[10]))

		if bool(p[6]):
			# Left leg in front of right leg
			_alpha_blit(canvas, r_warped, Vector2i.ZERO)
			_alpha_blit(canvas, l_warped, Vector2i.ZERO)
		else:
			# Right leg in front of left leg
			_alpha_blit(canvas, l_warped, Vector2i.ZERO)
			_alpha_blit(canvas, r_warped, Vector2i.ZERO)

		# Upper body + apron/coat/props drawn over top hip tuck!
		_alpha_blit(canvas, u_warped, Vector2i.ZERO)
		out_frames.append(canvas)

	return out_frames


func _extrude_leg_hip_tuck(leg: Image, top_y: int, x0: int, x1: int, tuck_px: int) -> void:
	var h := leg.get_height()
	var sample_y := clampi(top_y + 2, 0, h - 1)
	for x in range(x0, x1 + 1):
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
	var y_start := maxi(0, int(pivot.y) - 36)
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
	var span_h := maxf(60.0, hem_y - top_y)

	for y in range(h):
		var v_norm := clampf((float(y) - top_y) / span_h, 0.0, 1.25)
		# Smooth coat/apron hem sway strongest near hem_y
		var hem_w := clampf((v_norm - 0.55) / 0.45, 0.0, 1.0)
		var row_hem_dx := hem_sway * hem_w * hem_w
		# Arm swing weight active in middle-lower torso (0.28..0.95), zero on head!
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

	# Premultiplied-alpha interpolation avoids dark fringe artifacts on transparent edges!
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
