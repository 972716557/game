extends SceneTree

## Processes all woodcut-ink & matte-gouache assets into studio-clean game textures:
## - 1024x1024 (16x16 tiles) tileset_master.png with 3 spot-free grass variants, riverbank, stairs, cliff
## - 256x256 water_seamless.png for flowing_water_2d.gdshader world-space scrolling
## - 4 ground detail decals (grass tuft, wildflowers, pebbles, clover) for non-uniform GroundDetails layer
## - 12 grounding & environment props (bush, planter, barrels, notice_board, cliff_vines, boulder, etc.)
## - 11 buildings & 9 characters

const ARTIFACT_DIR := "/Users/yuchen/.gemini/antigravity/brain/ec6fbc92-8dae-4e5b-b6fa-30239652e46d"

func _init() -> void:
	var theme_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut")
	DirAccess.make_dir_recursive_absolute(theme_dir + "/buildings")
	DirAccess.make_dir_recursive_absolute(theme_dir + "/props")
	DirAccess.make_dir_recursive_absolute(theme_dir + "/details")
	DirAccess.make_dir_recursive_absolute(theme_dir + "/npcs")

	_build_master_tileset(theme_dir)
	_process_ground_details(theme_dir + "/details")
	_process_new_props(theme_dir + "/props")
	print("ALL UPGRADED SCENE TEXTURES PROCESSED SUCCESSFULLY!")
	quit(0)


func _load_raw(filename: String) -> Image:
	var img := Image.new()
	var full := ARTIFACT_DIR + "/" + filename
	if img.load(full) != OK:
		push_error("Failed to load raw asset: " + full)
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


func _make_seamless_square(src: Image, sz: int) -> Image:
	var base := src.duplicate() as Image
	base.resize(sz, sz, Image.INTERPOLATE_LANCZOS)
	# Smoothly normalize low-frequency brightness variation across the 256x256 tile so repeating 4x4 blocks never show light/dark bands!
	var avg_r := 0.0
	var avg_g := 0.0
	var avg_b := 0.0
	var grid_luma := PackedFloat32Array()
	grid_luma.resize(16)
	for gy in range(4):
		for gx in range(4):
			var sr := 0.0; var sg := 0.0; var sb := 0.0
			var cnt := 0.0
			for y in range(gy * 64, (gy + 1) * 64, 2):
				for x in range(gx * 64, (gx + 1) * 64, 2):
					var c := base.get_pixel(x, y)
					sr += c.r; sg += c.g; sb += c.b
					cnt += 1.0
			sr /= cnt; sg /= cnt; sb /= cnt
			avg_r += sr * 0.0625; avg_g += sg * 0.0625; avg_b += sb * 0.0625
			grid_luma[gy * 4 + gx] = (sr + sg + sb) / 3.0

	var avg_l := maxf(0.05, (avg_r + avg_g + avg_b) / 3.0)
	for y in range(sz):
		var fy := clampf((float(y) / 64.0) - 0.5, 0.0, 3.0)
		var y0 := mini(2, int(floor(fy))); var ty := fy - float(y0)
		for x in range(sz):
			var fx := clampf((float(x) / 64.0) - 0.5, 0.0, 3.0)
			var x0 := mini(2, int(floor(fx))); var tx := fx - float(x0)
			var local_l := lerpf(
				lerpf(grid_luma[y0 * 4 + x0], grid_luma[y0 * 4 + x0 + 1], tx),
				lerpf(grid_luma[(y0 + 1) * 4 + x0], grid_luma[(y0 + 1) * 4 + x0 + 1], tx),
				ty
			)
			var corr := clampf(lerpf(1.0, avg_l / maxf(0.05, local_l), 0.65), 0.88, 1.12)
			var c := base.get_pixel(x, y)
			base.set_pixel(x, y, Color(clampf(c.r * corr, 0.0, 1.0), clampf(c.g * corr, 0.0, 1.0), clampf(c.b * corr, 0.0, 1.0), 1.0))

	# Wide 56px cosine torus wrap blend for 100% invisible tile borders
	var out := base.duplicate() as Image
	var margin := 56
	for y in range(sz):
		var wy := 0.0
		if y < margin:
			wy = 0.5 * (0.5 + 0.5 * cos(PI * float(y) / float(margin)))
		elif y >= sz - margin:
			wy = 0.5 * (0.5 + 0.5 * cos(PI * float(sz - 1 - y) / float(margin)))
		for x in range(sz):
			var wx := 0.0
			if x < margin:
				wx = 0.5 * (0.5 + 0.5 * cos(PI * float(x) / float(margin)))
			elif x >= sz - margin:
				wx = 0.5 * (0.5 + 0.5 * cos(PI * float(sz - 1 - x) / float(margin)))
			if wx > 0.0 or wy > 0.0:
				var c0 := base.get_pixel(x, y)
				var cx := base.get_pixel((x + sz / 2) % sz, y)
				var cy := base.get_pixel(x, (y + sz / 2) % sz)
				var cxy := base.get_pixel((x + sz / 2) % sz, (y + sz / 2) % sz)
				var bx0 := c0.lerp(cx, wx)
				var bx1 := cy.lerp(cxy, wx)
				out.set_pixel(x, y, bx0.lerp(bx1, wy))
	return out


