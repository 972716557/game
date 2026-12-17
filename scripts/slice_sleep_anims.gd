extends SceneTree

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/sprites/sleep")
	_slice_sheet("player_sleep", "res://assets/sprites/player_sleep_sheet.png", 280, 584)
	_slice_sheet("shiba_sleep", "res://assets/sprites/shiba_sleep_sheet.png", 280, 584)
	quit(0)


func _slice_sheet(prefix: String, path: String, out_w: int, out_h: int) -> void:
	var img := Image.new()
	if img.load(path) != OK:
		push_error("Failed to load " + path)
		return
	img.convert(Image.FORMAT_RGBA8)

	if img.get_pixel(0, 0).a > 0.5 and img.get_pixel(0, 0).r > 0.9:
		_flood_clear_white_bg(img)

	var w := img.get_width()
	var h := img.get_height()
	var col_w := w / 4
	print("Slicing ", prefix, " (", w, "x", h, "):")

	for i in range(4):
		var x0 := i * col_w
		var cw := (w - x0) if i == 3 else col_w
		var sub := img.get_region(Rect2i(x0, 0, cw, h))
		var used := sub.get_used_rect()
		if used.size.x == 0 or used.size.y == 0:
			continue
		var trimmed := sub.get_region(used)
		var out := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
		var dx := clampi((out_w - trimmed.get_width()) / 2, 0, maxi(0, out_w - trimmed.get_width()))
		var dy := clampi((out_h - trimmed.get_height()) / 2, 0, maxi(0, out_h - trimmed.get_height()))
		out.blit_rect(trimmed, Rect2i(0, 0, mini(out_w, trimmed.get_width()), mini(out_h, trimmed.get_height())), Vector2i(dx, dy))
		var out_path := "res://assets/sprites/sleep/%s_%d.png" % [prefix, i]
		out.save_png(out_path)
		print("  ", out_path, " (trimmed=", trimmed.get_size(), ")")


func _flood_clear_white_bg(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue := PackedInt32Array()
	for x in range(w):
		queue.append(x)
		queue.append((h - 1) * w + x)
	for y in range(h):
		queue.append(y * w)
		queue.append(y * w + (w - 1))
	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		if visited[idx] == 1:
			continue
		visited[idx] = 1
		var px := idx % w
		var py := idx / w
		var c := img.get_pixel(px, py)
		if c.r > 0.90 and c.g > 0.90 and c.b > 0.90:
			img.set_pixel(px, py, Color(c.r, c.g, c.b, 0.0))
			if px > 0: queue.append(idx - 1)
			if px + 1 < w: queue.append(idx + 1)
			if py > 0: queue.append(idx - w)
			if py + 1 < h: queue.append(idx + w)
