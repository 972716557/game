extends SceneTree

## Keys & trims the hillside-compound yard clutter props (magenta backdrop) into theme prop PNGs.
## Run: Godot --headless --path . --script res://scripts/process_yard_props.gd

const ARTIFACT_DIR := "/Users/yuchen/.gemini/antigravity/brain/09619fc3-c7f4-44a3-b5b0-9d373ca5c6e1"

func _init() -> void:
	var out_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut/props")
	var list := [
		["bicycle",  "raw_yard_bicycle_1797478288037.jpg",  200],
		["firewood", "raw_yard_firewood_1797478301646.jpg", 200],
		["bench",    "raw_yard_bench_1797478313788.jpg",    200],
		["pots",     "raw_yard_pots_1797478330269.jpg",     180],
		["flowers",  "raw_yard_flowers_1797478349453.jpg",  200],
		["ivy",      "raw_yard_ivy_1797478368457.jpg",      240]
	]
	for item in list:
		var img := Image.new()
		if img.load(ARTIFACT_DIR + "/" + str(item[1])) != OK:
			push_error("missing " + str(item[1]))
			continue
		img.convert(Image.FORMAT_RGBA8)
		var clean := _key_and_trim_magenta(img, int(item[2]))
		var p := "%s/prop_%s.png" % [out_dir, item[0]]
		clean.save_png(p)
		print("Yard prop: ", p, " (", clean.get_width(), "x", clean.get_height(), ")")
	quit(0)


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
					min_x = mini(min_x, x); max_x = maxi(max_x, x)
					min_y = mini(min_y, y); max_y = maxi(max_y, y)
			else:
				min_x = mini(min_x, x); max_x = maxi(max_x, x)
				min_y = mini(min_y, y); max_y = maxi(max_y, y)
	if max_x <= min_x or max_y <= min_y:
		return src
	var tight := src.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	var tw := tight.get_width()
	var th := tight.get_height()
	if maxi(tw, th) > max_dim:
		var sc := float(max_dim) / float(maxi(tw, th))
		tight.resize(maxi(1, int(round(tw * sc))), maxi(1, int(round(th * sc))), Image.INTERPOLATE_LANCZOS)
	return tight
