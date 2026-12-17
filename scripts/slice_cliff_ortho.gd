extends SceneTree

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/town/sliced")
	var img := Image.new()
	if img.load("res://assets/town/ground/cliff_stairs_ortho.png") != OK:
		push_error("Failed to load cliff_stairs_ortho.png")
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)

	if img.get_pixel(0, 0).a > 0.5 and img.get_pixel(0, 0).r > 0.9:
		_flood_clear_white_bg(img)

	var rects := _find_islands(img, 10, 800)
	rects.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		var ra := int(a.get_center().y / 260.0)
		var rb := int(b.get_center().y / 260.0)
		if ra != rb:
			return ra < rb
		return a.position.x < b.position.x
	)

	var names := ["cliff_left", "cliff_mid", "cliff_right", "stairs_wide", "stairs_narrow"]
	print("cliff_stairs_ortho.png -> detected ", rects.size(), " islands (expected 5)")
	for i in range(min(rects.size(), names.size())):
		var sub := img.get_region(rects[i])
		var used := sub.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			sub = sub.get_region(used)
		var out_path := "res://assets/town/sliced/%s.png" % names[i]
		sub.save_png(out_path)
		print("  ", names[i], " -> ", sub.get_size())
	quit(0)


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


func _find_islands(img: Image, merge_pad: int, min_area: int) -> Array[Rect2i]:
	var w := img.get_width()
	var h := img.get_height()
	var sw := w / 2
	var sh := h / 2
	var mask := PackedByteArray()
	mask.resize(sw * sh)
	for y in range(sh):
		for x in range(sw):
			var a := maxf(
				maxf(img.get_pixel(x * 2, y * 2).a, img.get_pixel(min(w - 1, x * 2 + 1), y * 2).a),
				maxf(img.get_pixel(x * 2, min(h - 1, y * 2 + 1)).a, img.get_pixel(min(w - 1, x * 2 + 1), min(h - 1, y * 2 + 1)).a)
			)
			mask[y * sw + x] = 1 if a > 0.08 else 0
	var visited := PackedByteArray()
	visited.resize(sw * sh)
	var raw_rects: Array[Rect2i] = []
	var queue := PackedInt32Array()
	for sy in range(sh):
		for sx in range(sw):
			var idx := sy * sw + sx
			if mask[idx] == 0 or visited[idx] == 1: continue
			visited[idx] = 1
			queue.clear()
			queue.append(idx)
			var head := 0; var min_x := sx; var max_x := sx; var min_y := sy; var max_y := sy; var count := 0
			while head < queue.size():
				var cur := queue[head]; head += 1; count += 1
				var cx := cur % sw; var cy := cur / sw
				if cx < min_x: min_x = cx
				if cx > max_x: max_x = cx
				if cy < min_y: min_y = cy
				if cy > max_y: max_y = cy
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0: continue
						var nx := cx + dx; var ny := cy + dy
						if nx >= 0 and nx < sw and ny >= 0 and ny < sh:
							var nidx := ny * sw + nx
							if mask[nidx] == 1 and visited[nidx] == 0:
								visited[nidx] = 1
								queue.append(nidx)
			if count * 4 >= min_area:
				raw_rects.append(Rect2i(min_x * 2, min_y * 2, (max_x - min_x + 1) * 2, (max_y - min_y + 1) * 2))
	var merged := true
	while merged:
		merged = false
		for i in range(raw_rects.size()):
			for j in range(i + 1, raw_rects.size()):
				if raw_rects[i].grow(merge_pad).intersects(raw_rects[j]):
					raw_rects[i] = raw_rects[i].merge(raw_rects[j])
					raw_rects.remove_at(j)
					merged = true; break
			if merged: break
	return raw_rects