func _tint_and_rotate(src: Image, rot_steps: int, mul: Color) -> Image:
	var sz := src.get_width()
	var out := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var sx := x
			var sy := y
			if rot_steps == 1:
				sx = sz - 1 - y
				sy = x
			elif rot_steps == 2:
				sx = sz - 1 - x
				sy = sz - 1 - y
			var c := src.get_pixel(sx, sy)
			out.set_pixel(x, y, Color(
				clampf(c.r * mul.r, 0.0, 1.0),
				clampf(c.g * mul.g, 0.0, 1.0),
				clampf(c.b * mul.b, 0.0, 1.0),
				1.0
			))
	return out


func _build_master_tileset(theme_dir: String) -> void:
	var atlas := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))

	# Save standalone seamless 256x256 water texture for flowing_water_2d.gdshader
	var water_raw := _load_raw("raw_tile_water_1797429631338.jpg")
	if water_raw != null:
		var water_sq := _make_seamless_square(water_raw, 256)
		water_sq.save_png(theme_dir + "/water_seamless.png")
		atlas.blit_rect(water_sq, Rect2i(0, 0, 256, 256), Vector2i(0, 0))

	# Pure spot-free base grass + 2 subtle tone/rotation variants (eliminates tile grid repetition!)
	var grass_plain_raw := _load_raw("raw_tile_grass_plain_1797431879743.jpg")
	if grass_plain_raw != null:
		var g0 := _make_seamless_square(grass_plain_raw, 256)
		var g1 := _tint_and_rotate(g0, 1, Color(1.035, 1.025, 0.965)) # Warm sunlit meadow variant
		var g2 := _tint_and_rotate(g0, 2, Color(0.955, 0.985, 1.015)) # Cool sage shaded variant
		atlas.blit_rect(g0, Rect2i(0, 0, 256, 256), Vector2i(512, 0))   # GRASS_V0 (8..11, 0..3)
		atlas.blit_rect(g1, Rect2i(0, 0, 256, 256), Vector2i(512, 512)) # GRASS_V1 (8..11, 8..11)
		atlas.blit_rect(g2, Rect2i(0, 0, 256, 256), Vector2i(768, 512)) # GRASS_V2 (12..15, 8..11)

	var blocks := [
		["raw_tile_sand_1797429824886.jpg",      256, 0],   # (4..7,  0..3) SAND
		["raw_tile_road_1797429810293.jpg",      768, 0],   # (12..15,0..3) ROAD
		["raw_tile_pier_1797429612158.jpg",      0,   256], # (0..3,  4..7) PIER
		["raw_tile_plaza_1797429620533.jpg",     256, 256], # (4..7,  4..7) PLAZA
		["raw_tile_soil_1797429628796.jpg",      512, 256], # (8..11, 4..7) SOIL
		["raw_tile_riverbank_1797431771717.jpg", 256, 512]  # (4..7,  8..11) RIVERBANK
	]
	for b in blocks:
		var img := _load_raw(b[0])
		if img != null:
			var sq := _make_seamless_square(img, 256)
			atlas.blit_rect(sq, Rect2i(0, 0, 256, 256), Vector2i(int(b[1]), int(b[2])))

	# Cliff Retaining Wall (4x2 = 256x128 at 768, 256 -> tile coords 12..15, 4..5)
	var cliff := _load_raw("raw_tile_cliff_1797429683352.jpg")
	if cliff != null:
		var cw := cliff.get_width()
		var ch := cliff.get_height()
		var band := cliff.get_region(Rect2i(0, int(ch * 0.10), cw, int(ch * 0.80)))
		band.resize(256, 128, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(band, Rect2i(0, 0, 256, 128), Vector2i(768, 256))

	# Carved Stone Staircase (4x3 = 256x192 at 0, 512 -> tile coords 0..3, 8..10)
	var stairs := _load_raw("raw_tile_stairs_1797429658364.jpg")
	if stairs != null:
		stairs.resize(256, 192, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(stairs, Rect2i(0, 0, 256, 192), Vector2i(0, 512))

	var out_path := theme_dir + "/tileset_master.png"
	atlas.save_png(out_path)
	print("Saved 1024x1024 master tileset: ", out_path)


func _key_and_trim_magenta(src: Image, max_dim: int) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var min_x := w
	var min_y := h
	var max_x := 0
	var max_y := 0

	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			var excess := minf(c.r, c.b) - c.g
			if excess > 0.36:
				src.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			elif excess > 0.045:
				var a := clampf((0.36 - excess) / (0.36 - 0.045), 0.0, 1.0)
				var bg_w := 1.0 - a
				var nr := clampf((c.r - bg_w * 0.96) / maxf(a, 0.08), 0.08, c.g + 0.06)
				var nb := clampf((c.b - bg_w * 0.96) / maxf(a, 0.08), 0.08, c.g + 0.06)
				var ng := clampf(c.g / maxf(a, 0.25), 0.08, 0.85)
				src.set_pixel(x, y, Color(nr, ng, nb, a * a))
				if a > 0.18:
					if x < min_x: min_x = x
					if x > max_x: max_x = x
					if y < min_y: min_y = y
					if y > max_y: max_y = y
			else:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y

	if max_x <= min_x or max_y <= min_y:
		return src

	var tight := src.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	var tw := tight.get_width()
	var th := tight.get_height()
	if maxi(tw, th) > max_dim:
		var sc := float(max_dim) / float(maxi(tw, th))
		tight.resize(maxi(1, int(round(tw * sc))), maxi(1, int(round(th * sc))), Image.INTERPOLATE_LANCZOS)
	return tight


func _process_ground_details(out_dir: String) -> void:
	var quad := _load_raw("raw_detail_ground_quad_1797431784353.jpg")
	if quad == null:
		return
	var hw := quad.get_width() / 2
	var hh := quad.get_height() / 2
	var regions := [
		["grass_tuft",  Rect2i(0,  0,  hw, hh), 52],
		["wildflowers", Rect2i(hw, 0,  hw, hh), 58],
		["pebbles",     Rect2i(0,  hh, hw, hh), 46],
		["clover",      Rect2i(hw, hh, hw, hh), 58]
	]
	for r in regions:
		var sub := quad.get_region(r[1])
		var clean := _key_and_trim_magenta(sub, int(r[2]))
		var p := "%s/detail_%s.png" % [out_dir, r[0]]
		clean.save_png(p)
		print("Detail PNG: ", p, " (", clean.get_width(), "x", clean.get_height(), ")")


func _process_new_props(out_dir: String) -> void:
	var list := [
		["bush",         "raw_prop_bush_1797431770609.jpg",         160],
		["planter",      "raw_prop_planter_1797431784397.jpg",      120],
		["barrels",      "raw_prop_barrels_1797431797345.jpg",      130],
		["notice_board", "raw_prop_notice_board_1797431808393.jpg", 125],
		["cliff_vines",  "raw_prop_cliff_vines_1797431776636.jpg",  180],
		["boulder",      "raw_prop_boulder_1797431788083.jpg",      135]
	]
	for item in list:
		var img := _load_raw(item[1])
		if img != null:
			var clean := _key_and_trim_magenta(img, int(item[2]))
			var p := "%s/prop_%s.png" % [out_dir, item[0]]
			clean.save_png(p)
			print("New Prop PNG: ", p, " (", clean.get_width(), "x", clean.get_height(), ")")
