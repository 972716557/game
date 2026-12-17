extends SceneTree

## Slices the 5 unified woodcut-ink characters from golden_cast_sheet.jpg
## into clean transparent 320x590 feet-aligned PNGs (feet at y=584).

func _init() -> void:
	var src_path := "res://assets/art_direction/golden_cast_sheet.jpg"
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(src_path)) != OK:
		push_error("Failed to load " + src_path)
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(10, 10)

	# Flood-fill parchment background removal from all 4 borders
	var visited := PackedByteArray()
	visited.resize(w * h)
	var stack: Array[int] = []
	for x in range(w):
		stack.append(x)
		stack.append((h - 1) * w + x)
	for y in range(h):
		stack.append(y * w)
		stack.append(y * w + (w - 1))

	while not stack.is_empty():
		var idx: int = stack.pop_back()
		if visited[idx] != 0:
			continue
		visited[idx] = 1
		var x: int = idx % w
		var y: int = idx / w
		var c := img.get_pixel(x, y)
		var dist := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b)
		if dist < 0.24 and c.r > 0.72 and c.g > 0.68 and c.b > 0.58:
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
			if x > 0: stack.append(idx - 1)
			if x < w - 1: stack.append(idx + 1)
			if y > 0: stack.append(idx - w)
			if y < h - 1: stack.append(idx + w)

	var slices := [
		["protagonist_young", 0.015, 0.235],
		["protagonist_old",   0.220, 0.415],
		["programmer",        0.405, 0.590],
		["fishmonger",        0.585, 0.810],
		["michelin_critic",   0.805, 0.985]
	]

	var out_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut/npcs")
	for entry in slices:
		var cname: String = entry[0]
		var x0: int = int(w * float(entry[1]))
		var x1: int = int(w * float(entry[2]))
		var y0: int = int(h * 0.05)
		var y1: int = int(h * 0.88)
		var crop := img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))

		# Find tight opaque bounding box
		var min_x := crop.get_width()
		var min_y := crop.get_height()
		var max_x := 0
		var max_y := 0
		for cy in range(crop.get_height()):
			for cx in range(crop.get_width()):
				if crop.get_pixel(cx, cy).a > 0.15:
					if cx < min_x: min_x = cx
					if cx > max_x: max_x = cx
					if cy < min_y: min_y = cy
					if cy > max_y: max_y = cy

		if max_x <= min_x or max_y <= min_y:
			push_warning("Empty slice: " + cname)
			continue

		var tight := crop.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
		var scale := minf(300.0 / float(tight.get_width()), 520.0 / float(tight.get_height()))
		var nw := maxi(1, int(round(float(tight.get_width()) * scale)))
		var nh := maxi(1, int(round(float(tight.get_height()) * scale)))
		tight.resize(nw, nh, Image.INTERPOLATE_LANCZOS)

		var canvas := Image.create(320, 590, false, Image.FORMAT_RGBA8)
		canvas.fill(Color(0, 0, 0, 0))
		canvas.blit_rect(tight, Rect2i(0, 0, nw, nh), Vector2i((320 - nw) / 2, 584 - nh))

		var out_path := "%s/npc_%s.png" % [out_dir, cname]
		canvas.save_png(out_path)
		print("Sliced: ", out_path, " -> ", nw, "x", nh)

	quit(0)
