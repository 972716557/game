extends SceneTree

## Slices the 4 standalone woodcut buildings from golden_buildings_sheet.jpg
## into clean transparent PNGs under res://assets/themes/anglerfish_woodcut/buildings/.

func _init() -> void:
	var src_path := "res://assets/art_direction/golden_buildings_sheet.jpg"
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(src_path)) != OK:
		push_error("Failed to load " + src_path)
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(10, 10)

	# Flood-fill warm parchment background from edges and center cross
	var visited := PackedByteArray()
	visited.resize(w * h)
	var stack: Array[int] = []
	for x in range(w):
		stack.append(x)
		stack.append((h - 1) * w + x)
		stack.append((h / 2) * w + x)
	for y in range(h):
		stack.append(y * w)
		stack.append(y * w + (w - 1))
		stack.append(y * w + (w / 2))

	while not stack.is_empty():
		var idx: int = stack.pop_back()
		if visited[idx] != 0:
			continue
		visited[idx] = 1
		var x: int = idx % w
		var y: int = idx / w
		var c := img.get_pixel(x, y)
		var dist := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b)
		if dist < 0.22 and c.r > 0.74 and c.g > 0.70 and c.b > 0.60:
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
			if x > 0: stack.append(idx - 1)
			if x < w - 1: stack.append(idx + 1)
			if y > 0: stack.append(idx - w)
			if y < h - 1: stack.append(idx + w)

	var quads := [
		["tavern_0star", 0.02, 0.02, 0.48, 0.49],
		["tavern_3star", 0.50, 0.02, 0.98, 0.51],
		["noodle_shop",  0.02, 0.50, 0.48, 0.98],
		["clinic",       0.50, 0.50, 0.98, 0.98]
	]

	var out_dir := ProjectSettings.globalize_path("res://assets/themes/anglerfish_woodcut/buildings")
	for q in quads:
		var bname: String = q[0]
		var x0: int = int(w * float(q[1]))
		var y0: int = int(h * float(q[2]))
		var x1: int = int(w * float(q[3]))
		var y1: int = int(h * float(q[4]))
		var crop := img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))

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
			push_warning("Empty building slice: " + bname)
			continue

		var tight := crop.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
		var out_path := "%s/bldg_%s.png" % [out_dir, bname]
		tight.save_png(out_path)
		print("Sliced building: ", out_path, " -> ", tight.get_width(), "x", tight.get_height())

	quit(0)
